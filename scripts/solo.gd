class_name Solo
extends RefCounted
## Solitario ufficiale: il giocatore contro la Competizione, un sistema automatico guidato dalle carte
## del mazzo della Competizione (le carte dell'era successiva; Marinai e carte Tempo nell'ultima era).

const ESCLUSI_PROG := ["empatia", "materia", "socio"]
const VANT_SOLO := {
	"competitori": "la Competizione perde 2Ŧ",
	"diversione": "la Competizione perde il profitto appena ottenuto",
	"piratare": "scarta la carta della Competizione e ne rivela un'altra",
	"microbi": "togli un team della Competizione da un sito con vita",
	"incompatibile": "la Competizione perde 1Ŧ per ogni carta con Rivelazione nelle offerte",
	"intercettazione": "fai un altro turno dopo questo",
	"fuga": "prendi tu la carta Progresso (e il premio)",
	"mercato21": "ottieni 2Ŧ (anche la Competizione ottiene 2Ŧ)",
	"mercato32": "ottieni 2Ŧ (anche la Competizione ottiene 2Ŧ)",
	"rubare": "riprendi le prime due carte non Vantaggio dai tuoi scarti",
	"sabotaggio": "togli un team della Competizione da un sito o da un contratto",
	"recupero_nome": "ottieni 1Ŧ e prendi tutte le carte Iniziali dalle offerte",
}

static func comp(s: Dictionary) -> int:
	return int(s.get("comp", -1)) if s.get("solo", false) else -1

static func io(s: Dictionary) -> int:
	return 0

## Aggiunge la Competizione come secondo "giocatore" senza mano ne' HQ.
static func prepara_partita(s: Dictionary, colore_mio: int) -> void:
	var basi := {}
	for b in Dati.BASI: basi[b] = Dati.BASI_NUM[b]
	s.giocatori.append({"nome": "Competizione", "ia": false, "comp": true, "livello": 2, "hq": 0, "colore": (colore_mio + 1) % 4,
		"profitto": 0, "mano": [], "infra": {}, "team_ris": 12, "basi": basi, "gen": 0, "riv": 0, "prog": [], "oltre": [],
		"eredita": null, "passato": false, "adatt_marinai": false, "alt": -1, "alt_avv": -1, "primo": 0})
	s["solo"] = true
	s["comp"] = s.giocatori.size() - 1
	s["comp_mazzo"] = []
	s["comp_contr"] = []
	s["comp_carta"] = ""
	s["comp_tre"] = 0
	s["solo_ultimo"] = false
	s["comp_otto"] = false
	s["esito"] = ""

## Mani e mazzi dell'era (al posto della preparazione multigiocatore).
static func mani(s: Dictionary, iniziali: Array, altre: Array) -> void:
	var era: int = s.era
	var k := comp(s)
	var me: Dictionary = s.giocatori[0]
	s["oltre_prec"] = {"io": 1 in me.oltre, "comp": 1 in s.giocatori[k].oltre}
	for p in s.giocatori:
		p.mano = []; p.passato = false
	# il mio mazzo dell'era
	Motore._mescola(s, altre)
	if era == 1:
		me.mano.append(iniziali[0])          # Motore chimico
		iniziali.remove_at(0)
		Motore._mescola(s, iniziali)
	else:
		Motore._mescola(s, iniziali)
		me.mano.append(iniziali.pop_back()); me.mano.append(iniziali.pop_back())
	var mazzo: Array = altre
	mazzo.append_array(iniziali)
	s.mazzo = mazzo
	# il mazzo della Competizione: le carte dell'era successiva (Marinai e carte Tempo nei Viaggiatori)
	var era_c: int = [0, 2, 3, 1][era]
	var c_ini: Array = []; var c_alt: Array = []
	for id in Dati.carte:
		var c: Dictionary = Dati.carte[id]
		if c.get("tempo", false):
			if era == 3: c_alt.append(id)
			continue
		if int(c.era) != era_c: continue
		if c.iniziale: c_ini.append(id)
		else: c_alt.append(id)
	c_ini.sort(); c_alt.sort()
	Motore._mescola(s, c_ini)
	var sopra: Array = c_ini.slice(0, 6)
	c_alt.append_array(c_ini.slice(6))
	Motore._mescola(s, c_alt)
	c_alt.append_array(sopra)
	s.comp_mazzo = c_alt
	s.oltre_disp = [1] if era < 3 else []

## Dopo il piazzamento normale: basi e team della Competizione, carte Progresso e colonie del solitario, primo turno.
static func dopo_prepara(s: Dictionary) -> void:
	var era: int = s.era
	var k := comp(s)
	var cp: Dictionary = s.giocatori[k]
	for b in Dati.BASI: cp.basi[b] = Dati.BASI_NUM[b]
	if era == 1:
		for b in ["sicurezza", "sfruttamento", "scudi"]: cp.basi[b] = 0
	cp.team_ris = 12
	cp.oltre = []
	s.comp_contr = []
	s.comp_otto = false
	s.solo_ultimo = false
	var resto: Array = []
	for id in s.prog_disp:
		if not Dati.progresso[id].chiave in ESCLUSI_PROG: resto.append(id)
	s.prog_disp = resto
	if era == 3:
		s.col_disp = []
		for nome_c in Dati.colonie:
			if Motore.contiene(Dati.colonie[nome_c].giocatori, 1): s.col_disp.append(nome_c)
		s.col_disp.sort()
		if not s.oltre_prec.io: poni_team(s, "centauri")
		poni_team(s, "luhman")
	s.comp_tre = 3 if (era >= 2 and s.oltre_prec.comp) else 1
	s.turno = k
	s.coda = []
	if era == 2 and s.giocatori[0].adatt_marinai:
		s.giocatori[0].adatt_marinai = false
		s.coda.append({"op": "progresso", "g": 0, "tipo": "adattamento"})
	s.coda.append({"op": "turno_inizio"})

# ------------------------------------------------------------------ team e basi della Competizione
static func team_comp(s: Dictionary, sid: String) -> int:
	var k := comp(s)
	for i in s.team.size():
		if int(s.team[i].g) == k and s.team[i].sito == sid: return i
	return -1

static func poni_team(s: Dictionary, sid: String) -> int:
	var k := comp(s)
	var cp: Dictionary = s.giocatori[k]
	if int(cp.team_ris) <= 0: return -1
	cp.team_ris -= 1
	var ti := -1
	for i in s.team.size():
		if int(s.team[i].g) == k and s.team[i].get("fuori", false): ti = i; break
	if ti < 0:
		s.team.append({"g": k, "sito": sid, "pista": 0, "fermo": true})
		ti = s.team.size() - 1
	else:
		s.team[ti] = {"g": k, "sito": sid, "pista": 0, "fermo": true}
	s.eventi.append({"e": "muovi", "team": ti, "da": "", "a": sid})
	Motore.diario(s, "La Competizione pone un team su %s." % Dati.sito(s.era, sid).nome, k)
	return ti

static func togli_team(s: Dictionary, ti: int) -> void:
	var t: Dictionary = s.team[ti]
	var sid: String = t.sito
	if sid != "" and s.siti.has(sid) and int(s.siti[sid].rec) == ti: s.siti[sid].rec = -1
	t.sito = ""; t["fuori"] = true
	s.giocatori[comp(s)].team_ris += 1
	s.eventi.append({"e": "muovi", "team": ti, "da": sid, "a": ""})

static func ha_base(s: Dictionary, sid: String) -> bool:
	return not Motore.basi_sito(s, sid).is_empty()

static func _base_casuale(s: Dictionary) -> String:
	var cp: Dictionary = s.giocatori[comp(s)]
	var tot := 0
	for b in Dati.BASI: tot += int(cp.basi[b])
	if tot <= 0: return ""
	var r: int = Motore._rnd(s) % tot
	for b in Dati.BASI:
		r -= int(cp.basi[b])
		if r < 0: return b
	return ""

## Pone una base della Competizione presa a caso dalla tazza e applica l'Evento Corrispondenza Base.
static func poni_base(s: Dictionary, sid: String, i: int) -> void:
	var k := comp(s)
	var cp: Dictionary = s.giocatori[k]
	var tipo := _base_casuale(s)
	if tipo == "": return
	var corrisponde: bool = tipo in Motore.tipi_possibili(s, k, sid, i)
	cp.basi[tipo] -= 1
	var st: Dictionary = s.siti[sid]
	st.b[i].append({"g": k, "tipo": tipo})
	s.eventi.append({"e": "base", "g": k, "sito": sid, "i": i, "tipo": tipo})
	Motore.diario(s, "La Competizione pone una base %s su %s%s." % [Dati.BASI_NOME[tipo], Dati.sito(s.era, sid).nome, "" if corrisponde else " (nessun evento)"], k)
	var rec: int = int(st.rec)
	if rec >= 0 and int(s.team[rec].g) == 0 and s.team[rec].sito == sid and not s.get("comp_compensato_" + sid, false):
		Motore.guadagna(s, 0, 2, "la Competizione costruisce sulla tua scoperta")
	if not corrisponde: return
	var t: Dictionary = Motore.tessera(s, sid, i) if not Dati.sito(s.era, sid).caselle.is_empty() else {}
	var reg := Dati.regione_di(s.era, sid)
	match tipo:
		"attrazione": _guadagno_prod(s, 1, "base Attrazione")
		"biolab": Motore.guadagna(s, k, 2, "base Bio Lab")
		"raffineria", "sfruttamento":
			var x: int = maxi(0, int(t.get("P", 0))) + (1 if tipo == "raffineria" else 0)
			if tipo == "sfruttamento" and s.era == 3: x += int(t.get("col", 0))
			if tipo == "sfruttamento": st.sf[i] = true
			_guadagno_prod(s, x, "base " + Dati.BASI_NOME[tipo])
		"industriale":
			var libero := ""
			for st2 in Dati.tab(s.era).siti:
				if st2.id == sid or st2.tipo in ["casa", "oltre", "orione"]: continue
				var r2 := Dati.regione_di(s.era, st2.id)
				if r2 != reg and not (s.era == 3 and Motore.vicine(s, reg, r2)): continue
				if Motore.team_in(s, st2.id).is_empty() and Motore.basi_sito(s, st2.id).is_empty(): libero = st2.id; break
			if libero != "" and poni_team(s, libero) >= 0: pass
			else: Motore.guadagna(s, k, 1, "base Industriale")
		"ricerca":
			if int(s.giocatori[0].profitto) > int(cp.profitto): Motore.guadagna(s, k, 1, "base Ricerca")
		"sicurezza":
			if _conta_basi(s, 0, "sicurezza") < _conta_basi(s, k, "sicurezza"): Motore.guadagna(s, 0, -1, "base Sicurezza della Competizione")
		"scudi":
			if not (Motore.ha_prog(s, 0, "radiazioni") or (_infra_schermata(s, "movimento") and _infra_schermata(s, "costruzione"))):
				Motore.guadagna(s, k, 1, "Fabbrica di Scudi")
		"spazioporto":
			var altre: int = _conta_basi(s, k, "") - 1
			if s.era < 3:
				if altre >= s.era and 1 in s.oltre_disp:
					s.oltre_disp.erase(1); cp.oltre.append(1)
					Motore.diario(s, "La Competizione prende il segnalino 1º Oltre.", k)
			else:
				for o in ["orione_no", "orione_ne", "orione_so"]:
					if not Motore.team_in(s, o).is_empty(): continue
					var vicina := false
					for v in Dati.tab(3).vicini[Dati.regione_di(3, o)]:
						if s.colonie.has(v[0]) and int(s.colonie[v[0]].g) == k: vicina = true
					if vicina and poni_team(s, o) >= 0:
						Motore.guadagna(s, k, 5 if s.orione == 0 else 2, "Braccio di Orione")
						s.orione += 1
						break

static func _guadagno_prod(s: Dictionary, n: int, motivo: String) -> void:
	if n <= 0: return
	Motore.guadagna(s, comp(s), n, motivo)
	s.coda.push_front({"op": "finestra", "ev": "comp_produzione", "dati": {"n": n}})

static func _conta_basi(s: Dictionary, g: int, tipo: String) -> int:
	var n := 0
	for sid in s.siti:
		for b in Motore.basi_sito(s, sid):
			if int(b.g) == g and (tipo == "" or Motore.e_tipo(s, b, tipo)): n += 1
	return n

static func _infra_schermata(s: Dictionary, tipo: String) -> bool:
	for el in Motore.infra_elementi(s, 0, tipo):
		if int(el.vs) >= 0: return true
	return false

# ------------------------------------------------------------------ turno della Competizione
static func turno(s: Dictionary) -> void:
	s.t["comp_giri"] = 0
	rivela(s)

static func rivela(s: Dictionary) -> void:
	var k := comp(s)
	s.t["comp_giri"] = int(s.t.get("comp_giri", 0)) + 1
	if s.comp_mazzo.is_empty() or int(s.t.comp_giri) > 12:
		if s.comp_mazzo.is_empty(): Motore.diario(s, "Il mazzo della Competizione è finito.", k)
		return
	var c: String = s.comp_mazzo.pop_back()
	s.comp_carta = c
	s.eventi.append({"e": "comp_carta", "carta": c})
	Motore.diario(s, "La Competizione rivela: %s." % descrivi(s, c), k)
	s.coda.push_front({"op": "comp_esegui", "carta": c})
	s.coda.push_front({"op": "finestra", "ev": "comp_carta", "dati": {"carta": c}})

static func esegui(s: Dictionary, c: String) -> void:
	if s.t.get("comp_annulla", false):
		s.t.comp_annulla = false
		rivela(s); return
	var esito := _risolvi(s, c)
	if esito == "altra":
		Motore.diario(s, "L'azione non si può svolgere: la Competizione rivela un'altra carta.", comp(s))
		rivela(s)

static func descrivi(s: Dictionary, c: String) -> String:
	var a: Dictionary = Dati.competizione.get(c, {})
	match String(a.get("tipo", "")):
		"sito":
			var nomi: Array = []
			for x in a.siti: nomi.append(Dati.sito(s.era, x).nome)
			return "Azione Sito " + " / ".join(nomi)
		"sito_id":
			return "Azione Sito sul sito %s %s%s" % ["con numero più alto" if a.quale == "maggiore" else "con numero più basso", a.parita, (" (colonia %d)" % int(a.colonia)) if a.has("colonia") else ""]
		"stella": return "%s (colonia %d)" % [Dati.sito(3, a.sito).nome, int(a.colonia)]
		"scoperta":
			if int(a.n) == 0: return "Contratto %d" % int(a.contratto)
			return "%s e contratto %d" % ["una Scoperta" if int(a.n) == 1 else "due Scoperte", int(a.contratto)]
		"offerte":
			var caselle: Array = []
			for x in a.caselle: caselle.append(str(int(x)))
			var t: String = "Offerte %s" % ", ".join(caselle)
			var ic: Array = []
			for x in a.icone: ic.append({"era": "simbolo dell'era", "vantaggio": "Vantaggio"}.get(x, Dati.AZIONI_NOME.get(x, x)))
			if not ic.is_empty(): t += " (premia: %s)" % ", ".join(ic)
			if a.has("progresso"):
				var nome_p: String = a.progresso
				for id in Dati.progresso:
					if Dati.progresso[id].chiave == a.progresso: nome_p = Dati.progresso[id].nome
				t = "toglie %s, poi %s" % [nome_p, t]
			return t
	return c

static func _risolvi(s: Dictionary, c: String) -> String:
	var a: Dictionary = Dati.competizione.get(c, {})
	match String(a.get("tipo", "")):
		"sito": return _sito_lista(s, a.siti)
		"sito_id":
			var sid := _sito_per_numero(s, String(a.quale), String(a.parita))
			if sid == "": return "altra" if s.era < 3 else "fine"
			if s.era == 3: return _stella(s, sid, int(a.get("colonia", 0)))
			_azione_sito(s, sid)
			return "fatto"
		"stella": return _stella(s, a.sito, int(a.colonia))
		"scoperta": return _scoperta(s, int(a.n), int(a.contratto))
		"offerte":
			if a.has("progresso"): _progresso(s, String(a.progresso), bool(a.prereq))
			_offerte(s, a.caselle, a.icone)
			return "fatto"
	return "fatto"

static func _disponibile(s: Dictionary, sid: String) -> bool:
	if not s.siti.has(sid): return false
	if s.era == 3: return not s.colonie.has(sid) and not _base_di(s, sid, 0)
	return not ha_base(s, sid)

static func _base_di(s: Dictionary, sid: String, g: int) -> bool:
	for b in Motore.basi_sito(s, sid):
		if int(b.g) == g: return true
	return false

## Regole aggiornate del solitario (Ventures): sito con team della Competizione con il numero piu' alto o piu' basso.
static func _sito_con_team(s: Dictionary, piu_alto: bool) -> String:
	var meglio := ""; var num := -1
	for st in Dati.tab(s.era).siti:
		var n: int = int(st.solo)
		if n <= 0 or team_comp(s, st.id) < 0: continue
		if s.era < 3 and not _disponibile(s, st.id): continue
		if s.era == 3 and (s.colonie.has(st.id) or _base_di(s, st.id, 0)): continue
		if meglio == "" or (n > num if piu_alto else n < num): meglio = st.id; num = n
	return meglio

static func _sito_lista(s: Dictionary, siti: Array) -> String:
	var liberi: Array = []
	for x in siti:
		if _disponibile(s, x): liberi.append(x)
	if liberi.is_empty() and s.get("solo_v", false):
		var alt := ""
		if siti.size() > 1: alt = _sito_con_team(s, true)
		elif _base_di(s, siti[0], 0): alt = _sito_con_team(s, true)
		else: alt = _sito_con_team(s, false)
		if alt == "": return "altra"
		Motore.diario(s, "Il sito ha già una base: l'Azione Sito si svolge su %s." % Dati.sito(s.era, alt).nome, comp(s))
		_azione_sito(s, alt)
		return "fatto"
	if liberi.is_empty(): return "altra"
	var scelto: String = liberi[0]
	for x in liberi:
		if team_comp(s, x) >= 0: scelto = x; break
	_azione_sito(s, scelto)
	return "fatto"

static func _sito_per_numero(s: Dictionary, quale: String, parita: String) -> String:
	var cand: Array = []
	for st in Dati.tab(s.era).siti:
		var n: int = int(st.solo)
		if n <= 0: continue
		if (n % 2 == 0) != (parita == "pari"): continue
		if not _disponibile(s, st.id): continue
		cand.append([n, st.id])
	cand.sort_custom(func(a, b): return a[0] > b[0] if quale == "maggiore" else a[0] < b[0])
	for c in cand:
		if team_comp(s, c[1]) >= 0: return c[1]
	return cand[0][1] if not cand.is_empty() else ""

static func _sicurezza_mia(s: Dictionary, sid: String) -> void:
	var reg := Dati.regione_di(s.era, sid)
	for sid2 in s.siti:
		var r2 := Dati.regione_di(s.era, sid2)
		if r2 != reg and not (s.era == 3 and Motore.vicine(s, reg, r2)): continue
		for b in Motore.basi_sito(s, sid2):
			if int(b.g) == 0 and Motore.e_tipo(s, b, "sicurezza"):
				if Motore.pesca(s, 0) != "": Motore.diario(s, "La tua base Sicurezza ti fa pescare una carta.", 0)
				return

## Azione Sito nelle ere Marinai e Cercatori di Pianeti.
static func _azione_sito(s: Dictionary, sid: String) -> void:
	_sicurezza_mia(s, sid)
	var st: Dictionary = Dati.sito(s.era, sid)
	var ti := team_comp(s, sid)
	if st.caselle.is_empty():
		if ti < 0: poni_team(s, sid)
		else:
			togli_team(s, ti); poni_base(s, sid, 0)
		return
	var vuota := -1
	for i in st.caselle.size():
		if int(s.siti[sid].t[i]) < 0: vuota = i; break
	if vuota >= 0:
		if ti < 0:
			if poni_team(s, sid) < 0: Motore._scopri(s, comp(s), sid, vuota, Motore._pila_di(s, sid, vuota))
		else:
			Motore._scopri(s, comp(s), sid, vuota, Motore._pila_di(s, sid, vuota))
			togli_team(s, ti); poni_base(s, sid, maxi(0, _casella_con_tessera(s, sid)))
		return
	if ti < 0: poni_team(s, sid)
	else:
		togli_team(s, ti); poni_base(s, sid, maxi(0, _casella_con_tessera(s, sid)))

static func _casella_con_tessera(s: Dictionary, sid: String) -> int:
	for i in s.siti[sid].t.size():
		if int(s.siti[sid].t[i]) >= 0: return i
	return -1

## Azione Scoperta e Contratto.
static func _scoperta(s: Dictionary, n: int, contr: int) -> String:
	var k := comp(s)
	var fatto := false
	if s.era < 3:
		var usati := {}
		for volta in n:
			var meglio := ""; var num := -1
			for st in Dati.tab(s.era).siti:
				if usati.has(st.id) or team_comp(s, st.id) < 0 or ha_base(s, st.id): continue
				if Motore._caselle_esplorabili(s, st.id).is_empty(): continue
				if int(st.solo) > num: num = int(st.solo); meglio = st.id
			if meglio == "": break
			usati[meglio] = true
			var i: int = Motore._caselle_esplorabili(s, meglio)[0]
			if Motore._scopri(s, k, meglio, i, Motore._pila_di(s, meglio, i)):
				s.siti[meglio].rec = team_comp(s, meglio)
				fatto = true
	var r: int = contr - 1
	if r >= 0 and int(s.contr[r]) < int(s.era):
		if r in s.comp_contr:
			s.comp_contr.erase(r)
			s.giocatori[k].team_ris += 1
			Motore._reclama(s, k, r)
			fatto = true
		elif int(s.giocatori[k].team_ris) > 0:
			s.comp_contr.append(r)
			s.giocatori[k].team_ris -= 1
			Motore.diario(s, "La Competizione pone un team sul contratto %d." % contr, k)
			fatto = true
	return "fatto" if fatto else "altra"

## Un contratto completato da chiunque libera il team della Competizione che ci stava sopra.
static func contratto_preso(s: Dictionary, r: int) -> void:
	if r in s.comp_contr:
		s.comp_contr.erase(r)
		s.giocatori[comp(s)].team_ris += 1

static func _progresso(s: Dictionary, chiave: String, prereq: bool) -> void:
	var k := comp(s)
	var cp: Dictionary = s.giocatori[k]
	if prereq:
		var ok := true
		match chiave:
			"radiazioni": ok = Motore.conta_prog(s, k, "adattamento") >= 1
			"salto": ok = Motore.ha_prog(s, k, "trasmettitore")
			"figli": ok = Motore.conta_prog(s, k, "avanzamento") >= 2
		if not ok: return
	var scelto := ""
	for id in s.prog_disp:
		if Dati.progresso[id].chiave != chiave: continue
		if scelto == "" or int(Dati.progresso[id].premio) > int(Dati.progresso[scelto].premio): scelto = id
	if scelto == "": return
	var c: Dictionary = Dati.progresso[scelto]
	s.prog_disp.erase(scelto)
	cp.prog.append(scelto)
	Motore.diario(s, "La Competizione toglie la carta %s." % c.nome, k)
	if int(c.premio) > 0: Motore.guadagna(s, k, int(c.premio), c.nome)
	s.coda.push_front({"op": "finestra", "ev": "comp_progresso", "dati": {"id": scelto, "premio": int(c.premio)}})

static func _corrisponde(s: Dictionary, c: String, icone: Array) -> int:
	var carta: Dictionary = Dati.carte[c]
	var tipi := {}
	for o in carta.opzioni: tipi[o.tipo] = true
	var n := 0
	for ic in icone:
		match String(ic):
			"vantaggio":
				if carta.vantaggio != "": n += 1
			"era":
				match int(s.era):
					1:
						if carta.infra:
							for t in ["movimento", "esplorazione", "costruzione"]:
								if tipi.has(t): n += 1
					2: n += (1 if tipi.has("rivelazione") else 0) - (1 if tipi.has("genetica") else 0)
					3: n += (1 if tipi.has("genetica") else 0) - (1 if tipi.has("rivelazione") else 0)
			_:
				if tipi.has(ic): n += 1
	return n

static func _offerte(s: Dictionary, caselle: Array, icone: Array) -> void:
	var k := comp(s)
	var tot := 0
	for x in caselle:
		var i: int = int(x) - 1
		var c: String = s.offerte[i]
		if c == "": continue
		tot += _corrisponde(s, c, icone)
		s.scarti.append(c); s.offerte[i] = ""
	if tot != 0: Motore.guadagna(s, k, tot, "carte scartate dalle offerte")
	riempi_offerte(s)
	s.coda.push_front({"op": "finestra", "ev": "comp_offerte", "dati": {}})

## Ripristina le offerte una alla volta: un Vantaggio rivelato agisce per la Competizione.
static func riempi_offerte(s: Dictionary) -> void:
	for i in 4:
		var guardia := 0
		while s.offerte[i] == "" and not s.mazzo.is_empty() and guardia < 20:
			guardia += 1
			var c: String = s.mazzo.pop_back()
			if s.mazzo.is_empty() and not s.mazzo_vuoto:
				s.mazzo_vuoto = true
				Motore.diario(s, "Il tuo mazzo è finito.")
			if Dati.carte[c].vantaggio != "":
				Motore.diario(s, "Rivelato il Vantaggio %s: agisce per la Competizione." % Dati.carte[c].titolo, comp(s))
				s.scarti.append(c)
				_vantaggio_comp(s, c)
			else:
				s.offerte[i] = c

static func _scarta_carte_con(s: Dictionary, tipo: String, anche_offerte: bool) -> int:
	var me: Dictionary = s.giocatori[0]
	var n := 0
	for id in me.mano.duplicate():
		for o in Dati.carte[id].opzioni:
			if o.tipo == tipo:
				me.mano.erase(id); s.scarti.append(id); n += 1; break
	if anche_offerte:
		for i in 4:
			var id2: String = s.offerte[i]
			if id2 == "": continue
			for o in Dati.carte[id2].opzioni:
				if o.tipo == tipo:
					s.scarti.append(id2); s.offerte[i] = ""; break
	return n

static func _vantaggio_comp(s: Dictionary, c: String) -> void:
	var k := comp(s)
	var me: Dictionary = s.giocatori[0]
	match String(Dati.carte[c].vantaggio):
		"competitori": Motore.guadagna(s, 0, -2, "Competitori")
		"diversione":
			if _scarta_carte_con(s, "produzione", false) == 0: Motore.guadagna(s, k, 1, "Diversione")
			else: Motore.diario(s, "Diversione: scarti le carte Produzione.", 0)
		"piratare":
			_scarta_carte_con(s, "ricerca", true)
			Motore.diario(s, "Piratare: scarti le carte Ricerca dalla mano e dalle offerte.", 0)
		"microbi":
			_scarta_carte_con(s, "genetica", true)
			Motore.diario(s, "Microbi ostili: scarti le carte Genetica dalla mano e dalle offerte.", 0)
		"incompatibile":
			var peggiore := ""
			for slot in me.infra:
				var id: String = me.infra[slot]
				if id != "" and int(Dati.carte[id].era) < int(s.era) and (peggiore == "" or me.infra[peggiore] < id): peggiore = slot
			if peggiore != "":
				Motore.diario(s, "Incompatibile: perdi l'Infra %s." % Dati.carte[me.infra[peggiore]].titolo, 0)
				me.infra[peggiore] = ""
		"intercettazione": s.t["comp_extra"] = true
		"fuga":
			var opz: Array = [{"testo": "Perdi 2Ŧ", "ia": 1.0, "perdi": true}]
			for id in me.prog:
				opz.append({"testo": "Rimetti sulla plancia la carta %s" % Dati.progresso[id].nome, "ia": 0.2, "id": id})
			if opz.size() == 1: Motore.guadagna(s, 0, -2, "Perdita")
			else: Motore.chiedi(s, 0, "perdita", "Perdita: cosa scegli?", opz)
		"mercato21", "mercato32": Motore.guadagna(s, k, 2, "Influenza sul mercato")
		"rubare":
			var n: int = me.mano.size() / 2
			for volta in n:
				s.coda.push_front({"op": "solo_scarto"})
		"sabotaggio":
			var opz2: Array = []
			var mie_basi := {}
			for b in Motore._mie_basi(s, 0): mie_basi[b.sito] = true
			mie_basi[Dati.casa(s.era)] = true
			for ti in s.team.size():
				var t: Dictionary = s.team[ti]
				if int(t.g) != 0 or t.sito == "" or t.get("fuori", false) or mie_basi.has(t.sito): continue
				for d in mie_basi:
					opz2.append({"testo": "Team da %s a %s" % [Dati.sito(s.era, t.sito).nome, Dati.sito(s.era, d).nome], "ia": randf(), "team": ti, "sito": d})
			if not opz2.is_empty(): Motore.chiedi(s, 0, "sposta_obbligo", "Sabotaggio: quale team sposti su una tua base?", opz2)
		"recupero_nome":
			Motore.guadagna(s, k, 1, "Recuperare")
			for i in 4:
				if s.offerte[i] != "" and Dati.carte[s.offerte[i]].iniziale:
					s.scarti.append(s.offerte[i]); s.offerte[i] = ""

## Era Viaggiatori delle Stelle: Azione Sito su un sistema stellare.
static func _stella(s: Dictionary, sid: String, colonia: int, gia := false) -> String:
	var k := comp(s)
	if s.get("solo_v", false) and not gia:
		var mia_col: bool = s.colonie.has(sid) and int(s.colonie[sid].g) == 0
		if mia_col or (_base_di(s, sid, 0) and not s.colonie.has(sid)):
			var alt := _sito_con_team(s, mia_col)
			if alt == "": return "altra"
			Motore.diario(s, "La Competizione si sposta su %s." % Dati.sito(3, alt).nome, k)
			return _stella(s, alt, colonia, true)
		if s.colonie.has(sid) and int(s.colonie[sid].g) == k:
			Motore.guadagna(s, k, int(Dati.colonie[s.colonie[sid].nome].valore), "colonia " + String(s.colonie[sid].nome))
			return "fatto"
	if _base_di(s, sid, 0) or s.colonie.has(sid): return "fine"
	_sicurezza_mia(s, sid)
	var st: Dictionary = Dati.sito(3, sid)
	var ti := team_comp(s, sid)
	if ti < 0:
		poni_team(s, sid); return "fatto"
	var ha_base_c := _base_di(s, sid, k)
	if ha_base_c:
		_colonia(s, sid, colonia); return "fatto"
	var vuote: Array = []
	for i in st.caselle.size():
		if int(s.siti[sid].t[i]) < 0: vuote.append(i)
	var e: int = int(st.e)
	if vuote.is_empty():
		_basi_stella(s, sid)
		if e in [4, 7]: _colonia(s, sid, colonia)
		return "fatto"
	for i in vuote: Motore._scopri(s, k, sid, i, Motore._pila_di(s, sid, i))
	if e == 4:
		_basi_stella(s, sid)
		_colonia(s, sid, colonia)
	return "fatto"

static func _basi_stella(s: Dictionary, sid: String) -> void:
	for i in s.siti[sid].t.size():
		if int(s.siti[sid].t[i]) >= 0 and s.siti[sid].b[i].is_empty(): poni_base(s, sid, i)

static func _colonia(s: Dictionary, sid: String, numero: int) -> void:
	var k := comp(s)
	if s.col_disp.is_empty(): return
	var scelta := ""; var dist := 999
	for nome_c in s.col_disp:
		var n: int = int(Dati.colonie[nome_c].get("solo", -1))
		if n < 0: continue
		var d: int = absi(n - numero)
		if d < dist or (d == dist and n < int(Dati.colonie[scelta].solo)): dist = d; scelta = nome_c
	if scelta == "": scelta = s.col_disp[0]
	var c: Dictionary = Dati.colonie[scelta]
	s.col_disp.erase(scelta)
	s.colonie[sid] = {"nome": scelta, "g": k}
	s.eventi.append({"e": "colonia", "regione": sid, "g": k, "nome": scelta})
	Motore.diario(s, "La Competizione fonda la colonia %s su %s." % [scelta, Dati.sito(3, sid).nome], k)
	Motore.guadagna(s, k, int(c.valore), "colonia " + scelta)
	for ti in s.team.size():
		var t: Dictionary = s.team[ti]
		if t.sito != sid: continue
		if int(t.g) == k: togli_team(s, ti)
		else:
			Motore._muovi(s, ti, "sol", true)
			Motore.diario(s, "Il tuo team su %s torna a Sol." % Dati.sito(3, sid).nome, 0)
	for r in s.colonie:
		var col: Dictionary = s.colonie[r]
		if int(col.g) != 0: continue
		var eff: String = Dati.colonie[col.nome].effetto
		if eff == "avv_colonizza_1": Motore.guadagna(s, 0, 1, "colonia " + col.nome)
		elif eff == "avv_colonizza_2": Motore.guadagna(s, 0, 2, "colonia " + col.nome)
	if Motore.colonie_di(s, k).size() >= 8:
		s.comp_otto = true
		Motore.diario(s, "La Competizione ha otto colonie: l'era finisce.", k)

# ------------------------------------------------------------------ Vantaggi giocati dal giocatore
static func vantaggio_possibile(s: Dictionary, carta: String, ev: String, dati: Dictionary) -> bool:
	if not carta in s.giocatori[0].mano: return false
	var k: String = Dati.carte[carta].vantaggio
	var mio: bool = int(s.turno) == 0
	match ev:
		"inizio_turno":
			if not mio: return false
			match k:
				"competitori": return true
				"intercettazione": return not s.t.get("extra", false)
				"recupero_nome": return true
				"microbi": return not _siti_vita_comp(s).is_empty()
		"fine_turno":
			if not mio: return false
			if k == "incompatibile": return true
			if k == "sabotaggio": return not _bersagli_sabotaggio(s).is_empty()
		"comp_carta": return k == "piratare"
		"comp_produzione": return k == "diversione"
		"comp_progresso": return k == "fuga"
		"comp_offerte": return k == "rubare" and _carte_rubabili(s) > 0
		"contratto": return k in ["mercato21", "mercato32"] and int(dati.get("chi", -1)) == 0
	return false

static func _siti_vita_comp(s: Dictionary) -> Array:
	var out: Array = []
	for sid in s.siti:
		if team_comp(s, sid) < 0: continue
		for kk in s.siti[sid].t:
			if kk >= 0 and "v" in Dati.tessere[kk].icone: out.append(sid); break
	return out

static func _bersagli_sabotaggio(s: Dictionary) -> Array:
	var out: Array = []
	for ti in s.team.size():
		var t: Dictionary = s.team[ti]
		if int(t.g) == comp(s) and t.sito != "" and not t.get("fuori", false):
			out.append({"testo": "Togli il team da %s" % Dati.sito(s.era, t.sito).nome, "ia": 1.0, "team": ti})
	for r in s.comp_contr:
		out.append({"testo": "Togli il team dal contratto %d" % (int(r) + 1), "ia": 1.5, "contratto": r})
	return out

static func _carte_rubabili(s: Dictionary) -> int:
	var n := 0
	for id in s.scarti:
		if Dati.carte.has(id) and Dati.carte[id].vantaggio == "" and not Dati.carte[id].get("tempo", false): n += 1
	return n

static func vantaggio_tuo(s: Dictionary, carta: String, dati: Dictionary) -> void:
	var k := comp(s)
	var me: Dictionary = s.giocatori[0]
	match String(Dati.carte[carta].vantaggio):
		"competitori": Motore.guadagna(s, k, -2, "Competitori")
		"diversione": Motore.guadagna(s, k, -int(dati.get("n", 0)), "Diversione")
		"piratare": s.t["comp_annulla"] = true
		"microbi":
			var opz: Array = []
			for sid in _siti_vita_comp(s):
				opz.append({"testo": "Togli il team da %s" % Dati.sito(s.era, sid).nome, "ia": 1.0, "team": team_comp(s, sid)})
			Motore.chiedi(s, 0, "togli_comp", "Microbi ostili: quale team della Competizione togli?", opz)
		"incompatibile":
			var n := 0
			for id in s.offerte:
				if id == "": continue
				for o in Dati.carte[id].opzioni:
					if o.tipo == "rivelazione": n += 1; break
			Motore.guadagna(s, k, -n, "Incompatibile")
		"intercettazione": s.t["extra"] = true
		"fuga":
			var id: String = dati.id
			var cp: Dictionary = s.giocatori[k]
			cp.prog.erase(id)
			if int(dati.premio) > 0: Motore.guadagna(s, k, -int(dati.premio), "Perdita")
			s.prog_disp.append(id)
			Motore._prendi_progresso(s, 0, id)
		"mercato21", "mercato32":
			Motore.guadagna(s, 0, 2, "Influenza sul mercato")
			Motore.guadagna(s, k, 2, "Influenza sul mercato")
		"rubare":
			var presi := 0
			for i in range(s.scarti.size() - 1, -1, -1):
				if presi >= 2: break
				var id2: String = s.scarti[i]
				if Dati.carte.has(id2) and Dati.carte[id2].vantaggio == "" and not Dati.carte[id2].get("tempo", false):
					s.scarti.remove_at(i); me.mano.append(id2); presi += 1
		"sabotaggio":
			Motore.chiedi(s, 0, "togli_comp", "Sabotaggio: cosa togli alla Competizione?", _bersagli_sabotaggio(s))
		"recupero_nome":
			Motore.guadagna(s, 0, 1, "Recuperare")
			for i in 4:
				if s.offerte[i] != "" and Dati.carte[s.offerte[i]].iniziale:
					me.mano.append(s.offerte[i]); s.offerte[i] = ""

## Decisioni generiche del solitario (chiamate da Motore._scelta_fatta).
static func scelta(s: Dictionary, a: Dictionary, o: Dictionary) -> void:
	var k := comp(s)
	match String(a.scopo):
		"perdita":
			if o.get("perdi", false): Motore.guadagna(s, 0, -2, "Perdita")
			else:
				s.giocatori[0].prog.erase(o.id); s.prog_disp.append(o.id)
				Motore.diario(s, "Rimetti sulla plancia la carta %s." % Dati.progresso[o.id].nome, 0)
		"togli_comp":
			if o.has("contratto"):
				s.comp_contr.erase(int(o.contratto)); s.giocatori[k].team_ris += 1
				Motore.diario(s, "Togli il team della Competizione dal contratto %d." % (int(o.contratto) + 1), 0)
			elif o.has("team"):
				Motore.diario(s, "Togli il team della Competizione da %s." % Dati.sito(s.era, s.team[int(o.team)].sito).nome, 0)
				togli_team(s, int(o.team))
		"sposta_obbligo":
			Motore._muovi(s, int(o.team), o.sito, true)
			Motore.diario(s, "Sabotaggio: il tuo team torna su %s." % Dati.sito(s.era, o.sito).nome, 0)
		"scarto":
			var me: Dictionary = s.giocatori[0]
			if o.carta in me.mano:
				me.mano.erase(o.carta); s.scarti.append(o.carta)

## Una carta da scartare (Rubare giocato dalla Competizione).
static func chiedi_scarto(s: Dictionary) -> void:
	var me: Dictionary = s.giocatori[0]
	var opz: Array = []
	for id in me.mano:
		opz.append({"testo": "Scarta %s" % Dati.testo_carta(id), "ia": -IA.valore_carta(s, 0, id), "carta": id})
	Motore.chiedi(s, 0, "scarto", "Rubare: scarta metà della mano, una carta alla volta", opz)

# ------------------------------------------------------------------ fine del turno, dell'era e della partita
static func turno_fine(s: Dictionary, g: int) -> void:
	var k := comp(s)
	if int(s.fatti_era) >= 6 or s.comp_otto:
		if int(s.fatti_era) >= 6: Motore.diario(s, "Sei contratti completati: l'era finisce.")
		s.coda.push_front({"op": "era_fine"}); return
	if s.solo_ultimo and g == 0 and not s.t.get("extra", false):
		s.coda.push_front({"op": "era_fine"}); return
	var vuoto: bool = s.mazzo.is_empty() or s.comp_mazzo.is_empty()
	if vuoto and not s.solo_ultimo:
		s.solo_ultimo = true
		Motore.diario(s, "Un mazzo è finito: fai l'ultimo turno dell'era.")
		s.turno = 0
		s.coda.push_front({"op": "turno_inizio"}); return
	if s.solo_ultimo:
		s.turno = 0
		s.coda.push_front({"op": "turno_inizio"}); return
	if g == 0:
		if s.t.get("extra", false):
			Motore.diario(s, "Fai un altro turno.", 0)
		else:
			s.turno = k
	else:
		if s.t.get("comp_extra", false):
			Motore.diario(s, "La Competizione fa un altro turno.", k)
		elif int(s.comp_tre) > 1:
			s.comp_tre -= 1
		else:
			s.comp_tre = 1
			s.turno = 0
	s.coda.push_front({"op": "turno_inizio"})

## Produzione bonus della Competizione alla fine delle prime due ere.
static func bonus_fine_era(s: Dictionary) -> void:
	var k := comp(s)
	var best := 0
	for sid in s.siti:
		for i in s.siti[sid].t.size():
			var t: int = int(s.siti[sid].t[i])
			if t < 0 or s.siti[sid].sf[i]: continue
			var tipi: Array = []
			for b in s.siti[sid].b[i]:
				if int(b.g) == k: tipi.append(b.tipo)
			if not tipi.is_empty(): best = maxi(best, Motore._valore_prod(s, Dati.tessere[t], tipi, s.era))
	if best > 0: Motore.guadagna(s, k, best, "Produzione bonus della Competizione")

static func esito(s: Dictionary) -> String:
	var d: int = int(s.giocatori[0].profitto) - int(s.giocatori[comp(s)].profitto)
	if d >= 11: return "Vinci dominando lo spazio esplorato."
	if d >= 1: return "Vinci di misura in un mercato affollato."
	if d == 0: return "Parità: il mercato è diviso in parti uguali."
	if d >= -10: return "Sei un buon imprenditore, ma secondo alla Competizione."
	return "Perdi male: la Competizione si prende la tua quota di mercato."
