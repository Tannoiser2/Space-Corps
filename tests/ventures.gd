extends SceneTree
## Prova ogni HQ di Ventures in partite IA: conta le regole speciali usate e cerca errori.
func _init() -> void:
	Dati.carica()
	var t0 := Time.get_ticks_msec()
	var finite := 0; var tot := 0
	var contr8 := 0
	for h in Dati.hq:
		for n in [2, 3, 4]:
			if not Motore.contiene(Dati.hq[h].giocatori, n): continue
			var altri: Array = []
			for k in Dati.hq:
				if k != h and Motore.contiene(Dati.hq[k].giocatori, n): altri.append(k)
			altri.shuffle()
			var gioc: Array = [{"nome": "Prova", "ia": true, "hq": h}]
			for i in n - 1: gioc.append({"nome": "G%d" % (i + 2), "ia": true, "hq": altri[i]})
			var s := Motore.nuova({"giocatori": gioc, "seme": h * 10 + n, "ventures": true})
			var passi := 0
			var diario_v := {}
			while not s.finita and passi < 5000:
				passi += 1
				var ms := Motore.mosse(s)
				if ms.is_empty():
					print("ERRORE: nessuna mossa ", s.attesa); break
				var m := IA.scegli(s, ms)
				if s.attesa.tipo == "scelta": diario_v[s.attesa.scopo] = int(diario_v.get(s.attesa.scopo, 0)) + 1
				if m.get("migra", false): diario_v["migra"] = int(diario_v.get("migra", 0)) + 1
				if m.get("stabilisci", false): diario_v["stabilisci"] = int(diario_v.get("stabilisci", 0)) + 1
				if m.t in ["riconverti", "razzia"] or m.has("offerta"): diario_v[m.t] = int(diario_v.get(m.t, 0)) + 1
				Motore.applica(s, m)
				for p in s.giocatori:
					if int(p.profitto) < 0 or int(p.team_ris) < 0: print("ERRORE: valori negativi ", p.nome, " ", p.profitto, " ", p.team_ris)
					for b in p.basi:
						if int(p.basi[b]) < 0: print("ERRORE: basi negative ", p.nome, " ", b)
			tot += 1
			if s.finita: finite += 1
			if int(s.contr[7]) > 0: contr8 += 1
			var pt: Array = []
			for p in s.giocatori: pt.append("%s %d%s" % [Dati.hq[int(p.hq)].nome, int(p.profitto), " alt" if int(p.alt) > 0 else ""])
			print("%-20s %d gioc. %s passi %d  %s  %s" % [Dati.hq[h].nome, n, "finita" if s.finita else "NON FINITA", passi, pt, diario_v])
	print("finite %d/%d, ottavo contratto completato in %d, %d ms" % [finite, tot, contr8, Time.get_ticks_msec() - t0])
	quit()
