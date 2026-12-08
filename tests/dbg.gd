extends SceneTree
func _init() -> void:
	Dati.carica()
	var s := Motore.nuova({"giocatori": [{"nome": "A", "ia": true}, {"nome": "B", "ia": true}], "seme": 1003})
	var passi := 0
	while not s.finita and s.turni < 420:
		passi += 1
		Motore.applica(s, IA.scegli(s, Motore.mosse(s)))
	print("era ", s.era, " mazzo ", s.mazzo.size(), " offerte ", s.offerte, " fatti ", s.fatti_era)
	for p in s.giocatori: print(p.nome, " prof ", p.profitto, " mano ", p.mano, " infra ", p.infra, " basi ", p.basi)
	print(s.team)
	for d in s.diario.slice(-14): print(d.t)
	var ms := Motore.mosse(s)
	for m in ms: print("  ", m.testo, "  -> ", IA._valuta(s, s.attesa.g, s.attesa, m))
	quit()
