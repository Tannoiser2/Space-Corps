#!/usr/bin/env python3
"""Ricompone in italiano le tessere Scoperta e le carte Progresso partendo dalle immagini originali.
Uso: python3 tools/tessere_it.py <cartella Mods del modulo>"""
import glob, json, os, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
F = os.path.join(R, "assets", "font")
MODS = sys.argv[1]
def font(nome, px): return ImageFont.truetype(os.path.join(F, nome), int(px))
BOLD, SEMI, MED = "SairaCondensed-Bold.ttf", "SairaCondensed-SemiBold.ttf", "SairaCondensed-Medium.ttf"
def f(s): return glob.glob(os.path.join(MODS, "Images", "*" + s + "*"))[0]
L = 216
dati = json.load(open(os.path.join(R, "dati", "tessere.json"), encoding="utf-8"))["tipi"]

def adatta(d, t, nome, px, w):
    while px > 9:
        ft = font(nome, px)
        if d.textlength(t, font=ft) <= w: return ft
        px -= 1
    return font(nome, 9)

def a_capo(d, testo, ft, w):
    righe, cur = [], ""
    for p in testo.split():
        pr = (cur + " " + p).strip()
        if d.textlength(pr, font=ft) <= w: cur = pr
        else:
            if cur: righe.append(cur)
            cur = p
    if cur: righe.append(cur)
    return righe

def fasce(im):
    """Trova le fasce colorate del titolo in alto: elenco di (y0, y1, colore)."""
    px = im.load(); out = []; y = 3
    while y < 110:
        c = px[8, y]
        # una fascia ha colore uniforme lungo la riga e diverso dal fondo chiaro marmorizzato
        riga = [px[x, y] for x in range(8, L - 8, 12)]
        unif = max(max(abs(a[i] - c[i]) for i in range(3)) for a in riga) < 46
        if not unif: break
        y1 = y
        while y1 < 112 and max(abs(px[8, y1][i] - c[i]) for i in range(3)) < 22: y1 += 1
        if y1 - y < 22: break
        out.append((y, y1, c)); y = y1 + 1
        if len(out) == 2: break
    return out

def copri_basso(im, y0):
    pezzo = im.crop((0, y0, L, L)).filter(ImageFilter.MaxFilter(13)).filter(ImageFilter.GaussianBlur(3))
    m = Image.new("L", pezzo.size, 255)
    ImageDraw.Draw(m).rectangle((0, 0, L, 6), fill=0)
    im.paste(pezzo, (0, y0), m.filter(ImageFilter.GaussianBlur(3)))

SPECIALI = {"pesca:e2": "Scarta questa tessera. Pesca una tessera e2.", "pesca:e3": "Scarta questa tessera. Pesca una tessera e3.",
            "pesca:primaria": "Scarta questa tessera. Pesca una tessera Primaria.", "pesca:aliena": "Scarta questa tessera. Pesca una tessera Aliena.",
            "ritardo": "Perdi 2Ŧ. Scarta questa tessera e pescane un'altra.",
            "pirati": "Quando viene piazzata, ogni giocatore con un team in questa regione perde 1Ŧ. Qui solo una base Sicurezza."}

def tessera(k, im):
    t = dati[str(k)]
    im = im.convert("RGB").resize((L, L), Image.LANCZOS)
    d = ImageDraw.Draw(im)
    sp = t["speciale"]
    if sp in SPECIALI:
        # tessera di solo testo: fondo grigio, titolo e istruzioni
        d.rounded_rectangle((3, 3, L - 4, L - 4), radius=12, fill=(206, 208, 212))
        d.rounded_rectangle((3, 3, L - 4, 66), radius=12, fill=(104, 110, 120)); d.rectangle((3, 40, L - 4, 66), fill=(104, 110, 120))
        ft = adatta(d, t["nome"], BOLD, 30, L - 18)
        righe = a_capo(d, t["nome"], font(BOLD, 26), L - 18)
        if len(righe) == 1: d.text((L / 2, 35), t["nome"], font=ft, fill="white", anchor="mm")
        else:
            for i, r in enumerate(righe[:2]): d.text((L / 2, 22 + i * 27), r, font=font(BOLD, 25), fill="white", anchor="mm")
        px_t = 25
        while px_t > 14:
            ft2 = font(SEMI, px_t); rr = a_capo(d, SPECIALI[sp], ft2, L - 22)
            if len(rr) * px_t * 1.08 <= (L - 76 - (30 if sp == "pirati" else 8)): break
            px_t -= 1
        y = 74
        for r in rr:
            d.text((L / 2, y + px_t / 2), r, font=ft2, fill=(52, 56, 64), anchor="mm"); y += px_t * 1.08
        if sp == "pirati": d.text((L / 2, L - 22), "Base +2", font=font(BOLD, 26), fill=(40, 40, 46), anchor="mm")
        return im
    # titolo: una o due righe; ogni riga viene ripulita col colore del suo margine sinistro
    DUE = {15, 16, 23, 29, 33, 34, 35, 39, 45, 54, 100, 103, 104, 107, 111}
    px = im.load()
    righe_t = 2 if k in DUE else 1
    for y in range(3, 41 * righe_t):
        c = px[6, y]
        for x in range(6, L - 6): px[x, y] = c
    d = ImageDraw.Draw(im)
    nome = t["nome"]
    parti = [nome]
    if righe_t == 2:
        if sp == "fobi": parti = ["Fobi", "Ostili"]
        elif " ed " in nome: a_, b_ = nome.split(" ed ", 1); parti = [a_, b_[0].upper() + b_[1:]]
        elif " e " in nome: a_, b_ = nome.split(" e ", 1); parti = [a_, b_[0].upper() + b_[1:]]
        else:
            w_ = nome.split(); meta = (len(w_) + 1) // 2
            parti = [" ".join(w_[:meta]), " ".join(w_[meta:])]
    for i, testo in enumerate(parti):
        y0, y1 = 3 + 41 * i, 41 + 41 * i
        if len(parti) == 1 and righe_t == 2: y0, y1 = 3, 80
        c = px[6, (y0 + y1) // 2]
        lum = 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]
        sat = max(c) - min(c)
        bianco = lum < 150 or (sat > 70 and lum < 185)
        ft = adatta(d, testo, BOLD, 30, L - 18)
        d.text((L / 2, (y0 + y1) / 2 - 2), testo, font=ft, fill=(255, 255, 255) if bianco else (66, 60, 48), anchor="mm")
    # testi in basso: si ripuliscono i due angoli e si riscrivono
    sin, des = [], []
    if t["premio"] > 0: sin.append("%dŦ" % t["premio"])
    if t["gen"] > 0: sin.append("Gen. %d" % t["gen"])
    if t["riv"] > 0: sin.append("Riv. %d" % t["riv"])
    if t["P"] is not None: des.append("P%d" % t["P"])
    if t["col"] > 0: des.append("Col. %d" % t["col"])
    if t["base"] != 0 or sp == "introversi": des.append("Base %+d" % t["base"] if t["base"] != 0 else "Base 0")
    alt = 28
    x_des = 76 if (any(r.startswith("Base") for r in des) or k == 54) else 116
    x_sin = 172 if k in (22, 27, 28, 36, 57) else 108
    for lista, x0, x1 in ((sin, 4, x_sin), (des, x_des, L - 4)):
        if not lista: continue
        y0 = L - 10 - alt * len(lista) - 6
        pezzo = im.crop((x0, y0, x1, L - 5)).filter(ImageFilter.MaxFilter(15)).filter(ImageFilter.GaussianBlur(3))
        m = Image.new("L", pezzo.size, 0)
        ImageDraw.Draw(m).rounded_rectangle((4, 4, pezzo.width - 4, pezzo.height - 2), radius=8, fill=255)
        im.paste(pezzo, (x0, y0), m.filter(ImageFilter.GaussianBlur(3)))
    d = ImageDraw.Draw(im)
    fb = font(BOLD, 25)
    for lista, lato in ((sin, "l"), (des, "r")):
        y = L - 9 - alt * len(lista)
        for r in lista:
            col = (212, 30, 40) if (r.startswith("Base") and sp in ("introversi", "fobi")) else (32, 32, 38)
            d.text((12 if lato == "l" else L - 12, y + alt / 2), r, font=fb, fill=col, anchor="lm" if lato == "l" else "rm"); y += alt
    return im

def tutte():
    out = os.path.join(R, "assets", "img", "tessere")
    T = Image.open(f("16E9EABD0FC69B22")).convert("RGB"); cw, ch = T.size[0] / 10, T.size[1] / 7
    P = Image.open(f("438BC998CC54F2CD")).convert("RGB"); pw, ph = P.size[0] / 10, P.size[1] / 2
    n = 0
    for k in dati:
        i = int(k)
        if i >= 100:
            j = i - 100; pezzo = P.crop((round((j % 10) * pw), round((j // 10) * ph), round((j % 10 + 1) * pw), round((j // 10 + 1) * ph)))
        else:
            pezzo = T.crop((round((i % 10) * cw), round((i // 10) * ch), round((i % 10 + 1) * cw), round((i // 10 + 1) * ch)))
        tessera(i, pezzo).save(os.path.join(out, "%d.webp" % i), quality=90); n += 1
    print(n, "tessere")

if __name__ == "__main__":
    tutte()

# ------------------------------------------------------------------ carte Progresso
COLB = {"movimento": (104, 170, 84), "esplorazione": (40, 137, 208), "costruzione": (240, 148, 44), "ricerca": (171, 77, 116)}
BONUS = {"massa": ("movimento", "Movimento", "5"), "efficienza": ("costruzione", "Costruzione", "3"), "quantistica": ("ricerca", "Ricerca", "1"),
         "rete": ("esplorazione", "Esplorazione", "x2"), "salto": ("movimento", "Movimento", "x4")}
INTRO = {"massa": "Le tue azioni di Movimento ottengono:", "efficienza": "Le tue azioni di Costruzione ottengono:", "quantistica": "Le tue azioni di Ricerca ottengono:",
         "rete": "Le tue azioni di Esplorazione ottengono:", "salto": "Le tue azioni di Movimento ottengono:"}
PRE = {"adattamento": "Prerequisito: un altro Adattamento", "due_avanzamenti": "Prerequisito: due Avanzamenti", "trasmettitore": "Prerequisito: Trasmettitore entangled"}

def progresso():
    S = 2
    carte = json.load(open(os.path.join(R, "dati", "progresso.json"), encoding="utf-8"))
    out = os.path.join(R, "assets", "img", "progresso"); os.makedirs(out, exist_ok=True)
    for c in carte:
        im = Image.open(os.path.join(R, "tools", "originali", "prog%02d.png" % c["img"])).convert("RGB").resize((385 * S, 274 * S), Image.LANCZOS)
        px = im.load()
        # intestazione
        for y in range(20 * S, 47 * S):
            col = px[196 * S, y]
            for x in range(197 * S, 322 * S): px[x, y] = col
        d = ImageDraw.Draw(im)
        d.text((258 * S, 33 * S), "Adattamento" if c["tipo"] == "adattamento" else "Avanzamento", font=font(BOLD, 19 * S), fill="white", anchor="mm")
        # pannello del testo
        pc = px[158 * S, 150 * S]
        d.rounded_rectangle((152 * S, 53 * S, 364 * S, 239 * S), radius=10 * S, fill=pc)
        y = 62 * S
        ft = adatta(d, c["nome"].upper(), BOLD, 17 * S, 200 * S)
        righe = a_capo(d, c["nome"].upper(), font(BOLD, 17 * S), 200 * S)
        if len(righe) == 1:
            d.text((258 * S, y + 9 * S), c["nome"].upper(), font=ft, fill=(52, 48, 42), anchor="mm"); y += 22 * S
        else:
            for r in righe:
                d.text((258 * S, y + 9 * S), r, font=font(BOLD, 17 * S), fill=(52, 48, 42), anchor="mm"); y += 19 * S
            y += 3 * S
        if c["prerequisito"]:
            t = PRE[c["prerequisito"]]
            rr = a_capo(d, t, font(SEMI, 13 * S), 180 * S)
            h = len(rr) * 15 * S + 6 * S
            d.rounded_rectangle((166 * S, y, 350 * S, y + h), radius=4 * S, fill=(250, 232, 60))
            yy = y + 3 * S
            for r in rr:
                d.text((258 * S, yy + 7 * S), r, font=font(SEMI, 13 * S), fill=(30, 30, 30), anchor="mm"); yy += 15 * S
            y += h + 5 * S
        corpo = INTRO.get(c["chiave"], c["testo"])
        if c["chiave"] == "trasmettitore": corpo += " (Prerequisito per Motore a salto.)"
        fine = 232 * S - (62 * S if c["chiave"] in BONUS else 0)
        pxf = 17 * S
        while pxf > 9 * S:
            rr = a_capo(d, corpo, font(MED, pxf), 196 * S)
            if len(rr) * pxf * 1.1 <= fine - y: break
            pxf -= 1
        for r in rr:
            d.text((258 * S, y + pxf * 0.55), r, font=font(MED, pxf), fill=(40, 38, 34), anchor="mm"); y += pxf * 1.1
        if c["chiave"] in BONUS:
            tipo, nome, val = BONUS[c["chiave"]]
            bx = (176 * S, y + 8 * S, 340 * S, y + 54 * S)
            d.rounded_rectangle(bx, radius=6 * S, fill=tuple(int(v * 0.72) for v in COLB[tipo]))
            d.rounded_rectangle((bx[0] + 2 * S, bx[1] + 2 * S, bx[2] - 2 * S, bx[3] - 5 * S), radius=5 * S, fill=COLB[tipo])
            fn = font(BOLD, 22 * S); fv = font(BOLD, 31 * S)
            wn = d.textlength(nome, font=fn); wv = d.textlength(val, font=fv)
            cx = (bx[0] + bx[2]) / 2 - (wn + 5 * S + wv) / 2; cy = (bx[1] + bx[3]) / 2 - 2 * S
            d.text((cx, cy + S), nome, font=fn, fill="white", anchor="lm")
            d.text((cx + wn + 5 * S, cy), val, font=fv, fill="white", anchor="lm")
        im.resize((578, 411), Image.LANCZOS).save(os.path.join(out, "%02d.webp" % c["img"]), quality=86)
    print(len(carte), "carte Progresso")

if __name__ == "__main__":
    progresso()
