extends SceneTree
## Verifiche puntuali delle regole: distanze stampate sui tabelloni, valori, contratti.
var errori := 0
func ok(cond: bool, testo: String) -> void:
	if not cond:
		errori += 1; print("FALLITO: ", testo)

func _init() -> void:
	Dati.carica()
	var s := Motore.nuova({"giocatori": [{"nome": "A"}, {"nome": "B"}], "seme": 7})
	# Marinai: tabella «Distanza dalla Terra»
	for c in [["luna", 4], ["llp4", 4], ["slp1", 5], ["slp2", 5], ["halley", 6], ["sisifo", 6], ["phobos", 8], ["deimos", 8], ["marte_n", 9], ["marte_s", 9], ["oltre", 10]]:
		ok(Motore.distanza(s, "terra", c[0]).d == c[1], "Terra-%s = %d (trovato %d)" % [c[0], c[1], Motore.distanza(s, "terra", c[0]).d])
	ok(Motore.distanza(s, "luna", "sisifo").d == 4, "Luna-Sisyphus 4")
	ok(Motore.distanza(s, "marte_n", "marte_s").d == 3, "Marte Nord-Sud 3")
	ok(Motore.distanza(s, "halley", "phobos").d == 5, "Halley-Phobos 5")
	# valore: Infra Movimento 1 + carte
	s.giocatori[0].mano = ["M16", "M05", "T1"]
	var pg := Motore.pagamenti(s, 0, "movimento", {})
	var massimo := 0
	for p in pg: massimo = maxi(massimo, p.v)
	ok(massimo == 10, "Movimento 1 Infra + 3 + 1, raddoppiato dal Tempo = 10 (trovato %d)" % massimo)
	# Cercatori di Pianeti
	s.era = 2
	for c in [["vesta", 3], ["hygiea", 3], ["ceres", 4], ["pallas", 4], ["interamnia", 4], ["europa", 5], ["callisto", 6], ["io", 6], ["ganimede", 6],
			["dione", 7], ["rhea", 7], ["titano", 8], ["oberon", 11], ["tritone", 17], ["plutone", 23], ["caronte", 23], ["oltre", 29]]:
		ok(Motore.distanza(s, "interno", c[0]).d == c[1], "Interno-%s = %d (trovato %d)" % [c[0], c[1], Motore.distanza(s, "interno", c[0]).d])
	for c in [["giapeto", "umbriel", 12], ["titano", "ariel", 13], ["dione", "tritone", 18], ["titano", "tritone", 19], ["rhea", "plutone", 24], ["titano", "caronte", 25],
			["oberon", "tritone", 20], ["ariel", "plutone", 26], ["tritone", "caronte", 26]]:
		ok(Motore.distanza(s, c[0], c[1]).d == c[2], "%s-%s = %d (trovato %d)" % [c[0], c[1], c[2], Motore.distanza(s, c[0], c[1]).d])
		ok(Motore.distanza(s, c[1], c[0]).d == c[2], "%s-%s = %d (trovato %d)" % [c[1], c[0], c[2], Motore.distanza(s, c[1], c[0]).d])
	ok(not Motore.distanza(s, "interno", "vesta").rad and Motore.distanza(s, "interno", "europa").rad, "zona di radiazioni oltre la fascia")
	# Viaggiatori delle Stelle
	s.era = 3
	for c in [["centauri", 20], ["luhman", 30], ["eridani", 50], ["lac9352", 50], ["lac8760", 60], ["cygni", 60], ["indi", 60], ["groom34", 60], ["ceti", 60],
			["kapteyn", 70], ["wolf", 70], ["groom1618", 80], ["gliese", 80], ["ross", 80]]:
		ok(Motore.distanza(s, "sol", c[0]).d == c[1], "Sol-%s = %d (trovato %d)" % [c[0], c[1], Motore.distanza(s, "sol", c[0]).d])
	ok(Motore.distanza(s, "kapteyn", "eridani").d == 60, "Kapteyn-Epsilon Eridani 60")
	ok(Motore.vicine(s, "indi", "lac9352") and not Motore.vicine(s, "indi", "ross"), "regioni vicine")
	# moltiplicatori: 3 + 5, x3, x4 = 96
	var els := [{"mul": false, "v": 3, "vs": -1, "carta": true}, {"mul": false, "v": 5, "vs": -1, "carta": true}, {"mul": true, "v": 3, "vs": -1, "carta": true}, {"mul": true, "v": 4, "vs": -1, "carta": true}]
	ok(Motore._valuta(els, {}).v == 96, "3+5 x3 x4 = 96")
	els = [{"mul": true, "v": 3, "vs": -1, "carta": true}, {"mul": true, "v": 3, "vs": -1, "carta": true}, {"mul": true, "v": 5, "vs": -1, "carta": true}]
	ok(Motore._valuta(els, {}).v == 45, "x3 x3 x5 = 45")
	els = [{"mul": false, "v": 3, "vs": 2, "carta": true}, {"mul": false, "v": 2, "vs": 1, "carta": true}]
	var r := Motore._valuta(els, {})
	ok(r.v == 5 and r.vs == 4, "schermato: 2+2 = 4 (trovato %d/%d)" % [r.v, r.vs])
	print("Regole: %d errori" % errori)
	quit()
