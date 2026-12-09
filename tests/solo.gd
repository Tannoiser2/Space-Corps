extends SceneTree
## Partite automatiche in solitario: il giocatore (IA o mosse a caso) contro la Competizione.
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var quante: int = int(args[0]) if args.size() > 0 else 10
	var modo: String = args[1] if args.size() > 1 else "ia"
	Dati.carica()
	var t0 := Time.get_ticks_msec()
	var finite := 0; var vinte := 0
	for partita in quante:
		seed(500 + partita)
		var s := Motore.nuova({"giocatori": [{"nome": "Io", "ia": true}], "seme": 7000 + partita, "solo": true, "solo_v": modo.ends_with("v")})
		var passi := 0
		var carte_comp := 0
		while not s.finita and passi < 6000:
			passi += 1
			var ms := Motore.mosse(s)
			if ms.is_empty():
				print("ERRORE: nessuna mossa. attesa=", s.attesa, " coda=", s.coda.slice(0, 3)); break
			var m: Dictionary = IA.scegli(s, ms) if (modo.begins_with("ia") or s.attesa.tipo != "azione") else ms[randi_range(0, ms.size() - 1)]
			Motore.applica(s, m)
			for e in s.eventi:
				if e.e == "comp_carta": carte_comp += 1
			for p in s.giocatori:
				if int(p.profitto) < 0 or int(p.team_ris) < 0: print("ERRORE: valori negativi ", p.nome, " ", p.profitto, " ", p.team_ris)
		if s.finita: finite += 1
		if int(s.giocatori[0].profitto) > int(s.giocatori[1].profitto): vinte += 1
		print("partita %d: era %d, turni %d, passi %d, io %d, Competizione %d, carte Competizione %d, contratti %s, colonie %d %s %s" % [partita, s.era, s.turni, passi,
			s.giocatori[0].profitto, s.giocatori[1].profitto, carte_comp, s.contr, s.colonie.size(), "" if s.finita else "NON FINITA", s.get("esito", "")])
		if not s.finita:
			for d in s.diario.slice(-15): print("    ", d.t)
		if partita == 0:
			var per := {}
			for d in s.diario:
				var t: String = d.t
				if t.begins_with("Competizione ottiene") or t.begins_with("Competizione perde"):
					var mot: String = t.substr(t.find("(") + 1).replace(").", "")
					var v: int = int(t.split(" ")[2].replace("Ŧ", ""))
					if t.begins_with("Competizione perde"): v = -v
					per[mot] = int(per.get(mot, 0)) + v
			print("  guadagni della Competizione: ", per)
	print("finite %d/%d, vinte %d, %d ms" % [finite, quante, vinte, Time.get_ticks_msec() - t0])
	quit()
