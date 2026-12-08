#!/usr/bin/env python3
"""Estrae la grafica dal modulo di Tabletop Simulator e converte i modellini STL delle basi in GLB.
Uso: python3 tools/estrai.py <cartella Mods del modulo> <cartella degli STL>"""
import glob, os, sys, json
from PIL import Image
Image.MAX_IMAGE_PIXELS = None
MODS, STL = sys.argv[1], sys.argv[2]
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
def f(s): return glob.glob(os.path.join(MODS, "Images", "*" + s + "*"))[0]
def salva(im, nome, q=86):
    p = os.path.join(R, "img", nome); os.makedirs(os.path.dirname(p), exist_ok=True)
    im.convert("RGBA" if nome.endswith(".png") else "RGB").save(p, quality=q)
# tabelloni e plance
for n, s in [("tabellone_1", "E6B467BAE3B0D685"), ("tabellone_2", "1974935E43F51EA9"), ("tabellone_3", "08BD65503E72AD67"),
             ("laterale", "C79A89A54BB508F9"), ("scheda_34", "8406CD2686EF0885"), ("scheda_12", "21B17AD909B0AFF3")]:
    salva(Image.open(f(s)), n + ".jpg", 88)
# carte azione: fogli 10x7
def foglio(s, cols=10, rows=7):
    im = Image.open(f(s)).convert("RGB"); w, h = im.size
    return im, w / cols, h / rows
orig = os.path.join(R, "..", "tools", "originali"); os.makedirs(orig, exist_ok=True)
def carta(im, cw, ch, i): 
    c, r = i % 10, i // 10
    return im.crop((round(c * cw), round(r * ch), round((c + 1) * cw), round((r + 1) * ch)))
A, cw, ch = foglio("94112C7AB6CA2BF0")
for i in range(46): carta(A, cw, ch, i).save(f"{orig}/M{i+1:02d}.png")
for i in range(8): carta(A, cw, ch, 52 + i).save(f"{orig}/T{i+1}.png")
carta(A, cw, ch, 69).save(f"{orig}/dorso.png")
B, cw, ch = foglio("0CE5BADC28B3046A")
for i in range(58): carta(B, cw, ch, i).save(f"{orig}/P{i+1:02d}.png")
for i in range(7): carta(B, cw, ch, 60 + i).save(f"{orig}/S{70+i}.png")
C, cw, ch = foglio("E071833859A51B33")
for i in range(69): carta(C, cw, ch, i).save(f"{orig}/S{i+1:02d}.png")
for n, s in [("M43", "D5438A68E2CC04C3"), ("P59", "1C40CEDD1840BFC5"), ("S77", "297A57BDBFDC192F")]:
    Image.open(f(s)).convert("RGB").save(f"{orig}/{n}.png")
# tessere Scoperta
T, cw, ch = foglio("16E9EABD0FC69B22")
for i in range(64):
    salva(carta(T, cw, ch, i).resize((216, 216), Image.LANCZOS), f"tessere/{i}.webp", 90)
P, cw, ch = foglio("438BC998CC54F2CD", 10, 2)
for i in range(12):
    salva(carta(P, cw, ch, i).resize((216, 216), Image.LANCZOS), f"tessere/{100+i}.webp", 90)
for n, i in [("dorso_primaria", 19)]:
    salva(carta(P, cw, ch, i).resize((216, 216), Image.LANCZOS), f"tessere/{n}.webp", 90)
# carte Progresso (foglio 10x4, carte orizzontali)
G, cw, ch = foglio("F1A053706BCC6937", 10, 4)
for i in range(32):
    carta(G, cw, ch, i).save(f"{orig}/prog{i:02d}.png")
# colonie
for g in glob.glob(os.path.join(MODS, "Images", "*.png")):
    im = Image.open(g)
    if im.size == (102, 88):
        salva(im.resize((204, 176), Image.LANCZOS), f"colonie/{os.path.basename(g)[-16:-4]}.png")
# plance HQ di Ventures
hq = sorted(g for g in glob.glob(os.path.join(MODS, "Images", "*.jpg")) if Image.open(g).size == (1235, 960))
for i, g in enumerate(hq):
    Image.open(g).convert("RGB").save(f"{orig}/hq{i+1:02d}.png")
# segnalini Oltre
for n, s in [("oltre_1", "26D154A97AA2AB49"), ("oltre_2", "D6F29AE05BF7C48C")]:
    salva(Image.open(f(s)), n + ".png")
# modelli delle basi: STL -> GLB, centrati, base a quota zero, larghezza 1
import trimesh, numpy as np
nomi = {"exploiter": "sfruttamento", "atrraction": "attrazione", "biolab": "biolab", "research": "ricerca", "secure": "sicurezza",
        "shieldfactory": "scudi", "industrial": "industriale", "refinery": "raffineria", "spaceport": "spazioporto"}
os.makedirs(os.path.join(R, "modelli"), exist_ok=True)
for g in glob.glob(os.path.join(STL, "*.stl")):
    k = os.path.basename(g).split("_", 1)[1][:-4]
    m = trimesh.load(g)
    m.apply_transform(trimesh.transformations.rotation_matrix(-np.pi / 2, [1, 0, 0]))   # da Z in alto a Y in alto
    b = m.bounds
    m.apply_translation([-(b[0][0] + b[1][0]) / 2, -b[0][1], -(b[0][2] + b[1][2]) / 2])
    m.apply_scale(1.0 / max(m.extents[0], m.extents[2]))
    m.visual = trimesh.visual.ColorVisuals(m)
    m.export(os.path.join(R, "modelli", nomi[k] + ".glb"))
    print(nomi[k], len(m.faces), "facce", [round(x, 2) for x in m.extents])
print("fatto")
