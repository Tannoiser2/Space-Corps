#!/usr/bin/env python3
"""Ricompone in italiano la Scheda del Business (1-2 e 3-4 giocatori) partendo dalle immagini originali."""
import json, os
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
F = os.path.join(R, "assets", "font")
def font(nome, px): return ImageFont.truetype(os.path.join(F, nome), int(px))
BOLD, SEMI = "SairaCondensed-Bold.ttf", "SairaCondensed-SemiBold.ttf"
RIGHE_Y = [190, 286, 382, 478, 574, 671, 768]
PREMI_X = [[490, 500, 504, 508, 506, 496, 489], [772, 784, 788, 792, 786, 781, 771], [1052, 1062, 1068, 1070, 1066, 1058, 1052]]
C = json.load(open(os.path.join(R, "dati", "contratti.json"), encoding="utf-8"))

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

def cancella(a, x0, y0, x1, y1, scuro=True, soglia=None, allarga=5):
    """Toglie la scritta: i pixel della scritta (scuri o chiari) prendono il colore mediano della loro riga."""
    zona = a[y0:y1, x0:x1].astype(float)
    lum = zona.mean(axis=2)
    if scuro: m = lum < (soglia or 150)
    else: m = lum > (soglia or 170)
    m = np.array(Image.fromarray((m * 255).astype("uint8")).filter(ImageFilter.MaxFilter(allarga))) > 0
    for y in range(zona.shape[0]):
        fondo = zona[y][~m[y]]
        if len(fondo) < 5: fondo = zona[max(0, y - 3)][~m[max(0, y - 3)]] if len(zona[max(0, y - 3)][~m[max(0, y - 3)]]) else zona[y]
        col = np.median(fondo, axis=0)
        zona[y][m[y]] = col
    a[y0:y1, x0:x1] = zona.astype("uint8")

def scheda(quale):
    im = Image.open(os.path.join(R, "tools", "originali", "scheda_%s.jpg" % quale)).convert("RGB")
    a = np.array(im)
    righe = C[quale]
    testi = []
    for r in range(7):
        for c, col in enumerate(["marinai", "cercatori", "viaggiatori"]):
            bx = PREMI_X[c][r]; y = RIGHE_Y[r]
            x1 = bx - 21; x0 = bx - 212
            alto = 36 if (r == 4 and c == 0) else 30
            cancella(a, x0, y - alto, x1, y + alto, soglia=125, allarga=9)
            cond, n, premio = righe[r][col]
            testi.append((x1 - 6, y, C["testi"][cond].replace("{n}", str(int(n)))))
    # intestazioni delle colonne e pista del profitto (scritte chiare su fondo scuro)
    for x0, x1 in [(262, 480), (545, 765), (822, 1045)]:
        cancella(a, x0, 115, x1, 145, scuro=False, soglia=150)
    cancella(a, 92, 92, 225, 114, scuro=False, soglia=140)
    cancella(a, 105, 340, 150, 720, scuro=False, soglia=150)
    # segnalini di partenza: "Contract Fulfilled marker"
    xs = [190, 195, 198, 200, 198, 193, 187]
    for r in range(7):
        cancella(a, xs[r] - 30, RIGHE_Y[r] - 24, xs[r] + 30, RIGHE_Y[r] + 24, scuro=False, soglia=175)
    im = Image.fromarray(a)
    d = ImageDraw.Draw(im)
    for r in range(7):
        for i, t in enumerate(["Segnalino", "contratto", "compiuto"]):
            d.text((xs[r] + 1, RIGHE_Y[r] - 14 + i * 14), t, font=font(SEMI, 14), fill=(250, 244, 232), anchor="mm")
    for xr, y, t in testi:
        px = 22
        while px > 15:
            ft = font(SEMI, px)
            rr = a_capo(d, t, ft, 196)
            if len(rr) <= 3: break
            px -= 1
        h = len(rr) * px * 0.98
        for i, riga in enumerate(rr):
            d.text((xr, y - h / 2 + i * px * 0.98 + px * 0.5), riga, font=ft, fill=(52, 56, 66), anchor="rm")
    for cx, t in [(371, "CONTRATTI MARINAI"), (655, "CONTRATTI CERCATORI"), (934, "CONTRATTI VIAGGIATORI")]:
        d.text((cx, 130), t, font=font(BOLD, 21), fill=(245, 247, 250), anchor="mm")
    d.text((96, 103), "PISTA DEL PROFITTO (Ŧ)", font=font(BOLD, 15), fill=(245, 247, 250), anchor="lm")
    # titolo verticale
    t = "SCHEDA DEL BUSINESS (%s giocatori)" % ("1-2" if quale == "12" else "3-4")
    tmp = Image.new("RGBA", (400, 50), (0, 0, 0, 0))
    ImageDraw.Draw(tmp).text((200, 25), t, font=font(BOLD, 30), fill=(245, 247, 250), anchor="mm")
    tmp = tmp.rotate(-90, expand=True)
    im.paste(tmp, (128 - 25, 530 - 200), tmp)
    im.save(os.path.join(R, "assets", "img", "scheda_%s.jpg" % quale), quality=90)

for q in ["12", "34"]: scheda(q)
print("schede in italiano")
