extends SceneTree
## Partite automatiche con mosse casuali o con l'IA: cercano errori e stati impossibili.
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var quante: int = int(args[0]) if args.size() > 0 else 10
	var modo: String = args[1] if args.size() > 1 else "caso"
	Dati.carica()
	var t0 := Time.get_ticks_msec()
	var tot_turni := 0; var finite := 0
	var stat := {}
	for partita in quante:
		var n: int = 2 + partita % 3
		var gioc: Array = []
		var ventures: bool = args.size() > 2 and args[2] == "v"
		var hq_lib: Array = []
		for h in Dati.hq:
			if Motore.contiene(Dati.hq[h].giocatori, n): hq_lib.append(h)
		hq_lib.shuffle()
		if args.size() > 3: hq_lib.push_front(int(args[3]))
		for i in n: gioc.append({"nome": "G%d" % (i + 1), "ia": true, "hq": hq_lib[i] if ventures else 0})
		var s := Motore.nuova({"giocatori": gioc, "seme": 1000 + partita, "ventures": ventures})
		if ventures:
			var nomi: Array = []
			for p in s.giocatori: nomi.append(Dati.hq[int(p.hq)].nome)
			print("HQ: ", nomi)
		var passi := 0
		while not s.finita and passi < 4000:
			passi += 1
			var ms := Motore.mosse(s)
			if ms.is_empty():
				print("ERRORE: nessuna mossa. attesa=", s.attesa); break
			var m: Dictionary
			if modo == "ia" or (modo == "misto" and s.attesa.g == 0): m = IA.scegli(s, ms)
			else: m = ms[randi_range(0, ms.size() - 1)] if s.attesa.tipo != "azione" else _caso_pesato(ms)
			stat[m.t] = int(stat.get(m.t, 0)) + 1
			Motore.applica(s, m)
			var err := _controlla(s)
			if err != "":
				print("ERRORE partita %d passo %d: %s" % [partita, passi, err]); break
		if s.finita: finite += 1
		else:
			print("  mazzo ", s.mazzo.size(), " offerte ", s.offerte, " attesa ", s.attesa)
			for p in s.giocatori: print("  ", p.nome, " ", p.profitto, " mano ", p.mano, " infra ", p.infra)
			print("  team ", s.team)
			for d in s.diario.slice(-12): print("    ", d.t)
			for m in Motore.mosse(s): print("    * ", m.testo, " -> ", IA._valuta(s, s.attesa.g, s.attesa, m))
		tot_turni += s.turni
		var pt: Array = []
		for p in s.giocatori: pt.append(p.profitto)
		print("partita %d (%d gioc.): era %d, turni %d, passi %d, profitti %s, contratti %s, colonie %d%s" % [partita, n, s.era, s.turni, passi, pt, s.contr, s.colonie.size(), "" if s.finita else "  NON FINITA"])
	print("finite %d/%d, turni medi %d, %d ms" % [finite, quante, tot_turni / maxi(1, quante), Time.get_ticks_msec() - t0])
	print(stat)
	quit()

func _caso_pesato(ms: Array) -> Dictionary:
	# evita di passare sempre e di fare sempre Progresso
	var buone: Array = []
	for m in ms:
		if m.t in ["passa", "progresso"] and randf() < 0.85: continue
		buone.append(m)
	if buone.is_empty(): buone = ms
	return buone[randi_range(0, buone.size() - 1)]

func _controlla(s: Dictionary) -> String:
	var viste := {}
	var tutte: Array = s.mazzo + s.scarti
	for o in s.offerte:
		if o != "": tutte.append(o)
	for p in s.giocatori:
		tutte.append_array(p.mano)
		if p.profitto < 0: return "profitto negativo"
		for b in p.basi:
			if p.basi[b] < 0: return "basi negative " + b
	if s.has("t") and s.t.has("giocate"): tutte.append_array(s.t.giocate)
	for id in tutte:
		if viste.has(id): return "carta doppia " + id
		viste[id] = true
	return ""
