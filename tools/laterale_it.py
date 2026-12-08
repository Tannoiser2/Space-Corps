#!/usr/bin/env python3
"""Ricompone in italiano la Plancia laterale: caselle delle carte Progresso e legenda delle colonie."""
import json, os
import numpy as np
from PIL import Image, ImageDraw, ImageFont
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
F = os.path.join(R, "assets", "font")
def font(nome, px): return ImageFont.truetype(os.path.join(F, nome), int(px))
BOLD, SEMI, MED = "SairaCondensed-Bold.ttf", "SairaCondensed-SemiBold.ttf", "SairaCondensed-Medium.ttf"
K = 1870 / 1200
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

im = Image.open(os.path.join(R, "tools", "originali", "laterale.jpg")).convert("RGB")
a = np.array(im)
d = ImageDraw.Draw(im)
# 1. caselle delle carte Progresso: la carta italiana, sbiadita come quelle stampate
prog = {p["chiave"]: p for p in json.load(open(os.path.join(R, "dati", "progresso.json"), encoding="utf-8")) if p["premio"] == 0}
SLOT = {"massa": [0, 0], "efficienza": [1, 0], "empatia": [0, 1], "focus": [1, 1], "radiazioni": [0, 2], "quantistica": [1, 2],
        "campi": [0, 3], "rete": [1, 3], "tolleranza": [2, 0], "ibridi": [3, 0], "socio": [2, 1], "figli": [3, 1],
        "trasmettitore": [2, 2], "salto": [3, 2], "materia": [2, 3], "trasferimento": [3, 3]}
for ch, (c, r) in SLOT.items():
    cx = [167, 432, 767, 1032][c] * K; cy = [105, 297, 484, 670][r] * K
    w, h = 248 * K, 176 * K
    carta = Image.open(os.path.join(R, "assets", "img", "progresso", "%02d.webp" % int(prog[ch]["img"]))).convert("RGB").resize((int(w), int(h)))
    im.paste(Image.blend(carta, Image.new("RGB", carta.size, (228, 229, 233)), 0.42), (int(cx - w / 2), int(cy - h / 2)))
d = ImageDraw.Draw(im)
# 2. legenda delle colonie: si toglie il testo a destra di ogni icona e si scrive in italiano
BG = tuple(int(v) for v in np.median(np.array(im.crop((int(250 * K), int(1150 * K), int(270 * K), int(1170 * K)))).reshape(-1, 3), axis=0))
VOCI = [
    (88, 823, "Ogni volta che un avversario Colonizza, ottieni 1Ŧ."),
    (88, 880, "Ogni volta che un avversario o la Competizione Colonizza, ottieni 1Ŧ."),
    (88, 945, "Ogni volta che il tuo avversario Colonizza, ottieni 2Ŧ."),
    (88, 1005, "Ogni volta che Colonizzi, questa compresa, ottieni 1Ŧ."),
    (88, 1062, "Ogni volta che Colonizzi, questa compresa, ottieni Ŧ pari alle colonie che controlli."),
    (88, 1128, "Ottieni 1Ŧ ogni due colonie avversarie in gioco."),
    (325, 823, "Ogni volta che un avversario completa un contratto, ottieni 1Ŧ."),
    (325, 880, "Ogni volta che un avversario o la Competizione completa un contratto, ottieni 2Ŧ."),
    (325, 945, "Ottieni il premio stampato di un contratto Viaggiatori non completato."),
    (325, 1003, "Alla fine dell'era, reclami un contratto non completato a tua scelta."),
    (325, 1066, "Alla fine dell'era, 1Ŧ per ogni sistema stellare senza colonia (non Sol)."),
    (325, 1136, "Nessun beneficio speciale."),
    (565, 823, "Ottieni 1Ŧ per ogni Avanzamento in gioco."),
    (565, 880, "Ottieni 1Ŧ ogni due Adattamenti in gioco."),
    (565, 945, "Ottieni 1Ŧ per ogni Adattamento e Avanzamento che possiedi."),
    (565, 1005, "Ogni volta che il tuo avversario Produce, ottieni 1Ŧ."),
    (565, 1062, "Ottieni 1Ŧ per ogni sito con una tua base Sicurezza."),
]
for x, y, t in VOCI:
    d.rectangle((int(x * K), int((y - 31) * K), int((x + 160) * K), int((y + 35) * K)), fill=BG)
for x, y, t in VOCI:
    x0 = int(x * K)
    ft = font(SEMI, 24)
    rr = a_capo(d, t, ft, 150 * K)
    while len(rr) > 3 or len(rr) * ft.size * 1.0 > 54 * K:
        ft = font(SEMI, ft.size - 1); rr = a_capo(d, t, ft, 150 * K)
    hh = len(rr) * ft.size * 1.0
    for i, riga in enumerate(rr):
        d.text((x0 + 2, y * K - hh / 2 + i * ft.size * 1.0 + 2), riga, font=ft, fill=(30, 34, 40))
# 3. riquadro dell'azione Colonizzare e premi di fine partita
x0, y0, x1, y1 = int(760 * K), int(783 * K), int(1192 * K), int(1182 * K)
d.rectangle((x0, y0, x1, y1), fill=BG)
d.rectangle((int(745 * K), int(783 * K), int(1192 * K), int(815 * K)), fill=BG)
d.text((x1 - 6, int(799 * K)), "PLANCIA LATERALE", font=font(BOLD, 40), fill=(150, 160, 172), anchor="rm")
y = int(822 * K)
def par(t, ft, col=(30, 34, 40), rientro=0, w=None):
    global y
    for riga in a_capo(d, t, ft, (w or (x1 - x0 - 20)) - rientro):
        d.text((x0 + 8 + rientro, y), riga, font=ft, fill=col); y += int(ft.size * 1.08)
par("Azione Colonizzare", font(BOLD, 31))
par("Non serve giocare carte. Si può fare in un sistema stellare (non Sol) dove hai una base. Scegli una colonia con valore (punti) uguale o inferiore ai tuoi Punti Colonia (ogni voce vale una volta sola):", font(MED, 25))
for t in ["tanti PC quanti ne indicano tutte le tessere Scoperta della regione;", "1 PC se hai una colonia vicina;",
          "1 PC se nella regione c'è una base Industriale;", "1 PC se nella regione ci sono 2 o più basi;",
          "1 PC se togli dal gioco un tuo team nella regione;", "1 PC se raggiungi un valore di Costruzione di 8 (12 in un sistema multi-stella) con carte e Infra;",
          "1 PC se spendi 5Ŧ;", "1 PC se hai l'Adattamento Tolleranza ambientale."]:
    par("- " + t, font(MED, 24), rientro=10)
y += 8
par("Benefici delle colonie", font(BOLD, 29))
for t in ["puoi Muovere in una regione adiacente del Braccio di Orione;", "1 PC quando Colonizzi una regione vicina;",
          "profitto a fine partita secondo la tabella:"]:
    par("- " + t, font(MED, 24), rientro=10, w=int(1022 * K) - x0 - 14)
# tabella dei premi finali
bx0, by0 = int(1022 * K), int(1062 * K)
d.rounded_rectangle((bx0, by0, x1 - 4, y1 - 6), radius=8, fill=(250, 251, 253), outline=(30, 60, 110), width=4)
d.rectangle((bx0, by0, x1 - 4, by0 + 34), fill=(30, 60, 110))
d.text(((bx0 + x1) / 2, by0 + 17), "Premi a fine partita", font=font(BOLD, 25), fill="white", anchor="mm")
for i, (t, v) in enumerate([("0 colonie", "-1Ŧ"), ("1 colonia", "1Ŧ"), ("2 colonie", "4Ŧ"), ("3 colonie", "8Ŧ"), ("4+ colonie", "13Ŧ")]):
    yy = by0 + 50 + i * 29
    d.text((bx0 + 12, yy), t, font=font(MED, 24), fill=(30, 34, 40), anchor="lm")
    d.text((x1 - 16, yy), v, font=font(BOLD, 24), fill=(200, 40, 40) if i == 0 else (30, 34, 40), anchor="rm")
im.save(os.path.join(R, "assets", "img", "laterale.jpg"), quality=90)
print("plancia laterale in italiano")
