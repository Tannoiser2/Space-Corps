extends SceneTree
func _init() -> void:
	Dati.carica()
	var s := Motore.nuova({"giocatori": [{"nome": "A", "ia": true}, {"nome": "B", "ia": true}], "seme": 5})
	var t0 := Time.get_ticks_msec(); var tm := 0; var ti := 0
	for passo in 400:
		if s.finita: break
		var a := Time.get_ticks_usec()
		var ms := Motore.mosse(s)
		var b := Time.get_ticks_usec()
		var m := IA.scegli(s, ms)
		var c := Time.get_ticks_usec()
		tm += b - a; ti += c - b
		if passo % 40 == 0: print(passo, " era ", s.era, " turni ", s.turni, " mosse ", ms.size(), " ", s.attesa.tipo, " ms mosse ", tm / 1000, " ia ", ti / 1000, " -> ", m.testo, " mazzo ", s.mazzo.size(), " prof ", s.giocatori[0].profitto, "/", s.giocatori[1].profitto)
		Motore.applica(s, m)
	print("fine: ", s.finita, " turni ", s.turni, " ", Time.get_ticks_msec() - t0, " ms")
	quit()
