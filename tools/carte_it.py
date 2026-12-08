#!/usr/bin/env python3
"""Ricompone in italiano le carte azione partendo dalle immagini originali (tools/originali):
tiene illustrazione, fondo e icone, e riscrive titolo, riquadri azione, fascia Infra e testi.
Uso: python3 tools/carte_it.py [id ...]"""
import json, os, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
ORIG = os.path.join(R, "tools", "originali")
OUT = os.path.join(R, "assets", "img", "carte")
F = os.path.join(R, "assets", "font")
S = 2  # scala
os.makedirs(OUT, exist_ok=True)
def font(nome, px): return ImageFont.truetype(os.path.join(F, nome), int(px))
BOLD, SEMI, MED = "SairaCondensed-Bold.ttf", "SairaCondensed-SemiBold.ttf", "SairaCondensed-Medium.ttf"
NOMI = {"movimento": "Movimento", "esplorazione": "Esplorazione", "costruzione": "Costruzione", "produzione": "Produzione",
        "ricerca": "Ricerca", "genetica": "Genetica", "rivelazione": "Rivelazione"}
COL = {"movimento": (104, 170, 84), "esplorazione": (40, 137, 208), "costruzione": (240, 148, 44), "produzione": (243, 220, 58),
       "ricerca": (171, 77, 116), "genetica": (178, 163, 118), "rivelazione": (66, 62, 54)}
SCURO = {"costruzione": (84, 62, 40), "produzione": (84, 74, 40), "genetica": (96, 88, 66)}

def larg(d, t, f): return d.textlength(t, font=f)

def adatta(d, testo, nome_font, px, max_w, minimo=10):
    while px > minimo:
        f = font(nome_font, px)
        if larg(d, testo, f) <= max_w: return f
        px -= 1
    return font(nome_font, minimo)

def a_capo(d, testo, f, max_w):
    righe, cur = [], ""
    for p in testo.split():
        prova = (cur + " " + p).strip()
        if larg(d, prova, f) <= max_w: cur = prova
        else:
            if cur: righe.append(cur)
            cur = p
    if cur: righe.append(cur)
    return righe

def testo_in(d, box, testo, nome_font, px, colore, interlinea=1.08, minimo=14):
    x0, y0, x1, y1 = box
    while px >= minimo:
        f = font(nome_font, px)
        righe = a_capo(d, testo, f, x1 - x0)
        h = px * interlinea * len(righe)
        if h <= (y1 - y0) and all(larg(d, r, f) <= x1 - x0 for r in righe): break
        px -= 1
    y = y0 + ((y1 - y0) - h) / 2
    for r in righe:
        d.text(((x0 + x1) / 2, y + px * interlinea / 2), r, font=f, fill=colore, anchor="mm")
        y += px * interlinea

def riquadro(im, box, tipo, valore, mult, schermato):
    """Riempie l'interno di un riquadro azione e scrive «Movimento 3»."""
    x0, y0, x1, y1 = [v * S for v in box]
    d = ImageDraw.Draw(im)
    col = COL[tipo]
    m = 5 * S
    d.rounded_rectangle((x0 + m, y0 + m, x1 - m, y1 - m - 2 * S), radius=5 * S, fill=col)
    if schermato:
        tratt = Image.new("RGBA", im.size, (0, 0, 0, 0)); dt = ImageDraw.Draw(tratt)
        for k in range(int(x0 - (y1 - y0)), int(x1), 7 * S // 2):
            dt.line((k, y1 - m, k + (y1 - y0), y0 + m), fill=(0, 0, 0, 34), width=S)
        masc = Image.new("L", im.size, 0)
        ImageDraw.Draw(masc).rounded_rectangle((x0 + m, y0 + m, x1 - m, y1 - m - 2 * S), radius=5 * S, fill=255)
        im.paste(Image.alpha_composite(im.convert("RGBA"), tratt).convert("RGB"), (0, 0), masc)
        d = ImageDraw.Draw(im)
    fg = SCURO.get(tipo, (255, 255, 255))
    sx = x0 + m + 3 * S
    if schermato:
        fs = font(SEMI, 8.5 * S)
        etich = Image.new("RGBA", (int(y1 - y0 - 2 * m), int(11 * S)), (0, 0, 0, 0))
        ImageDraw.Draw(etich).text((etich.width / 2, etich.height / 2), "SCHERMATO", font=adatta(ImageDraw.Draw(etich), "SCHERMATO", SEMI, 9 * S, etich.width - 2 * S), fill=fg + (255,), anchor="mm")
        etich = etich.rotate(90, expand=True)
        im.paste(etich, (int(sx - S), int(y0 + m)), etich)
        sx += 11 * S
    val = ("x" if mult else "") + str(valore)
    alt = y1 - y0
    fv = font(BOLD, alt * 0.62)
    wv = larg(d, val, fv)
    disp = (x1 - m - 3 * S) - sx - wv - 5 * S
    fn = adatta(d, NOMI[tipo], BOLD, alt * 0.44, disp)
    wn = larg(d, NOMI[tipo], fn)
    tot = wn + 5 * S + wv
    cx = sx + ((x1 - m - 3 * S) - sx - tot) / 2
    cy = (y0 + y1) / 2 - S
    d.text((cx + S, cy + S + S), NOMI[tipo], font=fn, fill=(0, 0, 0, 60), anchor="lm") if fg == (255, 255, 255) else None
    d.text((cx, cy + S), NOMI[tipo], font=fn, fill=fg, anchor="lm")
    d.text((cx + wn + 5 * S, cy), val, font=fv, fill=fg, anchor="lm")

def cancella_scuro(im, box, raggio=0):
    """Copre una zona con il colore del fondo, preso riga per riga dal margine sinistro della carta."""
    x0, y0, x1, y1 = [int(v * S) for v in box]
    px = im.load()
    pezzo = Image.new("RGB", (x1 - x0, y1 - y0))
    pp = pezzo.load()
    for y in range(y0, y1):
        cs = [px[x, y] for x in range(5 * S, 10 * S)]
        c = tuple(sum(v[i] for v in cs) // len(cs) for i in range(3))
        for x in range(x1 - x0): pp[x, y - y0] = c
    masc = Image.new("L", pezzo.size, 0)
    ImageDraw.Draw(masc).rounded_rectangle((3 * S, 2 * S, pezzo.width - 3 * S, pezzo.height - 2 * S), radius=4 * S, fill=255)
    im.paste(pezzo, (x0, y0), masc.filter(ImageFilter.GaussianBlur(2 * S)))

def fascia_infra(im, box):
    x0, y0, x1, y1 = [int(v * S) for v in box]
    px = im.load()
    tx0, tx1 = x0 + 12 * S, x1 - 12 * S
    ym = (y0 + y1) // 2
    ca, cb = px[x0 + 9 * S, ym], px[x1 - 9 * S, ym]
    for x in range(x0 + 8 * S, x1 - 8 * S):
        k = (x - tx0) / max(1, tx1 - tx0)
        k = min(1.0, max(0.0, (k - 0.35) / 0.3))
        c = tuple(int(ca[i] + (cb[i] - ca[i]) * k) for i in range(3))
        for y in range(y0 + S + 1, y1 - S - 1): px[x, y] = c
    d = ImageDraw.Draw(im)
    f = adatta(d, "Può diventare Infra", SEMI, 15 * S, tx1 - tx0)
    d.text(((x0 + x1) / 2, (y0 + y1) / 2 - S), "Può diventare Infra", font=f, fill=(255, 255, 255), anchor="mm")

def cerchio_o(im, cx, cy):
    d = ImageDraw.Draw(im)
    r = 10.5 * S
    d.ellipse((cx * S - r, cy * S - r, cx * S + r, cy * S + r), fill=(108, 108, 112), outline=(236, 236, 240), width=S)
    d.text((cx * S, cy * S - S), "O", font=font(BOLD, 15 * S), fill=(255, 255, 255), anchor="mm")

def riquadro_testo(im, box, testo, vantaggio):
    x0, y0, x1, y1 = [int(v * S) for v in box]
    d = ImageDraw.Draw(im)
    if vantaggio:
        rosso = (214, 38, 52)
        d.rounded_rectangle((x0, y0, x1, y1), radius=6 * S, fill=rosso)
        d.rounded_rectangle((x0 + 17 * S, y0 + 2.5 * S, x1 - 2.5 * S, y1 - 2.5 * S), radius=4 * S, fill=(246, 246, 249))
        et = Image.new("RGBA", (y1 - y0 - 4 * S, 15 * S), (0, 0, 0, 0))
        de = ImageDraw.Draw(et)
        de.text((et.width / 2, et.height / 2 - S), "VANTAGGIO", font=adatta(de, "VANTAGGIO", BOLD, 12 * S, et.width - 2 * S), fill=(255, 255, 255, 255), anchor="mm")
        et = et.rotate(90, expand=True)
        im.paste(et, (x0 + S, y0 + 2 * S), et)
        testo_in(d, (x0 + 21 * S, y0 + 5 * S, x1 - 6 * S, y1 - 5 * S), testo, MED, 13.5 * S, (20, 20, 24))
    else:
        d.rounded_rectangle((x0, y0, x1, y1), radius=6 * S, fill=(126, 140, 150))
        d.rounded_rectangle((x0 + 2.5 * S, y0 + 2.5 * S, x1 - 2.5 * S, y1 - 2.5 * S), radius=4 * S, fill=(240, 240, 245))
        testo_in(d, (x0 + 7 * S, y0 + 5 * S, x1 - 7 * S, y1 - 5 * S), testo, MED, 13.5 * S, (40, 40, 46))

def titolo(im, testo):
    cancella_scuro(im, (10, 9, 264, 43.5))
    d = ImageDraw.Draw(im)
    f = adatta(d, testo, MED, 19 * S, 250 * S)
    d.text((137 * S, 24 * S), testo, font=f, fill=(96, 94, 104), anchor="mm")

def componi(c):
    im = Image.open(os.path.join(ORIG, c["id"] + ".png")).convert("RGB")
    im = im.resize((274 * S, 385 * S), Image.LANCZOS)
    titolo(im, c["titolo"])
    if c.get("tempo"):
        cancella_scuro(im, (12, 165, 264, 264))
        d = ImageDraw.Draw(im)
        f = font(MED, 14 * S); fb = font(BOLD, 14 * S)
        y = 170 * S
        x = 18 * S
        for parte, col in [("Quando fai un'azione di ", (30, 30, 34)), ("Movimento", COL["movimento"]), (", ", (30, 30, 34))]:
            d.text((x, y), parte, font=fb if col != (30, 30, 34) else f, fill=col); x += larg(d, parte, fb if col != (30, 30, 34) else f)
        y += 16 * S; x = 18 * S
        for parte, col in [("Esplorazione", COL["esplorazione"]), (" o ", (30, 30, 34)), ("Costruzione", COL["costruzione"]), (", scegli:", (30, 30, 34))]:
            d.text((x, y), parte, font=fb if col != (30, 30, 34) else f, fill=col); x += larg(d, parte, fb if col != (30, 30, 34) else f)
        y += 19 * S
        for voce in ["raddoppia il valore totale dell'azione;", "usa il valore totale due volte, una per ciascuno di due team."]:
            d.ellipse((20 * S, y + 7 * S, 24 * S, y + 11 * S), fill=(30, 30, 34))
            for r in a_capo(d, voce, f, 228 * S):
                d.text((30 * S, y), r, font=f, fill=(30, 30, 34)); y += 15.5 * S
            y += 2 * S
        for cy in (290.5, 310): cerchio_o(im, 137, cy)
        return im
    op = c["opzioni"]
    extra = c["vantaggio"] or c["speciale"]
    if len(op) == 1 and not extra:                       # un'azione, con fascia Infra
        caselle = [(59, 173, 253, 241)]; fascia = (20, 275, 254, 296) if c["infra"] else None; cerchi = []
    elif len(op) == 2 and c["infra"]:
        caselle = [(59, 171, 253, 229), (59, 238, 253, 298)]; fascia = (20, 308, 254, 330); cerchi = [(150, 234)]
    elif len(op) == 2:
        caselle = [(59, 173, 253, 241), (59, 250, 253, 319)]; fascia = None; cerchi = [(150, 246)]
    else:
        caselle = [(59, 173, 253, 241)]; fascia = None; cerchi = [(150, 246)]
    for o, b in zip(op, caselle):
        riquadro(im, b, o["tipo"], o["valore"], o["moltiplica"], o["schermato"])
    if fascia: fascia_infra(im, fascia)
    if extra:
        cancella_scuro(im, (12, 245, 264, 340))
        if not c["vantaggio"]:
            icona = Image.open(os.path.join(ORIG, c["id"] + ".png")).convert("RGB").resize((274 * S, 385 * S), Image.LANCZOS).crop((14 * S, 262 * S, 54 * S, 306 * S))
            im.paste(icona, (14 * S, 262 * S))
        if c["vantaggio"]: riquadro_testo(im, (19, 249, 253, 320), c["testo"], True)
        else: riquadro_testo(im, (59, 250, 253, 319), c["testo"], False)
    for cx, cy in cerchi: cerchio_o(im, cx, cy)
    return im

if __name__ == "__main__":
    carte = json.load(open(os.path.join(R, "dati", "carte.json"), encoding="utf-8"))
    scelte = sys.argv[1:]
    n = 0
    for c in carte:
        if scelte and c["id"] not in scelte: continue
        componi(c).save(os.path.join(OUT, c["id"] + ".webp"), quality=80, method=4); n += 1
    if not scelte:
        Image.open(os.path.join(ORIG, "dorso.png")).convert("RGB").resize((274 * S, 385 * S), Image.LANCZOS).save(os.path.join(OUT, "dorso.webp"), quality=82)
    print(n, "carte")
