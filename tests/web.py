#!/usr/bin/env python3
"""Prova nel browser la versione web: tavolo sulla TV e due telefoni collegati (rete locale di prova).
Uso: python3 tests/web.py [cartella foto]"""
import http.server, os, socketserver, sys, threading, time
from playwright.sync_api import sync_playwright
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "build", "web")
OUT = sys.argv[1] if len(sys.argv) > 1 else "/tmp/web"
os.makedirs(OUT, exist_ok=True)
class H(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **k): super().__init__(*a, directory=R, **k)
    def log_message(self, *a): pass
srv = socketserver.TCPServer(("127.0.0.1", 0), H); porta = srv.server_address[1]
threading.Thread(target=srv.serve_forever, daemon=True).start()
base = f"http://127.0.0.1:{porta}/"
errori = []
with sync_playwright() as p:
    b = p.chromium.launch(args=["--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"])
    ctx = b.new_context(viewport={"width": 1920, "height": 1080})
    tv = ctx.new_page()
    tv.on("console", lambda m: errori.append("TV: " + m.text) if m.type == "error" else None)
    tv.on("pageerror", lambda e: errori.append("TV pageerror: " + str(e)))
    tv.goto(base + "index.html?rete=locale")
    tv.wait_for_selector("#avvio", state="detached", timeout=180000)
    time.sleep(3)
    tv.screenshot(path=f"{OUT}/1_menu.png")
    tv.mouse.click(665, 794)          # «Tavolo sulla TV con i telefoni»
    time.sleep(6)
    codice = tv.evaluate("window.FR.codice()")
    print("stanza", codice)
    tv.screenshot(path=f"{OUT}/2_sala.png")
    telefoni = []
    for nome in ["Anna", "Bruno"]:
        t = ctx.new_page(); t.set_viewport_size({"width": 430, "height": 900})
        t.on("console", lambda m, n=nome: errori.append(n + ": " + m.text) if m.type == "error" else None)
        t.on("pageerror", lambda e, n=nome: errori.append(n + " pageerror: " + str(e)))
        t.goto(base + f"telefono.html?s={codice}&rete=locale")
        t.fill("input[placeholder='Il tuo nome']", nome)
        t.click("button.ok")
        telefoni.append(t)
    time.sleep(3)
    tv.screenshot(path=f"{OUT}/3_sala_piena.png")
    # «Comincia»: il pulsante verde nella colonna destra della sala
    tv.mouse.click(1000, 588)
    time.sleep(5)
    tv.screenshot(path=f"{OUT}/4_partita.png")
    telefoni[0].screenshot(path=f"{OUT}/5_telefono_a.png", full_page=True)
    mosse = 0
    for giro in range(60):
        for t in telefoni:
            bott = t.query_selector_all("#app .box button:not(.no)")
            titolo = t.query_selector(".titolo")
            if bott and titolo and ("Tocca a te" in titolo.inner_text() or "?" in titolo.inner_text() or "Scegli" in titolo.inner_text() or "Ricerca" in titolo.inner_text() or "Conferma" in bott[0].inner_text() or True):
                if "Sta decidendo" in titolo.inner_text() or "Inviato" in titolo.inner_text() or "finita" in titolo.inner_text(): continue
                try:
                    bott[min(len(bott) - 1, giro % 3)].click(timeout=2000); mosse += 1
                except Exception: pass
        time.sleep(1.2)
        if giro == 12:
            telefoni[0].screenshot(path=f"{OUT}/6_telefono_a.png", full_page=True)
            telefoni[1].screenshot(path=f"{OUT}/6_telefono_b.png", full_page=True)
    tv.screenshot(path=f"{OUT}/7_partita_dopo.png")
    telefoni[0].screenshot(path=f"{OUT}/8_telefono_a.png", full_page=True)
    stato = tv.evaluate("1")
    print("mosse dai telefoni:", mosse)
    b.close()
print("errori:", len(errori))
for e in errori[:15]: print("  ", e[:300])
