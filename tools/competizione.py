"""Converte tools/competizione.txt (azioni della Competizione del solitario) in dati/competizione.json."""
import json, os
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NOMI = {"Solar LP1": "slp1", "Solar LP2": "slp2", "Solar LP4": "slp4", "Solar LP5": "slp5", "Lunar LP4": "llp4", "Lunar LP5": "llp5",
        "Luna": "luna", "North Mars": "marte_n", "South Mars": "marte_s", "Phobos": "phobos", "Deimos": "deimos",
        "Halley's Comet": "halley", "Sisyphus": "sisifo",
        "Ganymede": "ganimede", "Europa": "europa", "Hygiea": "hygiea", "Vesta": "vesta", "Interamnia": "interamnia", "Ceres": "ceres",
        "Pallas": "pallas", "Enceladus": "encelado", "Triton": "tritone", "Charon": "caronte", "Pluto": "plutone", "Titan": "titano",
        "Callisto": "callisto", "Io": "io", "Dione": "dione", "Iapetus": "giapeto", "Rhea": "rhea", "Titania": "titania",
        "Umbriel": "umbriel", "Ariel": "ariel", "Oberon": "oberon",
        "Epsilon Indi": "indi", "Lacaille 8760": "lac8760", "Lacaille 9352": "lac9352", "61 Cygni": "cygni", "Groombridge 34": "groom34",
        "Wolf 1061": "wolf", "Epsilon Eridani": "eridani", "Tau Ceti": "ceti", "Ross 780": "ross", "Kapteyn's Star": "kapteyn",
        "Alpha Centauri": "centauri", "Luhman 16": "luhman", "Groombridge 1618": "groom1618", "Gleise 1": "gliese"}
ICONE = {"prod": "produzione", "mov": "movimento", "costr": "costruzione", "espl": "esplorazione", "ric": "ricerca",
         "gen": "genetica", "riv": "rivelazione", "vant": "vantaggio", "era": "era"}
out = {}
for riga in open(os.path.join(R, "tools", "competizione.txt"), encoding="utf-8"):
    riga = riga.strip()
    if not riga or riga.startswith("#"): continue
    id_, tipo, resto = riga.split(" ", 2) if riga.count(" ") >= 2 else (riga.split(" ") + [""])[:3]
    if tipo == "SITO":
        out[id_] = {"tipo": "sito", "siti": [NOMI[n] for n in resto.split("/")]}
    elif tipo == "SITO_ID":
        q, p = resto.split()
        out[id_] = {"tipo": "sito_id", "quale": q, "parita": p}
    elif tipo == "STELLA_ID":
        q, p, n = resto.split()
        out[id_] = {"tipo": "sito_id", "quale": q, "parita": p, "colonia": int(n)}
    elif tipo == "STELLA":
        nome, n = resto.rsplit(" ", 1)
        out[id_] = {"tipo": "stella", "sito": NOMI[nome], "colonia": int(n)}
    elif tipo == "SCOPERTA":
        n, c = resto.split()
        out[id_] = {"tipo": "scoperta", "n": int(n), "contratto": int(c)}
    elif tipo == "CONTRATTO":
        out[id_] = {"tipo": "scoperta", "n": 0, "contratto": int(resto)}
    else:
        parti = resto.split()
        d = {"tipo": "offerte"}
        if tipo == "PROGRESSO":
            pr = parti[0]
            d["progresso"] = pr.rstrip("*"); d["prereq"] = pr.endswith("*")
            parti = parti[2:]
        else:
            assert tipo == "OFFERTE", riga
        d["caselle"] = [int(x) for x in parti[0]]
        d["icone"] = [ICONE[x] for x in parti[1:]]
        out[id_] = d
json.dump(out, open(os.path.join(R, "dati", "competizione.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=0)
print(len(out), "azioni della Competizione")
