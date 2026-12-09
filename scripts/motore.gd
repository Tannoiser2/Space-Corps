class_name Motore
extends RefCounted
## Regole di Space Corps. Lo stato della partita e' un dizionario salvabile in JSON.
## `avanza` porta avanti il gioco fino alla prossima decisione (stato.attesa),
## `mosse` elenca le scelte lecite e `applica` ne esegue una.

const TIPI_VALORE := ["ricerca", "movimento", "esplorazione", "costruzione", "produzione", "genetica", "rivelazione"]
const NOMINABILI := ["ricerca", "movimento", "esplorazione", "costruzione", "produzione", "genetica", "rivelazione", "progresso", "speciale", "colonizza"]

# ------------------------------------------------------------------ utilita'
static func _rnd(s: Dictionary) -> int:
	s.seme = (int(s.seme) * 1103515245 + 12345) % 2147483648
	return int(s.seme) / 65536

static func _mescola(s: Dictionary, a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := _rnd(s) % (i + 1)
		var t = a[i]; a[i] = a[j]; a[j] = t

## Dopo la lettura da JSON i numeri sono decimali: li riporta a interi.
static func normalizza(v: Variant) -> Variant:
	if v is float:
		return int(v) if v == floorf(v) else v
	if v is Array:
		for i in v.size():
			v[i] = normalizza(v[i])
	elif v is Dictionary:
		for k in v.keys():
			v[k] = normalizza(v[k])
	return v

static func diario(s: Dictionary, testo: String, g: int = -1) -> void:
	s.diario.append({"g": g, "t": testo, "n": s.turni})
	if s.diario.size() > 400:
		s.diario.pop_front()

static func nome(s: Dictionary, g: int) -> String:
	return s.giocatori[g].nome

static func guadagna(s: Dictionary, g: int, n: int, motivo: String = "") -> void:
	if n == 0:
		return
	var p: Dictionary = s.giocatori[g]
	p.profitto = maxi(0, p.profitto + n)
	if motivo != "":
		diario(s, "%s %s %dŦ (%s)" % [p.nome, "ottiene" if n > 0 else "perde", absi(n), motivo], g)
	s.eventi.append({"e": "profitto", "g": g, "n": n})

static func leader(s: Dictionary) -> int:
	var best := -1; var chi := -1; var pari := false
	for i in s.giocatori.size():
		var v: int = s.giocatori[i].profitto
		if v > best:
			best = v; chi = i; pari = false
		elif v == best:
			pari = true
	return -1 if pari else chi

static func ha_prog(s: Dictionary, g: int, chiave: String) -> bool:
	for id in s.giocatori[g].prog:
		if Dati.progresso[id].chiave == chiave:
			return true
	return false

static func conta_prog(s: Dictionary, g: int, tipo: String) -> int:
	var n := 0
	for id in s.giocatori[g].prog:
		if tipo == "" or Dati.progresso[id].tipo == tipo:
			n += 1
	return n

# ------------------------------------------------------------------ Ventures: regole speciali dei quartier generali
## chiave -> [numero dell'HQ, prima era in cui vale (0 = tutte le ere)]
const V_REGOLE := {
	"no_altri": [1, 0], "no_ricompense": [1, 0], "no_vantaggi": [1, 0], "avanguardia": [1, 0], "slancio1": [1, 2], "slancio2": [1, 3], "fede": [1, 3],
	"proconcorrenza": [2, 2], "medicina": [2, 3],
	"trasporto_ogni": [3, 0], "decollo": [3, 0], "lancia": [3, 2], "scudi_soc": [3, 2], "salta": [3, 3],
	"prefab": [4, 0], "riconversione": [4, 2], "bonus_ric": [4, 3],
	"no_tempo_costr": [5, 0], "rampe": [5, 0], "rover": [5, 0], "compenso": [5, 2], "grandtour": [5, 2], "reclute": [5, 3], "antitrust": [5, 3],
	"infra3_adatt": [6, 0], "editing": [6, 0], "ricombinazione": [6, 0], "adatt_rapido": [6, 2], "epigenetica": [6, 3], "mercato_gen": [6, 3], "non_umani": [6, 3],
	"eta_oro": [7, 0], "complesso": [7, 0], "dissertazioni": [7, 2], "ricerca_mil": [7, 2], "sovvenzioni": [7, 3], "no_cp_costr": [7, 3], "troppo_furbi": [7, 3],
	"isolati": [8, 0], "corsa": [8, 0], "razzia": [8, 2], "furtiva": [8, 3],
	"infra_offerte": [9, 0], "capi": [9, 2], "impassibili": [9, 2], "col_pot": [9, 3], "tangenti": [9, 3],
	"speculazione": [10, 0], "fallita": [10, 0], "spec_prog": [10, 2], "materie": [10, 2], "spec_col": [10, 3],
	"sic_marinai": [11, 0], "protezione": [11, 0], "rastrellamento": [11, 2], "ricadute": [11, 2], "segreti": [11, 3], "proiezione": [11, 3],
	"penale": [12, 0], "sintesi": [12, 2], "puri": [12, 2], "intoccabili": [12, 3], "eden": [12, 3],
	"migrare": [13, 0], "stabilirsi": [13, 0], "riciclato": [13, 2], "popolare": [13, 2], "esaurire": [13, 2], "zavorrati": [13, 3], "terra": [13, 3],
	"grav_mov": [14, 0], "surf": [14, 0], "onde": [14, 2], "mega": [14, 3], "zone": [14, 3],
}

## Vale per il giocatore g la regola speciale k del suo HQ, nell'era in corso?
static func vr(s: Dictionary, g: int, k: String) -> bool:
	if g < 0 or not s.get("ventures", false): return false
	var r: Array = V_REGOLE[k]
	return int(s.giocatori[g].hq) == int(r[0]) and int(s.era) >= int(r[1])

static func hq_dati(s: Dictionary, g: int) -> Dictionary:
	var h: int = int(s.giocatori[g].hq)
	return Dati.hq[h] if h > 0 else {}

static func ha_cubo(s: Dictionary, g: int, quale: String) -> bool:
	var d := hq_dati(s, g)
	if d.is_empty(): return true
	return bool(d.get("genetica" if quale == "gen" else "rivelazione", true))

## Il giocatore g puo' usare Infra e basi del giocatore k?
static func puo_usare(s: Dictionary, g: int, k: int, azione: String = "") -> bool:
	if k == g or k < 0: return true
	if k == Solo.comp(s): return false
	if not s.get("ventures", false): return true
	if vr(s, g, "no_altri") or vr(s, g, "isolati") or vr(s, k, "isolati"): return false
	if azione == "movimento" and vr(s, g, "grav_mov"): return false
	if vr(s, g, "medicina") and leader(s) == g: return false
	if int(s.t.get("solo_propri", -1)) == g: return false
	if vr(s, g, "epigenetica") and conta_prog(s, k, "adattamento") < 1: return false
	if vr(s, g, "intoccabili") and conta_prog(s, k, "adattamento") > 1: return false
	return true

## Mette in coda una decisione generica: ogni opzione ha testo, ia (stima per l'IA) e i propri dati.
static func chiedi(s: Dictionary, g: int, scopo: String, titolo: String, opzioni: Array, in_fondo := false) -> void:
	if opzioni.is_empty(): return
	var op := {"op": "scelta", "g": g, "scopo": scopo, "titolo": titolo, "opzioni": opzioni}
	if in_fondo: s.coda.append(op)
	else: s.coda.push_front(op)

# ------------------------------------------------------------------ nuova partita
static func nuova(opz: Dictionary) -> Dictionary:
	Dati.carica()
	var s := {
		"versione": 1, "seme": int(opz.get("seme", randi() % 2000000000) ) + 1, "era": 1,
		"era_finale": int(opz.get("era_finale", 3)), "ventures": bool(opz.get("ventures", false)),
		"giocatori": [], "mazzo": [], "scarti": [], "offerte": ["", "", "", ""], "tempo_fuori": [],
		"siti": {}, "team": [], "pile": {}, "contr": [0, 0, 0, 0, 0, 0, 0, 0], "ottavo": [null, null, null],
		"turno": 0, "turni": 0, "coda": [], "attesa": null, "finita": false, "vincitori": [],
		"innescata": false, "ultimi": null, "mazzo_vuoto": false, "prog_disp": [], "col_disp": [],
		"colonie": {}, "oltre_disp": [], "orione": 0, "blocchi": [], "diario": [], "eventi": [],
		"t": {}, "punteggi": [], "spec": [], "dichiarato": false,
	}
	var n: int = opz.giocatori.size()
	for i in n:
		var o: Dictionary = opz.giocatori[i]
		var basi := {}
		for b in Dati.BASI:
			basi[b] = Dati.BASI_NUM[b]
		s.giocatori.append({"nome": o.get("nome", "Giocatore %d" % (i + 1)), "ia": bool(o.get("ia", false)), "livello": int(o.get("livello", 2)),
			"hq": int(o.get("hq", 0)), "colore": int(o.get("colore", i)), "profitto": 0, "mano": [],
			"infra": {"1": "", "2": "", "3": ""}, "team_ris": 4, "basi": basi, "gen": 0, "riv": 0, "prog": [],
			"oltre": [], "eredita": null, "passato": false, "adatt_marinai": false, "alt": -1, "alt_avv": -1, "primo": 0})
		if s.ventures and int(o.get("hq", 0)) > 0:
			var d: Dictionary = Dati.hq[int(o.hq)]
			var inf := {}
			for k in range(1, int(d.caselle) + 1): inf[str(k)] = ""
			s.giocatori[i].infra = inf
	if s.ventures:
		for p in s.giocatori:
			if int(p.hq) <= 0: s.ventures = false
	if bool(opz.get("solo", false)) and n == 1:
		s.ventures = false
		Solo.prepara_partita(s, int(s.giocatori[0].colore))
		s["solo_v"] = bool(opz.get("solo_v", false))
	_prepara_era(s)
	avanza(s)
	return s

static func _team_iniziali(s: Dictionary, g: int = -1) -> int:
	if g >= 0 and s.ventures:
		return int(hq_dati(s, g).team[int(s.era) - 1])
	return 3 if s.era == 3 else 2

static func _prepara_era(s: Dictionary) -> void:
	var era: int = s.era
	var n: int = s.giocatori.size()
	var tb: Dictionary = Dati.tab(era)
	s.siti = {}
	for st in tb.siti:
		var nb: int = maxi(1, st.caselle.size())
		var t: Array = []; var b: Array = []; var sf: Array = []
		for i in nb:
			t.append(-1); b.append([]); sf.append(false)
		s.siti[st.id] = {"t": t, "b": b, "sf": sf, "rec": -1}
	s.pile = {}
	for k in Dati.pile:
		if k.begins_with("%d:" % era):
			var l: Array = Dati.pile[k].duplicate()
			_mescola(s, l)
			s.pile[k.substr(2)] = l
	s.colonie = {}
	s.team = []
	s.innescata = false; s.ultimi = null; s.mazzo_vuoto = false; s.blocchi = []
	s.fatti_era = 0
	s.oltre_presi = 0
	# mazzo
	var lettera: String = ["", "M", "P", "S"][era]
	var iniziali: Array = []; var altre: Array = []
	for id in Dati.carte:
		var c: Dictionary = Dati.carte[id]
		if c.era != era:
			continue
		if c.iniziale: iniziali.append(id)
		else: altre.append(id)
	iniziali.sort(); altre.sort()
	if s.get("solo", false):
		Solo.mani(s, iniziali, altre)
	elif s.ventures:
		_mani_ventures(s, iniziali, altre)
	else:
		var tempo: Array = []
		if era == 1:
			for i in range(1, 9): tempo.append("T%d" % i)
			s["tempo_uso"] = tempo.slice(0, n + [0, 0, 0, 2, 4][n])
			tempo = s.tempo_uso.duplicate()
			tempo.reverse()
		else:
			tempo = s.tempo_uso.duplicate()
			_mescola(s, tempo)
		for p in s.giocatori:
			p.mano = []
			p.passato = false
			p.team_ris = 4 if era == 1 else p.team_ris
		var mazzo: Array = altre
		if era == 1:
			var n_tempo: int = [0, 0, 0, 2, 4][n]
			for i in n:
				s.giocatori[i].mano.append(iniziali[i])       # Motore chimico (M01-M04)
				s.giocatori[i].mano.append(tempo.pop_back())
			for i in n:
				iniziali.erase(s.giocatori[i].mano[0])
			for i in n_tempo:
				mazzo.append(tempo.pop_back())
			_mescola(s, mazzo); _mescola(s, iniziali)
			mazzo.append_array(iniziali)
			s.mazzo = mazzo
			var pescano: Array = [[], [], [1], [1, 2], [2, 3]][n]
			for i in pescano:
				s.giocatori[i].mano.append(s.mazzo.pop_back())
			if n == 3: s.giocatori[2].profitto = 1
			if n == 4: s.giocatori[3].profitto = 1
			s.turno = 0
			s.oltre_disp = [1, 2]
		else:
			_mescola(s, iniziali)
			for i in n:
				if not tempo.is_empty():
					s.giocatori[i].mano.append(tempo.pop_back())
				s.giocatori[i].mano.append(iniziali.pop_back())
				s.giocatori[i].mano.append(iniziali.pop_back())
			mazzo.append_array(tempo)
			_mescola(s, mazzo)
			mazzo.append_array(iniziali)
			s.mazzo = mazzo
	s.scarti = []
	for i in 4:
		s.offerte[i] = s.mazzo.pop_back() if not s.mazzo.is_empty() else ""
	# team
	var casa := Dati.casa(era)
	for g in n:
		if g == Solo.comp(s): continue
		var p: Dictionary = s.giocatori[g]
		var quanti: int = _team_iniziali(s, g)
		if era == 1 or s.ventures: p.team_ris = maxi(4, quanti)
		for k in quanti:
			var dove := casa; var pista := 0
			if era == 2 and k == 0 and 1 in p.oltre: dove = "ceres"
			elif era == 2 and k == 0 and 2 in p.oltre: dove = "vesta"
			elif era == 2 and k == 1 and 1 in p.oltre and 2 in p.oltre: dove = "vesta"
			elif era == 3 and k == 0 and 1 in p.oltre: dove = "centauri"
			elif era == 3 and k == 0 and 2 in p.oltre: dove = "luhman"; pista = 3
			elif era == 3 and k == 1 and 1 in p.oltre and 2 in p.oltre: dove = "luhman"; pista = 3
			s.team.append({"g": g, "sito": dove, "pista": pista, "fermo": false})
			p.team_ris -= 1
	if era == 2:
		for ti in s.team.size():
			if s.team[ti].sito == "ceres":
				_scopri(s, s.team[ti].g, "ceres", 0, "e1", ti)
	# carte progresso e colonie
	if era >= 2:
		for id in Dati.progresso:
			if Dati.progresso[id].era == era:
				s.prog_disp.append(id)
		s.prog_disp.sort()
	if era == 3:
		s.col_disp = []
		for nome_c in Dati.colonie:
			if n in Dati.colonie[nome_c].giocatori:
				s.col_disp.append(nome_c)
		s.col_disp.sort()
	# primo giocatore
	if era >= 2:
		var primo := -1
		var avanti: String = "ceres" if era == 2 else "centauri"
		for t in s.team:
			if t.sito == avanti:
				primo = t.g
		if primo < 0:
			var minimo := 999999; var pari: Array = []
			for g in n:
				var v: int = s.giocatori[g].profitto
				if v < minimo: minimo = v; pari = [g]
				elif v == minimo: pari.append(g)
			if s.ventures:
				pari.sort_custom(func(x, y): return int(s.giocatori[x].hq) > int(s.giocatori[y].hq))
				primo = pari[0]
			else:
				primo = pari[_rnd(s) % pari.size()]
		s.turno = primo
		s.oltre_disp = [1, 2] if era == 2 else []
		for p in s.giocatori:
			p.oltre = []
	diario(s, "Comincia l'era %s." % Dati.ERE_NOME[era])
	s.eventi.append({"e": "era", "era": era})
	s.coda = []
	if era == 2:
		for g in n:
			if s.giocatori[g].adatt_marinai:
				s.giocatori[g].adatt_marinai = false
				s.coda.append({"op": "progresso", "g": g, "tipo": "adattamento"})
	if s.ventures: _inizio_era_ventures(s)
	s.coda.append({"op": "turno_inizio"})
	if s.get("solo", false): Solo.dopo_prepara(s)

# ------------------------------------------------------------------ tabellone
static func basi_sito(s: Dictionary, sid: String) -> Array:
	var out: Array = []
	for lista in s.siti[sid].b:
		out.append_array(lista)
	return out

static func ha_base(s: Dictionary, sid: String, g: int = -1) -> bool:
	if sid == Dati.casa(s.era):
		return true
	for b in basi_sito(s, sid):
		if g < 0 or b.g == g:
			return true
	return false

static func basi_regione(s: Dictionary, reg: String) -> Array:
	var out: Array = []
	for sid in Dati.tab(s.era).regioni[reg].siti:
		for b in basi_sito(s, sid):
			var c: Dictionary = b.duplicate(); c["sito"] = sid
			out.append(c)
	return out

static func e_tipo(s: Dictionary, base: Dictionary, tipo: String) -> bool:
	if base.tipo == tipo:
		return true
	if tipo == "ricerca" and base.tipo == "sicurezza" and vr(s, int(base.g), "ricerca_mil"): return true
	return tipo == "sicurezza" and ha_prog(s, base.g, "campi")

static func team_attivi(s: Dictionary, g: int) -> Array:
	var out: Array = []
	for i in s.team.size():
		var t: Dictionary = s.team[i]
		if t.g == g and not t.fermo and t.pista == 0:
			out.append(i)
	return out

static func team_in(s: Dictionary, sid: String) -> Array:
	var out: Array = []
	for i in s.team.size():
		if s.team[i].sito == sid:
			out.append(i)
	return out

static func radiazioni(s: Dictionary, reg: String) -> bool:
	if s.era == 3:
		return true
	return s.era == 2 and Dati.tab(2).regioni[reg].get("radiazioni", false)

static func vicine(s: Dictionary, a: String, b: String) -> bool:
	if a == b:
		return true
	var d := _cammino(s, a, b)
	return d.costo >= 0 and d.costo <= 20

## Cammino minimo fra due regioni: {costo, regioni attraversate}.
static func _cammino(s: Dictionary, da: String, a: String) -> Dictionary:
	var tb: Dictionary = Dati.tab(s.era)
	var dist := {da: 0}; var prec := {}; var aperti: Array = [da]; var chiusi := {}
	while not aperti.is_empty():
		var u: String = aperti[0]
		for x in aperti:
			if dist[x] < dist[u]: u = x
		aperti.erase(u); chiusi[u] = true
		if u == a:
			break
		if u != da and tb.regioni[u].get("orione", false):
			continue
		for v in tb.vicini[u]:
			var r: String = v[0]
			if chiusi.has(r): continue
			if r != a and tb.regioni[r].get("orione", false): continue
			var nd: int = dist[u] + int(v[1])
			if not dist.has(r) or nd < dist[r]:
				dist[r] = nd; prec[r] = u
				if not r in aperti: aperti.append(r)
	if not dist.has(a):
		return {"costo": -1, "via": []}
	var via: Array = [a]; var x: String = a
	while prec.has(x):
		x = prec[x]; via.push_front(x)
	return {"costo": dist[a], "via": via}

## Distanza di un Movimento fra due siti: {d, radiazioni}. d < 0 se impossibile.
static func distanza(s: Dictionary, da: String, a: String, g: int = -1) -> Dictionary:
	var era: int = s.era
	var tb: Dictionary = Dati.tab(era)
	var r1: String = tb.regione_di[da]; var r2: String = tb.regione_di[a]
	if da == a:
		return {"d": -1, "rad": false}
	var cam := _cammino(s, r1, r2)
	if cam.costo < 0:
		return {"d": -1, "rad": false}
	var rad := false
	for r in cam.via:
		if radiazioni(s, r): rad = true
	if era == 3:
		return {"d": cam.costo, "rad": true}
	var s1: Dictionary = tb.sito[da]; var s2: Dictionary = tb.sito[a]
	if s1.tipo == "marte" and s2.tipo == "marte":
		return {"d": 3, "rad": false}
	var d: int = 1 + s1.gravita + cam.costo + 1 + s2.gravita
	if vr(s, g, "surf"): d = maxi(1, 1 - int(s1.gravita) + cam.costo + 1 - int(s2.gravita))
	if r1 != r2 and tb.regioni[r1].has("transito"):
		d += int(tb.regioni[r1].transito.get(r2, 0))
	return {"d": d, "rad": rad}

# ------------------------------------------------------------------ tessere Scoperta
static func tessera(s: Dictionary, sid: String, i: int) -> Dictionary:
	var k: int = s.siti[sid].t[i]
	return Dati.tessere[k] if k >= 0 else {}

static func _pila_di(s: Dictionary, sid: String, i: int) -> String:
	var st: Dictionary = Dati.sito(s.era, sid)
	if s.era == 3:
		return "primaria" if i < int(st.primarie) else "secondaria"
	return "e%d" % st.e

## Regione bloccata dai Fobi: nessun beneficio finche' non c'e' una base Sicurezza sulla tessera Fobi.
static func fobi_attivi(s: Dictionary, sid: String) -> bool:
	if s.era != 3:
		return false
	var st: Dictionary = s.siti[sid]
	for i in st.t.size():
		if st.t[i] >= 0 and Dati.tessere[st.t[i]].speciale == "fobi":
			for b in st.b[i]:
				if e_tipo(s, b, "sicurezza"):
					return false
			return true
	return false

## Pesca e piazza una tessera nella casella i del sito. Restituisce false se la pila e' vuota.
static func _scopri(s: Dictionary, g: int, sid: String, i: int, pila: String, team_i: int = -1) -> bool:
	var guardia := 0
	while guardia < 12:
		guardia += 1
		if not s.pile.has(pila) or s.pile[pila].is_empty():
			return false
		var k: int = s.pile[pila].pop_back()
		var t: Dictionary = Dati.tessere[k]
		if t.speciale.begins_with("pesca:"):
			diario(s, "%s: %s, si pesca un'altra tessera." % [nome(s, g), t.nome], g)
			var nuova_pila: String = t.speciale.substr(6)
			if s.pile.has(nuova_pila) and not s.pile[nuova_pila].is_empty():
				pila = nuova_pila
			continue
		if t.speciale == "ritardo":
			guadagna(s, g, -2, "Ritardo critico della missione")
			continue
		if g == Solo.comp(s) and t.speciale in ["fobi", "introversi"]:
			continue
		s.siti[sid].t[i] = k
		s.eventi.append({"e": "tessera", "sito": sid, "i": i, "k": k, "g": g})
		diario(s, "%s scopre %s su %s." % [nome(s, g), t.nome, Dati.sito(s.era, sid).nome], g)
		if t.speciale == "pirati":
			var reg := Dati.regione_di(s.era, sid)
			var colpiti := {}
			for tm in s.team:
				if tm.sito != "" and Dati.regione_di(s.era, tm.sito) == reg: colpiti[tm.g] = true
			for c in colpiti:
				guadagna(s, c, -1, "Pirati!")
		if t.speciale == "fobi" and not ha_prog(s, g, "campi") and team_i >= 0:
			s.team[team_i].sito = "sol"; s.team[team_i].pista = 0
			diario(s, "I Fobi sono ostili: il team di %s torna a Sol." % nome(s, g), g)
		if not fobi_attivi(s, sid):
			_premi_tessera(s, g, t)
		_dopo_scoperta(s, g, t)
		return true
	return false

static func _premi_tessera(s: Dictionary, g: int, t: Dictionary) -> void:
	if t.premio > 0: guadagna(s, g, t.premio, t.nome)
	if t.gen > 0: avanza_cubo(s, g, "gen", t.gen)
	if t.riv > 0: avanza_cubo(s, g, "riv", t.riv)

## Avanza il cubo Genetica o Rivelazione; a ogni giro completo assegna una carta Progresso.
static func avanza_cubo(s: Dictionary, g: int, quale: String, n: int) -> void:
	var p: Dictionary = s.giocatori[g]
	if not ha_cubo(s, g, quale) or g == Solo.comp(s): return
	var prima: int = p[quale]
	p[quale] = prima + n
	s.eventi.append({"e": "cubo", "g": g, "quale": quale, "v": p[quale]})
	var giri: int = (prima + n) / 3 - prima / 3
	if quale == "gen":
		s.t["gen_avanzata"] = int(s.t.get("gen_avanzata", 0)) + n
	for i in giri:
		if s.era == 1:
			if quale == "gen": p.adatt_marinai = true
		else:
			s.coda.push_front({"op": "progresso", "g": g, "tipo": "adattamento" if quale == "gen" else "avanzamento"})

static func pesca(s: Dictionary, g: int) -> String:
	if s.mazzo.is_empty():
		return ""
	var c: String = s.mazzo.pop_back()
	s.giocatori[g].mano.append(c)
	s.eventi.append({"e": "pesca", "g": g})
	_penale_genetica(s, g, c)
	if s.mazzo.is_empty() and not s.mazzo_vuoto:
		s.mazzo_vuoto = true; s.innescata = true; s["vuoto_da"] = s.turni
		diario(s, "Il mazzo è finito: da ora si può passare.")
	return c

static func _prendi_offerta(s: Dictionary, g: int, i: int) -> String:
	var c: String = s.offerte[i]
	if c == "":
		return ""
	s.offerte[i] = ""
	s.giocatori[g].mano.append(c)
	s.eventi.append({"e": "offerta", "g": g, "i": i, "c": c})
	_penale_genetica(s, g, c)
	return c

# ------------------------------------------------------------------ valori delle azioni
static func _elemento_carta(id: String, tipo: String) -> Variant:
	var c: Dictionary = Dati.carte[id]
	var v := -1; var vs := -1; var mul := false
	for o in c.opzioni:
		if o.tipo != tipo: continue
		mul = o.moltiplica
		if o.schermato: vs = o.valore
		else: v = o.valore
	if v < 0 and vs < 0:
		return null
	return {"mul": mul, "v": v, "vs": vs, "carta": true, "id": id}

static func _elementi_testo(txt: String, tipo: String) -> Array:
	# "M1", "sM0 sB0": Infra intrinseche della plancia
	var out: Array = []
	var sigla: String = {"movimento": "M", "esplorazione": "E", "costruzione": "B", "ricerca": "R"}.get(tipo, "?")
	var v := -1; var vs := -1
	for tok in txt.split(" ", false):
		var sch: bool = tok.begins_with("s")
		var t2: String = tok.substr(1) if sch else tok
		if t2.substr(0, 1) != sigla: continue
		if sch: vs = int(t2.substr(1))
		else: v = int(t2.substr(1))
	if v >= 0 or vs >= 0:
		out.append({"mul": false, "v": v, "vs": vs, "carta": false, "id": ""})
	return out

static func infra_intrinseca(s: Dictionary, k: int) -> Dictionary:
	var p: Dictionary = s.giocatori[k]
	if p.hq > 0:
		return Dati.hq[p.hq].infra
	return {"1": "M1"}

static func ricerca_base(s: Dictionary, k: int) -> int:
	var p: Dictionary = s.giocatori[k]
	return int(Dati.hq[p.hq].ricerca) if p.hq > 0 else 2

static func infra_elementi(s: Dictionary, k: int, tipo: String) -> Array:
	var out: Array = []
	var p: Dictionary = s.giocatori[k]
	if tipo == "ricerca":
		out.append({"mul": false, "v": ricerca_base(s, k), "vs": -1, "carta": false, "id": ""})
	var intr := infra_intrinseca(s, k)
	for slot in p.infra:
		var id: String = p.infra[slot]
		if id != "":
			var e = _elemento_carta(id, tipo)
			if e != null: out.append(e)
		elif intr.has(slot):
			out.append_array(_elementi_testo(intr[slot], tipo))
	return out

static func _totale(els: Array, usa_s: int, doppio: int, add: int, mul: int, anymul: bool) -> int:
	var a := add; var m := mul; var any := anymul
	for i in els.size():
		var e: Dictionary = els[i]
		var val: int
		if i == usa_s: val = e.vs
		else: val = maxi(e.v, e.vs)
		if i == doppio: val *= 2
		if e.mul:
			m *= val; any = true
		else:
			a += val
	var base: int = a if a > 0 else (1 if any else 0)
	return base * m

## Valore di un insieme di elementi: {v: valore migliore, vs: valore con azione schermata (-1 se impossibile)}.
static func _valuta(els: Array, ctx: Dictionary) -> Dictionary:
	var add: int = ctx.get("add", 0); var mul: int = ctx.get("mul", 1); var anymul: bool = ctx.get("anymul", false)
	var fin: int = ctx.get("finale", 1)
	var doppi: Array = [-1]
	if ctx.get("raddoppia_una", false):
		for i in els.size():
			if els[i].carta: doppi.append(i)
	var v := 0; var gia_s := false
	for i in els.size():
		if els[i].vs >= 0 and els[i].vs >= els[i].v: gia_s = true
	for d in doppi:
		v = maxi(v, _totale(els, -1, d, add, mul, anymul))
	var vs := -1
	if gia_s or ctx.get("scudo", false):
		vs = v
	else:
		for i in els.size():
			if els[i].vs < 0: continue
			for d in doppi:
				vs = maxi(vs, _totale(els, i, d, add, mul, anymul))
	return {"v": v * fin, "vs": vs * fin if vs >= 0 else -1}

static func _costo_carta(id: String) -> float:
	var c: Dictionary = Dati.carte[id]
	if c.get("tempo", false):
		return 3.0
	var k := 1.0
	for o in c.opzioni:
		k += 0.12 * mini(o.valore, 6)
	if c.vantaggio != "": k += 1.2
	if c.speciale != "": k += 0.6
	if c.infra: k += 0.5
	return k

static func _puo_usare_altri(s: Dictionary, g: int) -> bool:
	return not s.innescata

static func ha_tempo(s: Dictionary, g: int) -> String:
	for id in s.giocatori[g].mano:
		if Dati.carte[id].get("tempo", false):
			return id
	return ""

## Elenca i modi di pagare un'azione di un certo tipo, dal meno costoso.
## ctx: add/mul/scudo/raddoppia_una/finale del contesto, senza_altri, fisso {carte, hq, tempo}.
static func pagamenti(s: Dictionary, g: int, tipo: String, ctx: Dictionary = {}) -> Array:
	var p: Dictionary = s.giocatori[g]
	var base := ctx.duplicate()
	base["add"] = int(ctx.get("add", 0)); base["mul"] = int(ctx.get("mul", 1)); base["anymul"] = false
	match tipo:
		"movimento":
			if ha_prog(s, g, "massa"): base.add += 5
			if ha_prog(s, g, "salto"): base.mul *= 4; base.anymul = true
			if ha_prog(s, g, "radiazioni"): base["scudo"] = true
		"costruzione":
			if ha_prog(s, g, "efficienza") and not ctx.get("colonia", false): base.add += 3
			if ha_prog(s, g, "radiazioni"): base["scudo"] = true
		"ricerca":
			if ha_prog(s, g, "quantistica"): base.add += 1
		"esplorazione":
			if ha_prog(s, g, "rete"): base.mul *= 2; base.anymul = true
	var rilevanti: Array = []
	for id in p.mano:
		var e = _elemento_carta(id, tipo)
		if e != null: rilevanti.append(e)
	rilevanti.sort_custom(func(a, b): return maxi(a.v, a.vs) * (3 if a.mul else 1) > maxi(b.v, b.vs) * (3 if b.mul else 1))
	var fisso = ctx.get("fisso", null)
	var hq_opz: Array = [g]
	var tempo_id := ha_tempo(s, g) if tipo in ["movimento", "esplorazione", "costruzione"] and not ctx.get("colonia", false) else ""
	if tipo == "costruzione" and vr(s, g, "no_tempo_costr"): tempo_id = ""
	var tempo_opz: Array = [""]
	if tempo_id != "": tempo_opz.append("x2")
	var competitori: bool = s.t.get("competitori", false)
	if _puo_usare_altri(s, g) or competitori:
		for k in s.giocatori.size():
			if k != g and not ctx.get("senza_altri", false) and puo_usare(s, g, k, tipo): hq_opz.append(k)
	var maschere: Array = []
	if fisso != null:
		var scelte: Array = []
		for e in rilevanti:
			if e.id in fisso.carte: scelte.append(e)
		rilevanti = scelte
		maschere = [(1 << rilevanti.size()) - 1]
		if fisso.has("hq"): hq_opz = [int(fisso.hq)]
		tempo_opz = [fisso.get("tempo", "")]
		if tempo_opz[0] != "" and tempo_id == "": return []
	else:
		if rilevanti.size() > 8: rilevanti = rilevanti.slice(0, 8)
		for m in (1 << rilevanti.size()): maschere.append(m)
	var migliori := {}
	for hq in hq_opz:
		var infra: Array = infra_elementi(s, g, tipo) if (hq == g or competitori) else []
		if hq != g: infra = infra + infra_elementi(s, hq, tipo)
		if hq != g and infra_elementi(s, hq, tipo).is_empty(): continue
		var costo_hq := 0.0 if (hq == g or competitori or ha_prog(s, g, "empatia")) else 1.3
		for m in maschere:
			var els: Array = infra.duplicate()
			var costo := costo_hq; var ids: Array = []
			for i in rilevanti.size():
				if m & (1 << i):
					els.append(rilevanti[i]); ids.append(rilevanti[i].id)
					costo += _costo_carta(rilevanti[i].id)
			for tm in tempo_opz:
				var c2 := base.duplicate()
				if tm == "x2": c2["finale"] = int(c2.get("finale", 1)) * 2
				var val := _valuta(els, c2)
				if tm == "x2" and val.v == 0: continue
				var ct := costo + (3.0 if tm != "" else 0.0)
				var chiave := "%d/%d" % [val.v, val.vs]
				if fisso != null: chiave += "/%d%s" % [hq, tm]
				if not migliori.has(chiave) or migliori[chiave].costo > ct:
					var carte_p: Array = ids.duplicate()
					if tm != "": carte_p.append(tempo_id)
					migliori[chiave] = {"carte": carte_p, "hq": hq, "tempo": tm, "v": val.v, "vs": val.vs, "costo": ct}
	var out: Array = migliori.values()
	out.sort_custom(func(a, b): return a.costo < b.costo)
	return out

## Sceglie il pagamento meno costoso che raggiunge il valore richiesto.
static func _scegli(s: Dictionary, g: int, tipo: String, pag: Array, serve: int, rad: bool) -> Variant:
	var profitto: int = s.giocatori[g].profitto
	var penale: int = 0
	if rad and tipo in ["movimento", "costruzione"]: penale = 2 if s.era == 2 else 3
	var puo_spendere: bool = s.era >= 2 and tipo in ["movimento", "costruzione", "esplorazione"]
	var meglio = null; var meglio_c := 1e9
	for p in pag:
		for sch in [false, true]:
			if sch and penale == 0: continue
			var val: int = p.vs if sch else p.v
			if val < 0: continue
			var manca: int = maxi(0, serve - val)
			if manca > 0 and (not puo_spendere or manca > 3 or manca >= val): continue
			var pen: int = 0 if (sch or penale == 0) else penale
			if profitto < manca + pen: continue
			var c: float = p.costo + 1.3 * (manca + pen)
			if c < meglio_c:
				meglio_c = c
				meglio = {"carte": p.carte, "hq": p.hq, "tempo": p.tempo, "spesa": manca, "penale": pen, "schermato": sch or penale == 0, "costo": c, "valore": val + manca}
	return meglio

# ------------------------------------------------------------------ basi
## Tipi di base costruibili dal giocatore sulla casella i del sito.
static func tipi_possibili(s: Dictionary, g: int, sid: String, i: int, esclusi: Array = []) -> Array:
	var era: int = s.era
	var st: Dictionary = Dati.sito(era, sid)
	var p: Dictionary = s.giocatori[g]
	var out: Array = []
	var ha_casella: bool = not st.caselle.is_empty()
	var t: Dictionary = tessera(s, sid, i) if ha_casella else {}
	var icone: String = t.get("icone", "")
	var haP: bool = not t.is_empty() and t.P >= 0
	for tipo in Dati.BASI:
		if p.basi[tipo] <= 0 or tipo in esclusi: continue
		if not t.is_empty() and t.speciale == "pirati" and tipo != "sicurezza": continue
		var ok := false
		match tipo:
			"attrazione":
				if era == 1: ok = "w" in icone
				elif era == 2: ok = "w" in icone or "r" in icone
				else: ok = "n" in icone or "r" in icone
			"biolab": ok = "v" in icone
			"sfruttamento": ok = era >= 2 and (haP or (era == 3 and t.get("col", 0) > 0))
			"industriale": ok = "a" in icone or haP
			"raffineria": ok = haP
			"ricerca": ok = true
			"sicurezza": ok = era >= 2 or vr(s, g, "sic_marinai")
			"scudi":
				ok = era >= 2 and "a" in icone
				if vr(s, g, "sintesi") and not t.is_empty() and (haP or int(t.base) < 0): ok = true
			"spazioporto":
				if era == 1: ok = st.tipo == "lagrange"
				elif era == 2: ok = st.gravita == 0
				else: ok = not ("n" in icone or "p" in icone)
				if vr(s, g, "decollo"): ok = true
		if ok: out.append(tipo)
	return out

static func _costo_base(s: Dictionary, sid: String) -> int:
	var st: Dictionary = Dati.sito(s.era, sid)
	var c: int = st.b
	for k in s.siti[sid].t:
		if k >= 0: c += Dati.tessere[k].base
	return maxi(0, c)

static func _introversi_blocca(s: Dictionary, g: int, sid: String) -> bool:
	for k in s.siti[sid].t:
		if k >= 0 and Dati.tessere[k].speciale == "introversi":
			return not (ha_prog(s, g, "empatia") or ha_prog(s, g, "focus"))
	return false

## Valore prodotto dalla casella i del sito per il giocatore (0 se non produce).
static func produzione_casella(s: Dictionary, g: int, sid: String, i: int) -> int:
	var st: Dictionary = s.siti[sid]
	if st.t[i] < 0 or st.sf[i] or fobi_attivi(s, sid): return 0
	var mie: Array = []
	for b in st.b[i]:
		if b.g == g: mie.append(b.tipo)
	if mie.is_empty(): return 0
	return _valore_prod(s, Dati.tessere[st.t[i]], mie, s.era)

static func _valore_prod(s: Dictionary, t: Dictionary, tipi: Array, era: int) -> int:
	var v: int = maxi(0, t.P)
	var produce: bool = t.P >= 0
	if "attrazione" in tipi:
		v += 2 if era == 3 else 1; produce = true
	if "raffineria" in tipi and t.P >= 0: v += 1
	return v if produce else 0

static func fonti_produzione(s: Dictionary, g: int) -> Array:
	var out: Array = []
	for sid in s.siti:
		for i in s.siti[sid].t.size():
			var v := produzione_casella(s, g, sid, i)
			if v > 0: out.append({"sito": sid, "i": i, "v": v})
	var er = s.giocatori[g].eredita
	if er != null and not er.get("sfr", false):
		var v2 := _valore_prod(s, Dati.tessere[int(er.t)], [er.tipo], int(er.era))
		if v2 > 0: out.append({"sito": "eredita", "i": 0, "v": v2})
	out.sort_custom(func(a, b): return a.v > b.v)
	return out

# ------------------------------------------------------------------ elenco delle mosse
static func bloccata(s: Dictionary, azione: String) -> bool:
	for b in s.blocchi:
		if b.azione == azione: return true
	return false

static func mosse(s: Dictionary, filtro: Dictionary = {}) -> Array:
	if s.attesa == null or s.finita:
		return []
	var a: Dictionary = s.attesa
	match a.tipo:
		"azione": return _mosse_azione(s, a.g, filtro)
		"vantaggio": return _mosse_vantaggio(s, a)
		"ricerca":
			var out: Array = []
			for i in 4:
				if s.offerte[i] != "": out.append({"t": "ricerca", "da": i, "testo": "Prendi %s" % Dati.testo_carta(s.offerte[i])})
			if not s.mazzo.is_empty(): out.append({"t": "ricerca", "da": -1, "testo": "Pesca dal mazzo"})
			out.append({"t": "ricerca", "da": -2, "testo": "Basta così"})
			return out
		"offerta":
			var out2: Array = []
			for i in 4:
				if s.offerte[i] != "": out2.append({"t": "offerta", "da": i, "testo": "Prendi %s" % Dati.testo_carta(s.offerte[i])})
			if a.get("riv", false): out2.append({"t": "offerta", "da": -3, "testo": "Avanza la Rivelazione di 1"})
			if out2.is_empty() or a.get("facoltativa", false): out2.append({"t": "offerta", "da": -2, "testo": "Niente"})
			return out2
		"tipo_base":
			var out3: Array = []
			for tipo in a.tipi:
				out3.append({"t": "tipo_base", "tipo": tipo, "testo": "Base %s" % Dati.BASI_NOME[tipo]})
			if a.get("facoltativa", false): out3.append({"t": "tipo_base", "tipo": "", "testo": "Nessuna seconda base"})
			return out3
		"progresso":
			var out4: Array = []
			for id in _progressi_disponibili(s, a.g, a.cosa):
				var c: Dictionary = Dati.progresso[id]
				out4.append({"t": "progresso_scelta", "id": id, "testo": "%s%s" % [c.nome, (" (+%dŦ)" % c.premio) if c.premio > 0 else ""]})
			if not out4.is_empty():
				if (a.cosa == "adattamento" and vr(s, a.g, "mercato_gen") and leader(s) != int(a.g)) or (a.cosa == "avanzamento" and vr(s, a.g, "sovvenzioni")):
					out4.append({"t": "progresso_scelta", "id": "", "testo": "Invece della carta: ottieni 5Ŧ"})
			return out4
		"scelta":
			var out11: Array = []
			for i in a.opzioni.size():
				var o: Dictionary = a.opzioni[i]
				out11.append({"t": "scelta", "i": i, "testo": o.testo, "ia": float(o.get("ia", 0.0))})
			return out11
		"trasporto":
			var out5: Array = _mosse_trasporto(s, a.g)
			out5.append({"t": "trasporto", "team": -1, "testo": "Nessun trasporto"})
			return out5
		"secondo":
			var out6: Array = []
			for m in _mosse_valore_fisso(s, a.g, a.azione, a.valore, a.schermato, a.escluso):
				out6.append(m)
			out6.append({"t": "secondo", "salta": true, "testo": "Nessun secondo team"})
			return out6
		"eredita":
			var out7: Array = []
			for f in a.opzioni:
				out7.append({"t": "eredita", "sito": f.sito, "i": f.i, "testo": "%s su %s (produce %d)" % [Dati.tessere[int(s.siti[f.sito].t[f.i])].nome, Dati.sito(s.era, f.sito).nome, f.v]})
			out7.append({"t": "eredita", "sito": "", "i": 0, "testo": "Nessuna produzione ereditata"})
			return out7
		"scarta_infra":
			var out8: Array = []
			for slot in a.caselle:
				out8.append({"t": "scarta_infra", "casella": slot, "testo": "Scarta %s" % Dati.testo_carta(s.giocatori[a.g].infra[slot])})
			return out8
		"sito":
			var out9: Array = []
			for sid in a.siti:
				out9.append({"t": "sito", "sito": sid, "testo": Dati.sito(s.era, sid).nome})
			return out9
		"team":
			var out10: Array = []
			for ti in a.team:
				out10.append({"t": "team", "team": ti, "testo": "Team su %s" % Dati.sito(s.era, s.team[ti].sito).nome})
			return out10
	return []

static func _chi_ha_base(s: Dictionary, sid: String, g: int, tipo: String = "", az: String = "") -> int:
	# restituisce g se il giocatore ha una base (del tipo) nel sito, altrimenti il primo avversario che ce l'ha, altrimenti -1
	var altro := -1
	if tipo == "" and sid == Dati.casa(s.era): return g
	for b in basi_sito(s, sid):
		if tipo != "" and not e_tipo(s, b, tipo): continue
		if b.g == g: return g
		if az != "" and not puo_usare(s, g, int(b.g), az): continue
		if altro < 0: altro = b.g
	if tipo == "spazioporto" and _onde(s, sid, g): return g
	return altro

## GravTech: una sua base su un sito con gravita' (Cercatori) o su un'Anomalia (Viaggiatori) vale come Spazioporto.
static func _onde(s: Dictionary, sid: String, g: int) -> bool:
	if not vr(s, g, "onde") or not s.siti.has(sid): return false
	var mia := false
	for b in basi_sito(s, sid):
		if int(b.g) == g: mia = true
	if not mia: return false
	if s.era == 2: return int(Dati.sito(2, sid).gravita) > 0
	for k in s.siti[sid].t:
		if k >= 0 and Dati.tessere[k].nome == "Anomalia": return true
	return false

static func _chi_ha_base_regione(s: Dictionary, reg: String, g: int, tipo: String, escludi_sito: String = "", az: String = "") -> int:
	var altro := -1
	for b in basi_regione(s, reg):
		if b.sito == escludi_sito or not e_tipo(s, b, tipo): continue
		if b.g == g: return g
		if az != "" and not puo_usare(s, g, int(b.g), az): continue
		if altro < 0: altro = b.g
	return altro

static func _mosse_movimento(s: Dictionary, g: int, filtro: Dictionary, solo_team: int = -1, valore_fisso: int = -1, sch_fisso: bool = false) -> Array:
	var out: Array = []
	var era: int = s.era
	var tb: Dictionary = Dati.tab(era)
	var casa := Dati.casa(era)
	var altri := _puo_usare_altri(s, g)
	var memo := {}
	var siti_visti := {}
	for ti in team_attivi(s, g):
		if solo_team >= 0 and ti != solo_team: continue
		var da: String = s.team[ti].sito
		if solo_team < 0:
			if siti_visti.has(da): continue
			siti_visti[da] = true
		var r1: String = tb.regione_di[da]
		var base_da := _chi_ha_base(s, da, g, "", "movimento")
		var sp := _chi_ha_base(s, da, g, "spazioporto", "movimento")
		var scudo := -1
		if era >= 2:
			scudo = g if da == casa else _chi_ha_base_regione(s, r1, g, "scudi", "", "movimento")
		var migra = null
		if vr(s, g, "migrare") and valore_fisso < 0 and not filtro.has("carte"): migra = _base_da_migrare(s, g, da)
		var soc_scudo: bool = vr(s, g, "scudi_soc") and leader(s) != g and sp == g
		if not altri:
			if base_da != g: base_da = -1
			if sp != g: sp = -1
			if scudo != g: scudo = -1
		for st in tb.siti:
			var a: String = st.id
			if a == da: continue
			var r2: String = tb.regione_di[a]
			if st.tipo == "orione":
				var adiacente := false
				for v in tb.vicini[r1]:
					if v[0] == r2: adiacente = true
				if not adiacente or not s.colonie.has(r1) or s.colonie[r1].g != g: continue
			var base_a := _chi_ha_base(s, a, g, "", "movimento")
			if not altri and base_a != g: base_a = -1
			var usa_base := -1
			if base_da == g or base_a == g: usa_base = g
			elif base_da >= 0: usa_base = base_da
			elif base_a >= 0: usa_base = base_a
			elif vr(s, g, "rampe"): usa_base = g
			else: continue
			var dd := distanza(s, da, a, g)
			if dd.d < 0: continue
			if migra != null:
				out.append({"t": "movimento", "migra": true, "base_i": int(migra.i), "base_tipo": migra.tipo, "team": ti, "a": a, "d": dd.d,
					"carte": [], "hq": g, "premi": [], "tempo": "", "costo": 2.6, "spesa": 0, "penale": 0, "schermato": true, "valore": dd.d,
					"testo": "Migra da %s a %s (riprendi la base %s)" % [tb.sito[da].nome, st.nome, Dati.BASI_NOME[migra.tipo]]})
			var premi: Array = []
			if usa_base != g: premi.append(usa_base)
			if valore_fisso >= 0:
				var val := valore_fisso + (2 if (era == 1 and sp == g) else 0)
				if val < dd.d: continue
				var pen := 0
				if dd.rad and not sch_fisso and scudo != g and not ha_prog(s, g, "radiazioni"): pen = 2 if era == 2 else 3
				if s.giocatori[g].profitto < pen: continue
				out.append({"t": "secondo", "azione": "movimento", "team": ti, "a": a, "penale": pen, "premi": premi,
					"testo": "Secondo team: da %s a %s" % [tb.sito[da].nome, st.nome]})
				continue
			# varianti: senza aiuti altrui, poi con spazioporto/scudi altrui
			var meglio = null
			for variante in [0, 1]:
				var usa_sp: bool = sp == g or (variante == 1 and sp >= 0)
				var usa_scudo: bool = scudo == g or (variante == 1 and scudo >= 0)
				if variante == 1 and (sp == g or sp < 0) and (scudo == g or scudo < 0): continue
				var ctx := {"scudo": usa_scudo or soc_scudo}
				if usa_sp:
					if era == 1: ctx["add"] = 2
					else: ctx["raddoppia_una"] = true
				if filtro.has("carte"): ctx["fisso"] = filtro
				var chiave := "%s%s%s" % [usa_sp, usa_scudo, era]
				if not memo.has(chiave): memo[chiave] = pagamenti(s, g, "movimento", ctx)
				var sc = _scegli(s, g, "movimento", memo[chiave], dd.d, dd.rad and not usa_scudo and not soc_scudo)
				if sc == null: continue
				var extra := 0.0
				var pr: Array = premi.duplicate()
				if usa_sp and sp != g: pr.append(sp); extra += 1.3
				if usa_scudo and scudo != g and dd.rad: pr.append(scudo); extra += 1.3
				sc.costo += extra
				if meglio == null or sc.costo < meglio.costo:
					sc["premi"] = pr
					meglio = sc
			if meglio == null: continue
			var m := {"t": "movimento", "team": ti, "a": a, "d": dd.d, "testo": "Muovi da %s a %s (distanza %d)" % [tb.sito[da].nome, st.nome, dd.d]}
			m.merge(meglio)
			out.append(m)
	return out

static func _mosse_valore_fisso(s: Dictionary, g: int, azione: String, valore: int, sch: bool, escluso: int) -> Array:
	var out: Array = []
	if azione == "movimento":
		for ti in team_attivi(s, g):
			if ti == escluso: continue
			out.append_array(_mosse_movimento(s, g, {}, ti, valore, sch))
	elif azione == "esplorazione":
		for m in _mosse_esplorazione(s, g, {}, valore):
			if m.team != escluso: out.append(m)
	elif azione == "costruzione":
		for m in _mosse_costruzione(s, g, {}, valore, sch):
			if m.team != escluso: out.append(m)
	return out

static func _caselle_esplorabili(s: Dictionary, sid: String) -> Array:
	var st: Dictionary = Dati.sito(s.era, sid)
	var out: Array = []
	if st.tipo in ["casa", "oltre", "orione", "lagrange"]: return out
	for i in st.caselle.size():
		if s.siti[sid].t[i] < 0:
			var pila := _pila_di(s, sid, i)
			if s.pile.has(pila) and not s.pile[pila].is_empty(): out.append(i)
	return out

static func _mosse_esplorazione(s: Dictionary, g: int, filtro: Dictionary, valore_fisso: int = -1) -> Array:
	var out: Array = []
	var visti := {}
	var pag: Array = []
	if valore_fisso < 0:
		var ctx := {}
		if filtro.has("carte"): ctx["fisso"] = filtro
		pag = pagamenti(s, g, "esplorazione", ctx)
	for ti in team_attivi(s, g):
		var sid: String = s.team[ti].sito
		if visti.has(sid): continue
		if _caselle_esplorabili(s, sid).is_empty(): continue
		visti[sid] = true
		var st: Dictionary = Dati.sito(s.era, sid)
		if valore_fisso >= 0:
			if valore_fisso >= st.e:
				out.append({"t": "secondo", "azione": "esplorazione", "team": ti, "testo": "Secondo team: esplora %s" % st.nome})
			continue
		var sc = _scegli(s, g, "esplorazione", pag, st.e, false)
		if sc == null: continue
		var m := {"t": "esplorazione", "team": ti, "sito": sid, "testo": "Esplora %s (costo %d)" % [st.nome, st.e]}
		m.merge(sc)
		out.append(m)
	return out

static func _costruibile(s: Dictionary, g: int, sid: String) -> bool:
	var st: Dictionary = Dati.sito(s.era, sid)
	if st.tipo in ["casa", "oltre", "orione"]: return false
	if not basi_sito(s, sid).is_empty(): return false
	if _introversi_blocca(s, g, sid): return false
	var n: int = maxi(1, st.caselle.size())
	for i in n:
		if not st.caselle.is_empty() and s.siti[sid].t[i] < 0: return false
		if tipi_possibili(s, g, sid, i).is_empty(): return false
	return true

static func _mosse_costruzione(s: Dictionary, g: int, filtro: Dictionary, valore_fisso: int = -1, sch_fisso: bool = false) -> Array:
	var out: Array = []
	var visti := {}
	var memo := {}
	var altri := _puo_usare_altri(s, g)
	for ti in team_attivi(s, g):
		var sid: String = s.team[ti].sito
		if visti.has(sid) or not _costruibile(s, g, sid): continue
		visti[sid] = true
		var st: Dictionary = Dati.sito(s.era, sid)
		var reg := Dati.regione_di(s.era, sid)
		var serve := _costo_base(s, sid)
		var rad := radiazioni(s, reg)
		var ind := _chi_ha_base_regione(s, reg, g, "industriale", sid, "costruzione") if s.era <= 2 else -1
		var scudo := _chi_ha_base_regione(s, reg, g, "scudi", "", "costruzione") if s.era >= 2 else -1
		if vr(s, g, "stabilirsi") and valore_fisso < 0 and not filtro.has("carte") and not (vr(s, g, "zavorrati") and st.caselle.size() > 1):
			out.append({"t": "costruzione", "stabilisci": true, "team": ti, "sito": sid, "carte": [], "hq": g, "premi": [], "tempo": "", "spesa": 0,
				"penale": 0, "schermato": true, "costo": 3.2, "valore": serve,
				"testo": "Stabilisciti su %s (costruisci gratis, il team torna al quartier generale)" % st.nome})
		if not altri:
			if ind != g: ind = -1
			if scudo != g: scudo = -1
		var puo_scudi := false
		for i in maxi(1, st.caselle.size()):
			if "scudi" in tipi_possibili(s, g, sid, i): puo_scudi = true
		if valore_fisso >= 0:
			var val := valore_fisso * (2 if ind == g else 1)
			if val < serve: continue
			var pen := 0
			if rad and not sch_fisso and scudo != g and not ha_prog(s, g, "radiazioni"): pen = 2 if s.era == 2 else 3
			if s.giocatori[g].profitto < pen and not puo_scudi: continue
			out.append({"t": "secondo", "azione": "costruzione", "team": ti, "sito": sid, "penale": pen, "premi": [],
				"testo": "Secondo team: costruisci su %s" % st.nome})
			continue
		var meglio = null
		for variante in [0, 1]:
			var usa_ind: bool = ind == g or (variante == 1 and ind >= 0)
			var usa_scudo: bool = scudo == g or (variante == 1 and scudo >= 0)
			if variante == 1 and (ind == g or ind < 0) and (scudo == g or scudo < 0): continue
			var ctx := {"scudo": usa_scudo, "finale": 2 if usa_ind else 1}
			if filtro.has("carte"): ctx["fisso"] = filtro
			var chiave := "%s%s" % [usa_ind, usa_scudo]
			if not memo.has(chiave): memo[chiave] = pagamenti(s, g, "costruzione", ctx)
			var sc = _scegli(s, g, "costruzione", memo[chiave], serve, rad and not usa_scudo)
			if sc == null and puo_scudi and rad:
				sc = _scegli(s, g, "costruzione", memo[chiave], serve, false)
				if sc != null: sc["obbligo_scudi"] = true
			if sc == null: continue
			var pr: Array = []
			if usa_ind and ind != g: pr.append(ind); sc.costo += 1.3
			if usa_scudo and scudo != g and rad: pr.append(scudo); sc.costo += 1.3
			if meglio == null or sc.costo < meglio.costo:
				sc["premi"] = pr
				meglio = sc
		if meglio == null: continue
		var m := {"t": "costruzione", "team": ti, "sito": sid, "testo": "Costruisci su %s (costo %d)" % [st.nome, serve]}
		m.merge(meglio)
		out.append(m)
	return out

static func _mosse_trasporto(s: Dictionary, g: int) -> Array:
	var out: Array = []
	var casa := Dati.casa(s.era)
	var miei: Array = [casa]
	var porti := {}
	for sid in s.siti:
		for b in basi_sito(s, sid):
			if b.g == g:
				if not sid in miei: miei.append(sid)
				if b.tipo == "spazioporto" or _onde(s, sid, g): porti[sid] = true
	var ogni := vr(s, g, "trasporto_ogni")
	if porti.is_empty() and not ogni: return out
	for ti in team_attivi(s, g):
		if ti in s.t.get("mossi", []): continue
		var da: String = s.team[ti].sito
		if not da in miei: continue
		for a in miei:
			if a == da: continue
			if porti.has(da) or porti.has(a) or ogni:
				out.append({"t": "trasporto", "team": ti, "a": a, "testo": "Trasporta il team da %s a %s" % [Dati.sito(s.era, da).nome, Dati.sito(s.era, a).nome]})
	return out

static func _mosse_azione(s: Dictionary, g: int, filtro: Dictionary) -> Array:
	var out: Array = []
	var p: Dictionary = s.giocatori[g]
	var era: int = s.era
	var ctx_f := {}
	if filtro.has("carte"): ctx_f["fisso"] = filtro
	# azioni a valore semplice
	for tipo in ["ricerca", "genetica", "rivelazione"]:
		if bloccata(s, tipo): continue
		if tipo == "ricerca" and (p.mano.size() > 7 or (s.mazzo.is_empty() and not s.offerte.any(func(x): return x != ""))): continue
		if tipo == "rivelazione" and era == 1: continue
		if tipo != "ricerca" and not ha_cubo(s, g, "gen" if tipo == "genetica" else "riv") and not (tipo == "rivelazione" and vr(s, g, "rastrellamento")): continue
		var visti := {}
		for pg in pagamenti(s, g, tipo, ctx_f):
			if pg.v <= 0 or visti.has(pg.v): continue
			visti[pg.v] = true
			var m := {"t": tipo, "valore": pg.v, "carte": pg.carte, "hq": pg.hq, "tempo": "", "costo": pg.costo, "premi": [],
				"testo": "%s %d" % [Dati.AZIONI_NOME[tipo], pg.v]}
			out.append(m)
	if not bloccata(s, "produzione"):
		var fonti := fonti_produzione(s, g)
		if not fonti.is_empty():
			var pag := pagamenti(s, g, "produzione", ctx_f)
			var guad := 0
			for k in range(1, fonti.size() + 1):
				guad += fonti[k - 1].v
				for pg in pag:
					if pg.v >= k:
						out.append({"t": "produzione", "fonti": fonti.slice(0, k), "guadagno": guad, "carte": pg.carte, "hq": pg.hq, "tempo": "",
							"costo": pg.costo, "premi": [], "testo": "Produci su %d tessere (+%dŦ)" % [k, guad]})
						break
	if not bloccata(s, "movimento"): out.append_array(_mosse_movimento(s, g, filtro))
	if not bloccata(s, "esplorazione"): out.append_array(_mosse_esplorazione(s, g, filtro))
	if not bloccata(s, "costruzione"): out.append_array(_mosse_costruzione(s, g, filtro))
	if not bloccata(s, "progresso") and not filtro.has("carte"):
		out.append_array(mosse_progresso(s, g, vr(s, g, "infra_offerte")))
		if vr(s, g, "riconversione"): out.append_array(_mosse_riconversione(s, g))
		if vr(s, g, "razzia"): out.append_array(_mosse_razzia(s, g))
	if not bloccata(s, "speciale") and not filtro.has("carte"):
		for id in p.mano:
			var sp: String = Dati.carte[id].speciale
			if sp == "brevetto":
				out.append({"t": "speciale", "carta": id, "carte": [], "hq": g, "premi": [], "testo": "Brevetto dell'antimateria: ottieni 2Ŧ"})
			elif sp == "sonda":
				for st in Dati.tab(era).siti:
					if st.caselle.is_empty() or st.tipo in ["casa", "oltre", "orione"]: continue
					if s.siti[st.id].t[0] >= 0 or not team_in(s, st.id).is_empty() or not basi_sito(s, st.id).is_empty(): continue
					if _caselle_esplorabili(s, st.id).is_empty(): continue
					out.append({"t": "speciale", "carta": id, "sito": st.id, "carte": [], "hq": g, "premi": [], "testo": "Sonda: scopri una tessera su %s" % st.nome})
			elif sp == "prototipo":
				for ti in team_attivi(s, g):
					if s.team[ti].sito != "interno": continue
					for st in Dati.tab(era).siti:
						if st.tipo in ["casa", "oltre"]: continue
						out.append({"t": "speciale", "carta": id, "team": ti, "sito": st.id, "carte": [], "hq": g, "premi": [], "testo": "Prototipo ad antimateria: sposta un team su %s" % st.nome})
					break
	if era == 3 and not bloccata(s, "colonizza") and not filtro.has("carte"):
		out.append_array(_mosse_colonizza(s, g))
	if (s.mazzo_vuoto and not s.get("solo", false)) or out.is_empty():
		out.append({"t": "passa", "carte": [], "hq": g, "premi": [], "testo": "Passa" if s.mazzo_vuoto else "Nessuna azione possibile"})
	return out

# ------------------------------------------------------------------ colonie
static func colonie_di(s: Dictionary, g: int) -> Array:
	var out: Array = []
	for r in s.colonie:
		if s.colonie[r].g == g: out.append(r)
	return out

static func _mosse_colonizza(s: Dictionary, g: int) -> Array:
	var out: Array = []
	if s.col_disp.is_empty(): return out
	var p: Dictionary = s.giocatori[g]
	for st in Dati.tab(3).siti:
		if st.tipo != "stella" or s.colonie.has(st.id): continue
		var sid: String = st.id
		var ok := true; var n_basi := 0; var ind := false; var col := 0
		var blocco := fobi_attivi(s, sid)
		for i in st.caselle.size():
			var mia := false
			for b in s.siti[sid].b[i]:
				n_basi += 1
				if b.g == g: mia = true
				if b.tipo == "industriale": ind = true
			if s.siti[sid].t[i] < 0 or not mia: ok = false
			elif not blocco and not s.siti[sid].sf[i]: col += Dati.tessere[s.siti[sid].t[i]].col
		if not ok: continue
		var gratis: Array = []
		var cp := col
		if col > 0: gratis.append("tessere")
		for r in colonie_di(s, g):
			if vicine(s, r, sid):
				cp += 1; gratis.append("colonia vicina"); break
		if ind: cp += 1; gratis.append("base Industriale")
		if n_basi >= 2: cp += 1; gratis.append("due basi")
		if ha_prog(s, g, "tolleranza"): cp += 1; gratis.append("Tolleranza ambientale")
		if vr(s, g, "zone") and (st.multi or _ha_anomalia(s, sid)): cp += 1; gratis.append("Zone abitabili")
		var extra: Array = []
		var soglia: int = 12 if st.multi else 8
		if not vr(s, g, "no_cp_costr"):
			for pg in pagamenti(s, g, "costruzione", {"colonia": true}):
				if pg.v >= soglia:
					extra.append({"cosa": "costruzione", "cp": 1, "costo": pg.costo, "carte": pg.carte, "hq": pg.hq}); break
		if p.profitto >= 5: extra.append({"cosa": "spesa", "cp": 1, "costo": 6.5})
		for ti in s.team.size():
			if s.team[ti].g == g and s.team[ti].sito == sid:
				if vr(s, g, "terra"): extra.append({"cosa": "team", "cp": 2, "costo": 6.0, "team": ti})
				else: extra.append({"cosa": "team", "cp": 1, "costo": 9.0, "team": ti})
				break
		if vr(s, g, "col_pot"):
			var migliore := ""
			for id in p.mano:
				if Dati.carte[id].infra and (migliore == "" or _costo_carta(id) < _costo_carta(migliore)): migliore = id
			if migliore != "": extra.append({"cosa": "scarta", "cp": 1, "costo": _costo_carta(migliore) + 0.3, "carta": migliore})
		if vr(s, g, "eden"):
			for id in p.mano:
				for o in Dati.carte[id].opzioni:
					if o.tipo == "genetica" and int(o.valore) > 0:
						extra.append({"cosa": "scarta", "cp": int(o.valore), "costo": _costo_carta(id) + 0.3, "carta": id}); break
		extra.sort_custom(func(a, b): return a.costo / a.cp < b.costo / b.cp)
		for nome_c in s.col_disp:
			var c: Dictionary = Dati.colonie[nome_c]
			var manca: int = c.valore - cp
			var usati: Array = []
			var somma := 0
			var carte_usate := {}
			for u in extra:
				if somma >= manca: break
				if u.cosa == "scarta":
					if carte_usate.has(u.carta): continue
					carte_usate[u.carta] = true
				usati.append(u); somma += int(u.cp)
			if somma < manca: continue
			var carte: Array = []; var hq := g; var costo := 0.0
			for u in usati:
				costo += u.costo
				if u.cosa == "costruzione": carte = u.carte; hq = u.hq
			out.append({"t": "colonizza", "regione": sid, "colonia": nome_c, "extra": usati, "carte": carte, "hq": hq, "premi": [],
				"costo": costo, "testo": "Colonia %s (valore %d) su %s" % [nome_c, c.valore, st.nome]})
	return out

static func _colonizza(s: Dictionary, g: int, m: Dictionary) -> void:
	var c: Dictionary = Dati.colonie[m.colonia]
	for u in m.extra:
		if u.cosa == "spesa": guadagna(s, g, -5, "Punto Colonia")
		elif u.cosa == "team":
			s.team[int(u.team)].sito = ""; s.team[int(u.team)].fermo = true; s.team[int(u.team)]["fuori"] = true
			if vr(s, g, "terra"): s.giocatori[g].team_ris += 1
		elif u.cosa == "scarta":
			if u.carta in s.giocatori[g].mano:
				s.giocatori[g].mano.erase(u.carta); s.scarti.append(u.carta)
	s.col_disp.erase(m.colonia)
	s.colonie[m.regione] = {"nome": m.colonia, "g": g}
	s.t["colonia"] = true
	s.eventi.append({"e": "colonia", "regione": m.regione, "g": g, "nome": m.colonia})
	diario(s, "%s fonda la colonia %s su %s." % [nome(s, g), m.colonia, Dati.sito(3, m.regione).nome], g)
	if vr(s, g, "slancio2") and colonie_di(s, g).size() == 2: s.t["extra_v"] = true
	_paga_speculazioni(s, "colonia", m.colonia, g)
	match c.effetto:
		"avanzamenti_in_gioco":
			var n := 0
			for k in s.giocatori.size(): n += conta_prog(s, k, "avanzamento")
			guadagna(s, g, n, "colonia " + c.nome)
		"adattamenti_in_gioco":
			var n2 := 0
			for k in s.giocatori.size(): n2 += conta_prog(s, k, "adattamento")
			guadagna(s, g, n2 / 2, "colonia " + c.nome)
		"tuoi_progressi": guadagna(s, g, conta_prog(s, g, ""), "colonia " + c.nome)
		"sicurezza":
			var n3 := 0
			for sid in s.siti:
				for b in basi_sito(s, sid):
					if b.g == g and e_tipo(s, b, "sicurezza"):
						n3 += 1; break
			guadagna(s, g, n3, "colonia " + c.nome)
		"premio_contratto":
			var best := 0
			var righe: Array = Dati.contratti["12" if s.giocatori.size() <= 2 else "34"]
			for r in 7:
				if s.contr[r] < 3: best = maxi(best, int(righe[r].viaggiatori[2]))
			guadagna(s, g, best, "colonia " + c.nome)
	for r in s.colonie:
		var col: Dictionary = s.colonie[r]
		if int(col.g) == Solo.comp(s): continue
		var eff: String = Dati.colonie[col.nome].effetto
		if col.g == g:
			if eff == "tu_colonizzi_1": guadagna(s, g, 1, "colonia " + col.nome)
			elif eff == "tu_colonizzi_n": guadagna(s, g, colonie_di(s, g).size(), "colonia " + col.nome)
		else:
			if eff == "avv_colonizza_1": guadagna(s, col.g, 1, "colonia " + col.nome)
			elif eff == "avv_colonizza_2": guadagna(s, col.g, 2, "colonia " + col.nome)

# ------------------------------------------------------------------ vantaggi e progresso
static func _mosse_vantaggio(s: Dictionary, a: Dictionary) -> Array:
	var out: Array = []
	var c: Dictionary = Dati.carte[a.carta]
	var k: String = c.vantaggio
	var base := "Gioca %s: " % c.titolo
	if s.get("solo", false):
		out.append({"t": "vantaggio", "si": true, "testo": base + String(Solo.VANT_SOLO.get(k, c.testo))})
		out.append({"t": "vantaggio", "si": false, "testo": "Non giocare %s" % c.titolo})
		return out
	if k == "sabotaggio":
		for az in NOMINABILI:
			if az == "rivelazione" and s.era == 1: continue
			if az == "colonizza" and s.era < 3: continue
			out.append({"t": "vantaggio", "si": true, "azione": az, "testo": base + "blocca " + Dati.AZIONI_NOME[az]})
	elif k == "recupero_nome":
		var tipi := {}
		for id in s.offerte:
			if id == "": continue
			for o in Dati.carte[id].opzioni: tipi[o.tipo] = true
		for az in tipi:
			out.append({"t": "vantaggio", "si": true, "azione": az, "testo": base + "prendi dalle offerte le carte con " + Dati.AZIONI_NOME[az]})
	else:
		out.append({"t": "vantaggio", "si": true, "testo": base + c.testo})
	out.append({"t": "vantaggio", "si": false, "testo": "Non giocare %s" % c.titolo})
	return out

static func _vantaggio_possibile(s: Dictionary, g: int, carta: String, ev: String, dati: Dictionary) -> bool:
	if not carta in s.giocatori[g].mano: return false
	var k: String = Dati.carte[carta].vantaggio
	var attivo: bool = g == s.turno
	match ev:
		"inizio_turno":
			match k:
				"intercettazione": return attivo and not s.t.get("extra", false)
				"recupero_nome": return attivo and s.offerte.any(func(x): return x != "")
				"competitori": return attivo
				"sabotaggio": return true
				"piratare": return not attivo and s.offerte.any(func(x): return x != "")
				"incompatibile":
					if not attivo: return false
					for p in s.giocatori:
						for slot in p.infra:
							if p.infra[slot] != "" and Dati.carte[p.infra[slot]].era < s.era: return true
					return false
		"scarti": return k == "rubare" and not attivo and not s.t.giocate.is_empty()
		"fine_turno":
			if k != "microbi": return false
			for sid in s.siti:
				for i in s.siti[sid].t.size():
					if s.siti[sid].t[i] >= 0 and "v" in Dati.tessere[s.siti[sid].t[i]].icone and not s.siti[sid].b[i].is_empty(): return true
			return false
		"contratto": return k in ["mercato21", "mercato32"]
		"produzione": return k == "diversione" and not attivo
		"avanzamento2":
			if k != "fuga" or g == int(dati.chi): return false
			return _copia_senza_premio(s, g, dati.chiave) != ""
	return false

static func _copia_senza_premio(s: Dictionary, g: int, chiave: String) -> String:
	if ha_prog(s, g, chiave): return ""
	for id in s.prog_disp:
		if Dati.progresso[id].chiave == chiave and Dati.progresso[id].premio == 0: return id
	return ""

static func _progressi_disponibili(s: Dictionary, g: int, cosa: String) -> Array:
	var per_chiave := {}
	for id in s.prog_disp:
		var c: Dictionary = Dati.progresso[id]
		if (cosa != "qualsiasi" and c.tipo != cosa) or ha_prog(s, g, c.chiave): continue
		var libero: bool = c.chiave == "figli" and vr(s, g, "reclute")
		match ("" if libero else String(c.prerequisito)):
			"adattamento":
				if conta_prog(s, g, "adattamento") < 1: continue
			"due_avanzamenti":
				if conta_prog(s, g, "avanzamento") < 2: continue
			"trasmettitore":
				if not ha_prog(s, g, "trasmettitore"): continue
		if c.chiave == "figli" and s.giocatori[g].team_ris <= 0: continue
		if not per_chiave.has(c.chiave) or c.premio > Dati.progresso[per_chiave[c.chiave]].premio:
			per_chiave[c.chiave] = id
	var out: Array = per_chiave.values()
	out.sort()
	return out

static func _prendi_progresso(s: Dictionary, g: int, id: String) -> void:
	var c: Dictionary = Dati.progresso[id]
	s.prog_disp.erase(id)
	s.giocatori[g].prog.append(id)
	diario(s, "%s ottiene %s: %s." % [nome(s, g), "l'Adattamento" if c.tipo == "adattamento" else "l'Avanzamento", c.nome], g)
	s.eventi.append({"e": "progresso", "g": g, "id": id})
	if c.premio > 0: guadagna(s, g, c.premio, c.nome)
	if s.get("ventures", false): _dopo_progresso(s, g, c)
	match c.chiave:
		"materia":
			avanza_cubo(s, g, "gen", 2); avanza_cubo(s, g, "riv", 2)
		"figli":
			var liberi: Array = []
			for st in Dati.tab(3).siti:
				if st.tipo == "stella" and team_in(s, st.id).is_empty(): liberi.append(st.id)
			if not liberi.is_empty() and s.giocatori[g].team_ris > 0:
				s.coda.push_front({"op": "sito", "g": g, "siti": liberi, "scopo": "figli", "titolo": "Figli delle stelle: dove nasce il nuovo team?"})
		"trasmettitore":
			var miei: Array = []
			for ti in s.team.size():
				var t: Dictionary = s.team[ti]
				if t.g == g and not t.get("fuori", false) and (t.sito == "sol" or Dati.sito(3, t.sito).tipo == "stella") and not t.fermo: miei.append(ti)
			if not miei.is_empty():
				s.coda.push_front({"op": "team", "g": g, "team": miei, "scopo": "trasmettitore", "titolo": "Trasmettitore entangled: quale team trasferisci?"})
	if c.tipo == "avanzamento" and c.premio == 2:
		s.coda.push_front({"op": "finestra", "ev": "avanzamento2", "dati": {"chi": g, "chiave": c.chiave}})

# ------------------------------------------------------------------ contratti
static func _righe_contratti(s: Dictionary) -> Array:
	return Dati.contratti["12" if s.giocatori.size() <= 2 else "34"]

static func _colonna(era: int) -> String:
	return ["", "marinai", "cercatori", "viaggiatori"][era]

static func premio_contratto(s: Dictionary, r: int) -> int:
	var righe := _righe_contratti(s)
	var tot := 0
	if r == 7:
		for e in range(int(s.contr[7]) + 1, s.era + 1):
			if s.ottavo[e - 1] != null: tot += int(s.ottavo[e - 1].premio)
		return tot
	for e in range(int(s.contr[r]) + 1, s.era + 1):
		tot += int(righe[r][_colonna(e)][2])
	return tot

static func _mie_basi(s: Dictionary, g: int) -> Array:
	var out: Array = []
	for sid in s.siti:
		for i in s.siti[sid].b.size():
			for b in s.siti[sid].b[i]:
				if b.g == g: out.append({"sito": sid, "i": i, "tipo": b.tipo, "reg": Dati.regione_di(s.era, sid)})
	return out

static func condizione(s: Dictionary, g: int, cond: String, n: int) -> bool:
	var p: Dictionary = s.giocatori[g]
	var era: int = s.era
	var basi := _mie_basi(s, g)
	var regioni := {}
	var siti := {}
	for b in basi:
		regioni[b.reg] = int(regioni.get(b.reg, 0)) + 1
		siti[b.sito] = true
	match cond:
		"prima_produzione": return s.t.get("prodotto", false)
		"basi_lagrange", "basi_non_lagrange":
			var c := 0
			for b in basi:
				if (Dati.sito(era, b.sito).tipo == "lagrange") == (cond == "basi_lagrange"): c += 1
			return c >= n
		"prima_base_marte":
			for b in basi:
				if Dati.sito(era, b.sito).tipo == "marte": return true
			return false
		"genetica": return p.gen >= n
		"infra", "infra_era":
			var c2 := 0
			for slot in p.infra:
				var id: String = p.infra[slot]
				if id == "": continue
				if cond == "infra" or (Dati.carte[id].era == era and not Dati.carte[id].iniziale): c2 += 1
			return c2 >= n
		"regioni": return regioni.size() >= n
		"progressi": return p.prog.size() >= n
		"basi_asteroide":
			var c3 := 0
			for b in basi:
				if Dati.sito(era, b.sito).tipo == "asteroide": c3 += 1
			return c3 >= n
		"regioni_oltre_giove":
			var c4 := 0
			for r in ["saturno", "urano", "nettuno", "plutone"]:
				if regioni.has(r): c4 += 1
			return c4 >= n
		"basi_oltre_urano": return int(regioni.get("nettuno", 0)) + int(regioni.get("plutone", 0)) >= n
		"basi_in_regione":
			for r in regioni:
				if regioni[r] >= n: return true
			return false
		"siti_acqua_vita":
			var c5 := 0
			for sid in siti:
				var trovato := false
				for k in s.siti[sid].t:
					if k >= 0 and ("a" in Dati.tessere[k].icone or "v" in Dati.tessere[k].icone): trovato = true
				if trovato: c5 += 1
			return c5 >= n
		"prima_colonia": return not colonie_di(s, g).is_empty()
		"valore_colonie":
			var v := 0
			for r in colonie_di(s, g): v += Dati.colonie[s.colonie[r].nome].valore
			return v >= n
		"regioni_multistella":
			var c6 := 0
			for r in regioni:
				if Dati.tab(3).regioni[r].get("multi", false): c6 += 1
			return c6 >= n
		"regioni_non_adiacenti":
			return _indipendenti(s, regioni.keys(), [], n)
	return _condizione_v(s, g, cond, n, basi)

static func _indipendenti(s: Dictionary, cand: Array, scelte: Array, n: int) -> bool:
	if scelte.size() >= n: return true
	if cand.size() + scelte.size() < n: return false
	var r: String = cand[0]
	var resto: Array = cand.slice(1)
	var libero := true
	for v in Dati.tab(s.era).vicini[r]:
		if v[0] in scelte: libero = false
	if libero and _indipendenti(s, resto, scelte + [r], n): return true
	return _indipendenti(s, resto, scelte, n)

static func _reclama(s: Dictionary, g: int, r: int) -> void:
	var premio := premio_contratto(s, r)
	var cc := contratto(s, r)
	s.contr[r] = s.era
	s.fatti_era += 1
	diario(s, "%s completa il contratto %d: %s." % [nome(s, g), r + 1, cc.nome], g)
	var p: Dictionary = s.giocatori[g]
	if vr(s, g, "slancio1") and int(p.get("contr_era", 0)) != int(s.era):
		s.t["extra_v"] = true
	p["contr_era"] = int(s.era)
	_paga_speculazioni(s, "contratto", str(r), g)
	if s.get("solo", false): Solo.contratto_preso(s, r)
	s.eventi.append({"e": "contratto", "g": g, "r": r})
	guadagna(s, g, premio, "contratto %d" % (r + 1))
	s.t["contratti_turno"] = int(s.t.get("contratti_turno", 0)) + 1
	for reg in s.colonie:
		var col: Dictionary = s.colonie[reg]
		if col.g != g and Dati.colonie[col.nome].effetto == "avv_contratto_1":
			guadagna(s, col.g, 1, "colonia " + col.nome)
	s.coda.push_front({"op": "finestra", "ev": "contratto", "dati": {"chi": g}})

# ------------------------------------------------------------------ applicazione delle mosse
static func applica(s: Dictionary, m: Dictionary) -> void:
	s.eventi = []
	_applica(s, m)
	avanza(s)

static func _paga(s: Dictionary, g: int, m: Dictionary) -> void:
	var p: Dictionary = s.giocatori[g]
	for id in m.get("carte", []):
		p.mano.erase(id)
		s.t.giocate.append(id)
	var empatia := ha_prog(s, g, "empatia")
	var hq: int = int(m.get("hq", g))
	if hq != g and not s.t.get("competitori", false) and (not empatia or vr(s, hq, "impassibili")):
		s.t.ricompense.append(hq)
	for k in m.get("premi", []):
		if not empatia or vr(s, int(k), "impassibili"): s.t.ricompense.append(int(k))
	if int(m.get("spesa", 0)) > 0: guadagna(s, g, -int(m.spesa), "valore mancante")
	s.t["azione"] = m.t
	if not m.get("carte", []).is_empty():
		var nomi: Array = []
		for id in m.carte: nomi.append(Dati.carte[id].titolo)
		s.eventi.append({"e": "carte", "g": g, "carte": m.carte})

static func _muovi(s: Dictionary, ti: int, a: String, diretto: bool = false) -> void:
	var t: Dictionary = s.team[ti]
	var g: int = t.g
	if t.sito != "" and s.siti.has(t.sito) and s.siti[t.sito].rec == ti: s.siti[t.sito].rec = -1
	var da: String = t.sito
	t.sito = a
	var st: Dictionary = Dati.sito(s.era, a)
	t.pista = 3 if (st.tipo == "stella" and not diretto) else 0
	s.eventi.append({"e": "muovi", "team": ti, "da": da, "a": a})
	if st.tipo == "oltre":
		t.fermo = true
		if not s.oltre_disp.is_empty():
			var quale: int = s.oltre_disp.pop_front()
			s.giocatori[g].oltre.append(quale)
			diario(s, "%s raggiunge %s e prende il segnalino %dº Oltre." % [nome(s, g), st.nome, quale], g)
	elif st.tipo == "orione":
		t.fermo = true
		if team_in(s, a).size() == 1:
			guadagna(s, g, 5 if s.orione == 0 else 2, "Braccio di Orione")
			s.orione += 1

static func _esplora(s: Dictionary, g: int, ti: int) -> void:
	var sid: String = s.team[ti].sito
	for i in _caselle_esplorabili(s, sid):
		var pila := _pila_di(s, sid, i)
		if ha_prog(s, g, "focus") and pila in ["e3", "primaria"] and s.pile[pila].size() >= 2:
			var l: Array = s.pile[pila]
			if _pregio(Dati.tessere[l[-2]]) > _pregio(Dati.tessere[l[-1]]):
				var x = l[-1]; l[-1] = l[-2]; l[-2] = x
		_scopri(s, g, sid, i, pila, ti)
	if s.team[ti].sito == sid: s.siti[sid].rec = ti
	s.t.mossi.append(ti)

static func _pregio(t: Dictionary) -> float:
	if t.speciale == "ritardo": return -3.0
	if t.speciale == "fobi": return -1.0
	return t.premio + 2.0 * maxi(0, t.P) + 2.0 * t.col + 1.5 * t.gen + 1.5 * t.riv - 0.4 * t.base

static func _piazza_base(s: Dictionary, g: int, sid: String, i: int, tipo: String) -> void:
	var p: Dictionary = s.giocatori[g]
	var st: Dictionary = s.siti[sid]
	p.basi[tipo] -= 1
	st.b[i].append({"g": g, "tipo": tipo})
	s.t.costruite.append({"sito": sid, "tipo": tipo})
	s.eventi.append({"e": "base", "g": g, "sito": sid, "i": i, "tipo": tipo})
	diario(s, "%s costruisce una base %s su %s." % [nome(s, g), Dati.BASI_NOME[tipo], Dati.sito(s.era, sid).nome], g)
	var t: Dictionary = Dati.tessere[st.t[i]] if st.t[i] >= 0 else {}
	var reg := Dati.regione_di(s.era, sid)
	match tipo:
		"biolab":
			avanza_cubo(s, g, "gen", 1)
			for k in s.giocatori.size():
				if k != g and vr(s, k, "ricombinazione"):
					diario(s, "Ricombinazione: %s avanza la Genetica." % nome(s, k), k)
					avanza_cubo(s, k, "gen", 1)
		"sfruttamento":
			var v: int = maxi(0, t.get("P", 0)) + (int(t.get("col", 0)) if s.era == 3 else 0)
			if vr(s, g, "esaurire"): v += 1
			st.sf[i] = true
			guadagna(s, g, v, "Sfruttamento")
	if tipo == "ricerca" or (tipo == "sicurezza" and vr(s, g, "ricerca_mil")):
		s.coda.push_front({"op": "offerta", "g": g, "riv": s.era == 3, "titolo": "Base Ricerca: prendi una carta dalle offerte"})
		if vr(s, g, "complesso"):
			var opz: Array = [{"testo": "Ottieni 1Ŧ", "ia": 1.3}]
			for k2 in 4:
				if s.offerte[k2] != "": opz.append({"testo": "Prendi %s" % Dati.testo_carta(s.offerte[k2]), "ia": 1.0 + randf() * 0.6, "i": k2})
			chiedi(s, g, "complesso", "Complesso militare-industriale: 1Ŧ o una carta?", opz)
	if tipo == "sicurezza" and vr(s, g, "protezione"):
		var np := regioni_protette(s, g)
		if np > 0: guadagna(s, g, np, "Protezione")
	if tipo == "sicurezza" or ha_prog(s, g, "campi"):
		var gia := false; var avversarie := 0
		for sid2 in s.siti:
			var reg2 := Dati.regione_di(s.era, sid2)
			if reg2 != reg and not (s.era == 3 and vicine(s, reg, reg2)): continue
			for j in s.siti[sid2].b.size():
				for b in s.siti[sid2].b[j]:
					if b.g != g: avversarie += 1
					if e_tipo(s, b, "sicurezza") and not (sid2 == sid and j == i and b.g == g and b.tipo == tipo): gia = true
		if not gia: guadagna(s, g, avversarie, "base Sicurezza")
		if not t.is_empty() and t.speciale == "fobi":
			for k in st.t:
				if k >= 0: _premi_tessera(s, g, Dati.tessere[k])

static func _fine_costruzione(s: Dictionary, op: Dictionary) -> void:
	var g: int = op.g
	var sid: String = op.sito
	var con_scudi := false
	for c in op.fatte:
		if c == "scudi": con_scudi = true
	if int(op.penale) > 0 and not con_scudi:
		guadagna(s, g, -int(op.penale), "radiazioni")
	var rec: int = s.siti[sid].rec
	if rec >= 0 and s.team[rec].g != g and s.team[rec].sito == sid and not vr(s, g, "corsa"):
		guadagna(s, s.team[rec].g, 2, "base costruita sulla sua scoperta")
	if not int(op.team) in s.t.mossi: s.t.mossi.append(int(op.team))
	if s.get("ventures", false): _dopo_costruzione(s, g, op)

static func _applica(s: Dictionary, m: Dictionary) -> void:
	var a: Dictionary = s.attesa
	var g: int = a.g
	var p: Dictionary = s.giocatori[g]
	s.attesa = null
	match m.t:
		"passa":
			if s.mazzo_vuoto:
				var primo_a_passare := true
				for q in s.giocatori:
					if q.passato: primo_a_passare = false
				p.passato = true
				diario(s, "%s passa." % p.nome, g)
				if primo_a_passare and vr(s, g, "fede") and leader(s) != g: guadagna(s, g, 5, "Fede nel futuro")
			else:
				diario(s, "%s non può fare alcuna azione." % p.nome, g)
		"ricerca":
			if a.tipo == "azione":
				_paga(s, g, m)
				diario(s, "%s fa Ricerca %d." % [p.nome, m.valore], g)
				s.coda.push_front({"op": "ricerca", "g": g, "n": int(m.valore)})
			else:
				var op: Dictionary = a.op
				if int(m.da) == -2: return
				if int(m.da) == -1: pesca(s, g)
				else:
					var c := _prendi_offerta(s, g, int(m.da))
					diario(s, "%s prende %s dalle offerte." % [p.nome, Dati.testo_carta(c)], g)
				s.t["ricerca_prese"] = int(s.t.get("ricerca_prese", 0)) + 1
				if int(op.n) > 1: s.coda.push_front({"op": "ricerca", "g": g, "n": int(op.n) - 1})
		"genetica", "rivelazione":
			_paga(s, g, m)
			diario(s, "%s fa %s %d." % [p.nome, Dati.AZIONI_NOME[m.t], m.valore], g)
			avanza_cubo(s, g, "gen" if m.t == "genetica" else "riv", int(m.valore))
			if m.t == "genetica": s.t["genetica_fatta"] = true
			if m.t == "rivelazione" and vr(s, g, "rastrellamento") and leader(s) != g:
				var np := regioni_protette(s, g)
				if np > 0: guadagna(s, g, np, "Rastrellamento")
		"produzione":
			_paga(s, g, m)
			var tot := 0
			for f in m.fonti: tot += int(f.v)
			diario(s, "%s Produce su %d tessere." % [p.nome, m.fonti.size()], g)
			guadagna(s, g, tot, "Produzione")
			s.t["prodotto"] = true
			for reg in s.colonie:
				var col: Dictionary = s.colonie[reg]
				if col.g != g and Dati.colonie[col.nome].effetto == "avv_produce_1": guadagna(s, col.g, 1, "colonia " + col.nome)
			if ha_prog(s, g, "socio"):
				var best := -1; var chi := -1
				for k in s.giocatori.size():
					if k != g and s.giocatori[k].profitto > best: best = s.giocatori[k].profitto; chi = k
				if chi >= 0: guadagna(s, chi, -1, "Socio occulto")
			s.coda.push_front({"op": "finestra", "ev": "produzione", "dati": {"guadagno": tot}})
		"movimento":
			_paga(s, g, m)
			if int(m.get("penale", 0)) > 0: guadagna(s, g, -int(m.penale), "radiazioni")
			if m.get("migra", false):
				var da0: String = s.team[int(m.team)].sito
				var lista: Array = s.siti[da0].b[int(m.base_i)]
				for k in lista.size():
					if int(lista[k].g) == g and lista[k].tipo == m.base_tipo:
						lista.remove_at(k); break
				p.basi[m.base_tipo] += 1
				s.eventi.append({"e": "base_via", "g": g, "sito": da0, "i": int(m.base_i), "tipo": m.base_tipo})
				diario(s, "%s Migra: riprende la base %s da %s." % [p.nome, Dati.BASI_NOME[m.base_tipo], Dati.sito(s.era, da0).nome], g)
			diario(s, "%s muove un team da %s a %s." % [p.nome, Dati.sito(s.era, s.team[int(m.team)].sito).nome, Dati.sito(s.era, m.a).nome], g)
			_muovi(s, int(m.team), m.a)
			s.t.mossi.append(int(m.team))
			if vr(s, g, "mega") and m.get("tempo", "") != "" and Dati.tab(3).regioni[Dati.regione_di(3, m.a)].get("multi", false):
				s.team[int(m.team)].pista = 0
				diario(s, "Mega onde: il team arriva subito sulla stella.", g)
			if m.get("tempo", "") == "due":
				s.coda.push_front({"op": "secondo", "g": g, "azione": "movimento", "valore": int(m.valore), "schermato": bool(m.schermato), "escluso": int(m.team)})
		"esplorazione":
			_paga(s, g, m)
			_esplora(s, g, int(m.team))
			if vr(s, g, "rover"): _chiedi_progresso(s, g, "Rover veloci: vuoi fare Progresso?")
			if vr(s, g, "grandtour"): _chiedi_grand_tour(s, g, int(m.team))
			if m.get("tempo", "") == "due":
				s.coda.push_front({"op": "secondo", "g": g, "azione": "esplorazione", "valore": int(m.valore), "schermato": false, "escluso": int(m.team)})
		"costruzione":
			_paga(s, g, m)
			if m.get("tempo", "") == "due":
				s.coda.push_front({"op": "secondo", "g": g, "azione": "costruzione", "valore": int(m.valore), "schermato": bool(m.schermato), "escluso": int(m.team)})
			s.coda.push_front({"op": "tipi_base", "g": g, "sito": m.sito, "i": 0, "team": int(m.team), "penale": int(m.get("penale", 0)),
				"obbligo": bool(m.get("obbligo_scudi", false)), "fatte": [], "seconda": false, "stabilisci": bool(m.get("stabilisci", false)), "azione": true})
		"secondo":
			if m.get("salta", false): return
			if not ha_prog(s, g, "empatia"):
				for k in m.get("premi", []): s.t.ricompense.append(int(k))
			match m.azione:
				"movimento":
					if int(m.get("penale", 0)) > 0: guadagna(s, g, -int(m.penale), "radiazioni")
					_muovi(s, int(m.team), m.a); s.t.mossi.append(int(m.team))
				"esplorazione": _esplora(s, g, int(m.team))
				"costruzione":
					s.coda.push_front({"op": "tipi_base", "g": g, "sito": m.sito, "i": 0, "team": int(m.team), "penale": int(m.get("penale", 0)),
						"obbligo": false, "fatte": [], "seconda": false})
		"tipo_base":
			var op2: Dictionary = a.op
			var sid: String = op2.sito
			var st: Dictionary = Dati.sito(s.era, sid)
			if m.tipo != "":
				_piazza_base(s, g, sid, int(op2.i), m.tipo)
				op2.fatte.append(m.tipo)
			var prossima: int = int(op2.i) + 1
			if m.tipo != "" and not op2.seconda and s.era == 3 and ha_prog(s, g, "ibridi") and int(op2.i) < int(st.get("primarie", 0)):
				var altri := tipi_possibili(s, g, sid, int(op2.i), [m.tipo])
				if not altri.is_empty():
					var o3: Dictionary = op2.duplicate(); o3.seconda = true
					s.coda.push_front({"op": "dopo", "cosa": "tipi_base", "dati": o3})
					return
			if prossima < maxi(1, st.caselle.size()):
				var o4: Dictionary = op2.duplicate(); o4.i = prossima; o4.seconda = false
				s.coda.push_front({"op": "dopo", "cosa": "tipi_base", "dati": o4})
			else:
				s.coda.push_front({"op": "dopo", "cosa": "fine_costruzione", "dati": op2})
		"progresso":
			s.t["azione"] = "progresso"
			fai_progresso(s, g, m)
			if vr(s, g, "capi"):
				_chiedi_progresso(s, g, "Capi progetto: un secondo Progresso?", String(m.casella))
		"speciale":
			p.mano.erase(m.carta); s.t.giocate.append(m.carta)
			s.t["azione"] = "speciale"
			match Dati.carte[m.carta].speciale:
				"brevetto": guadagna(s, g, 2, "Brevetto dell'antimateria")
				"sonda":
					diario(s, "%s lancia una sonda verso %s." % [p.nome, Dati.sito(s.era, m.sito).nome], g)
					_scopri(s, g, m.sito, 0, _pila_di(s, m.sito, 0))
				"prototipo":
					diario(s, "%s sposta un team su %s con il Prototipo ad antimateria." % [p.nome, Dati.sito(s.era, m.sito).nome], g)
					_muovi(s, int(m.team), m.sito); s.t.mossi.append(int(m.team))
		"colonizza":
			_paga(s, g, m)
			_colonizza(s, g, m)
		"trasporto":
			if int(m.team) >= 0:
				diario(s, "%s trasporta un team su %s." % [p.nome, Dati.sito(s.era, m.a).nome], g)
				_muovi(s, int(m.team), m.a, true)
		"offerta":
			if int(m.da) >= 0:
				var c2 := _prendi_offerta(s, g, int(m.da))
				diario(s, "%s prende %s dalle offerte." % [p.nome, Dati.testo_carta(c2)], g)
			elif int(m.da) == -3: avanza_cubo(s, g, "riv", 1)
		"progresso_scelta":
			if m.id == "":
				guadagna(s, g, 5, "invece della carta " + ("Adattamento" if a.cosa == "adattamento" else "Avanzamento"))
			else:
				_prendi_progresso(s, g, m.id)
		"scelta": _scelta_fatta(s, g, a, a.opzioni[int(m.i)])
		"riconverti":
			s.t["azione"] = "riconverti"
			_riconverti(s, g, m)
		"razzia":
			s.t["azione"] = "razzia"
			_razzia(s, g, m)
		"eredita":
			if m.sito != "":
				var st2: Dictionary = s.siti[m.sito]
				var tipo_b := ""
				for b in st2.b[int(m.i)]:
					if b.g == g: tipo_b = b.tipo
				p.eredita = {"t": int(st2.t[int(m.i)]), "tipo": tipo_b, "era": s.era, "sfr": false}
				diario(s, "%s tiene come Produzione ereditata %s." % [p.nome, Dati.tessere[int(st2.t[int(m.i)])].nome], g)
		"scarta_infra":
			p.infra[m.casella] = ""
		"sito":
			if a.scopo == "figli":
				p.team_ris -= 1
				s.team.append({"g": g, "sito": m.sito, "pista": 0, "fermo": false})
				s.eventi.append({"e": "muovi", "team": s.team.size() - 1, "da": "", "a": m.sito})
			elif a.scopo == "trasmettitore":
				_muovi(s, int(a.team_scelto), m.sito, true)
		"team":
			var vuoti: Array = []
			for st3 in Dati.tab(3).siti:
				if st3.tipo == "stella" and team_in(s, st3.id).is_empty() and basi_sito(s, st3.id).is_empty(): vuoti.append(st3.id)
			if not vuoti.is_empty():
				s.coda.push_front({"op": "sito", "g": g, "siti": vuoti, "scopo": "trasmettitore", "team_scelto": int(m.team), "titolo": "Trasmettitore entangled: verso quale sistema?"})
		"vantaggio":
			if not m.si: return
			var carta: String = a.carta
			p.mano.erase(carta); s.scarti.append(carta)
			var c3: Dictionary = Dati.carte[carta]
			diario(s, "%s gioca il Vantaggio %s." % [p.nome, c3.titolo], g)
			s.eventi.append({"e": "vantaggio", "g": g, "carta": carta})
			if s.get("solo", false):
				Solo.vantaggio_tuo(s, carta, a.dati)
				return
			match c3.vantaggio:
				"intercettazione": s.t["extra"] = true
				"competitori": s.t["competitori"] = true
				"sabotaggio":
					s.blocchi.append({"g": g, "azione": m.azione})
					diario(s, "Azione bloccata: %s." % Dati.AZIONI_NOME[m.azione], g)
				"recupero_nome":
					for i in 4:
						var id: String = s.offerte[i]
						if id == "": continue
						for o in Dati.carte[id].opzioni:
							if o.tipo == m.azione:
								_prendi_offerta(s, g, i); break
				"piratare": s.coda.push_front({"op": "offerta", "g": g, "riv": false, "titolo": "Piratare: prendi una carta dalle offerte"})
				"rubare":
					for id2 in s.t.giocate: p.mano.append(id2)
					s.t.giocate = []
				"microbi":
					for sid3 in s.siti:
						for i2 in s.siti[sid3].t.size():
							var k: int = s.siti[sid3].t[i2]
							if k >= 0 and "v" in Dati.tessere[k].icone:
								for b2 in s.siti[sid3].b[i2]: guadagna(s, b2.g, -1, "Microbi ostili")
				"mercato21": guadagna(s, g, 2 if int(a.dati.chi) == g else 1, "Influenza sul mercato")
				"mercato32": guadagna(s, g, 3 if int(a.dati.chi) == g else 2, "Influenza sul mercato")
				"diversione": guadagna(s, g, (int(a.dati.guadagno) + 1) / 2, "Diversione")
				"fuga":
					var copia := _copia_senza_premio(s, g, a.dati.chiave)
					if copia != "": _prendi_progresso(s, g, copia)
				"incompatibile":
					var n: int = s.giocatori.size()
					for d in range(n - 1, -1, -1):
						var k2: int = (s.turno + d) % n
						var caselle: Array = []
						for slot in s.giocatori[k2].infra:
							var idc: String = s.giocatori[k2].infra[slot]
							if idc != "" and Dati.carte[idc].era < s.era: caselle.append(slot)
						if caselle.size() == 1: s.giocatori[k2].infra[caselle[0]] = ""
						elif caselle.size() > 1: s.coda.push_front({"op": "scarta_infra", "g": k2, "caselle": caselle, "titolo": "Incompatibile: quale carta Infra scarti?"})
				"trattative":
					_reclama(s, g, int(a.dati.r))

# ------------------------------------------------------------------ flusso del gioco
static func avanza(s: Dictionary) -> void:
	var guardia := 0
	while not s.finita and guardia < 5000:
		guardia += 1
		if s.attesa != null:
			var ms := mosse(s)
			if ms.size() == 1 and s.attesa.tipo != "azione":
				_applica(s, ms[0])
				continue
			if ms.size() == 1 and ms[0].t == "passa" and not s.mazzo_vuoto:
				_applica(s, ms[0])
				continue
			return
		if s.coda.is_empty():
			s.coda.append({"op": "turno_inizio"})
		_esegui(s, s.coda.pop_front())

static func _attendi(s: Dictionary, g: int, tipo: String, extra: Dictionary = {}) -> void:
	var a := {"g": g, "tipo": tipo}
	a.merge(extra)
	s.attesa = a

static func _esegui(s: Dictionary, op: Dictionary) -> void:
	var n: int = s.giocatori.size()
	match op.op:
		"turno_inizio":
			var g: int = s.turno
			s.turni += 1
			s.t = {"giocate": [], "ricompense": [], "mossi": [], "costruite": []}
			var restano: Array = []
			for b in s.blocchi:
				if b.g != g: restano.append(b)
			s.blocchi = restano
			for t in s.team:
				if t.g == g and t.pista > 0:
					t.pista -= 1
					if t.pista == 0: s.eventi.append({"e": "arrivo", "sito": t.sito, "g": g})
			s.eventi.append({"e": "turno", "g": g})
			if g == Solo.comp(s):
				s.coda = [{"op": "comp_turno"}, {"op": "contratti"}, {"op": "turno_fine"}] + s.coda
				return
			s.coda = [{"op": "finestra", "ev": "inizio_turno", "dati": {}}, {"op": "azione"}, {"op": "contratti"}, {"op": "ricompense"},
				{"op": "trasporto"}, {"op": "scarta"}, {"op": "pesca_fine"}, {"op": "turno_fine"}] + s.coda
			if s.ventures: _inizio_turno_ventures(s, g)
		"finestra":
			var lista: Array = []
			if s.get("solo", false):
				for id in s.giocatori[0].mano:
					if Dati.carte[id].vantaggio != "" and Solo.vantaggio_possibile(s, id, op.ev, op.dati):
						lista.append({"op": "vantaggio", "g": 0, "carta": id, "ev": op.ev, "dati": op.dati})
				s.coda = lista + s.coda
				return
			for d in n:
				var k: int = (s.turno + d) % n
				if vr(s, k, "no_vantaggi"): continue
				for id in s.giocatori[k].mano:
					if Dati.carte[id].vantaggio != "" and _vantaggio_possibile(s, k, id, op.ev, op.dati):
						lista.append({"op": "vantaggio", "g": k, "carta": id, "ev": op.ev, "dati": op.dati})
			s.coda = lista + s.coda
		"vantaggio":
			if s.get("solo", false):
				if Solo.vantaggio_possibile(s, op.carta, op.ev, op.dati):
					_attendi(s, 0, "vantaggio", {"carta": op.carta, "ev": op.ev, "dati": op.dati})
			elif _vantaggio_possibile(s, int(op.g), op.carta, op.ev, op.dati):
				_attendi(s, int(op.g), "vantaggio", {"carta": op.carta, "ev": op.ev, "dati": op.dati})
		"azione":
			if s.giocatori[s.turno].passato: return
			_attendi(s, s.turno, "azione")
		"ricerca": _attendi(s, int(op.g), "ricerca", {"op": op})
		"offerta": _attendi(s, int(op.g), "offerta", {"riv": op.get("riv", false), "titolo": op.get("titolo", ""), "facoltativa": op.get("facoltativa", false)})
		"progresso":
			if s.era >= 2 and not _progressi_disponibili(s, int(op.g), op.tipo).is_empty():
				_attendi(s, int(op.g), "progresso", {"cosa": op.tipo})
		"tipi_base":
			var tipi := tipi_possibili(s, int(op.g), op.sito, int(op.i), op.fatte if op.seconda else [])
			if op.obbligo and "scudi" in tipi and not "scudi" in op.fatte: tipi = ["scudi"]
			if tipi.is_empty():
				s.coda.push_front({"op": "dopo", "cosa": "fine_costruzione", "dati": op}); return
			_attendi(s, int(op.g), "tipo_base", {"op": op, "tipi": tipi, "facoltativa": op.seconda, "sito": op.sito, "i": op.i})
		"dopo":
			if op.cosa == "tipi_base": _esegui(s, op.dati)
			else: _fine_costruzione(s, op.dati)
		"secondo": _attendi(s, int(op.g), "secondo", op)
		"sito": _attendi(s, int(op.g), "sito", op)
		"team": _attendi(s, int(op.g), "team", op)
		"scelta": _attendi(s, int(op.g), "scelta", op)
		"comp_turno": Solo.turno(s)
		"comp_esegui": Solo.esegui(s, String(op.carta))
		"solo_scarto": Solo.chiedi_scarto(s)
		"scarta_infra": _attendi(s, int(op.g), "scarta_infra", op)
		"contratti":
			var g2: int = s.turno
			for r in n_contratti(s):
				if int(s.contr[r]) >= s.era: continue
				if r == 5 and contiene(hq_dati(s, g2).get("no_contratti", []), 6): continue
				var cc := contratto(s, r)
				if cc.is_empty(): continue
				if condizione(s, g2, cc.cond, int(cc.n)):
					_reclama(s, g2, r)
				elif r in [1, 3, 6] and int(cc.n) > 1 and condizione(s, g2, cc.cond, int(cc.n) - 1):
					for id in s.giocatori[g2].mano:
						if Dati.carte[id].vantaggio == "trattative" and not vr(s, g2, "no_vantaggi"):
							s.coda.push_front({"op": "trattative", "g": g2, "carta": id, "r": r}); break
		"trattative":
			if op.carta in s.giocatori[int(op.g)].mano and int(s.contr[int(op.r)]) < s.era:
				_attendi(s, int(op.g), "vantaggio", {"carta": op.carta, "ev": "trattative", "dati": {"r": op.r}})
		"ricompense":
			for d in range(1, n):
				var k2: int = (s.turno + d) % n
				if vr(s, k2, "no_ricompense") or (vr(s, k2, "tangenti") and leader(s) == k2): continue
				for x in s.t.ricompense:
					if int(x) == k2 and not s.mazzo.is_empty():
						pesca(s, k2)
						diario(s, "%s riceve una ricompensa e pesca una carta." % nome(s, k2), k2)
		"trasporto":
			if not _mosse_trasporto(s, s.turno).is_empty(): _attendi(s, s.turno, "trasporto")
		"scarta":
			s.coda = [{"op": "finestra", "ev": "scarti", "dati": {}}, {"op": "scarta2"}] + s.coda
		"scarta2":
			for id in s.t.giocate: s.scarti.append(id)
			s.t.giocate = []
			for i in 4:
				if s.offerte[i] == "" and not s.mazzo.is_empty():
					s.offerte[i] = s.mazzo.pop_back()
					if s.mazzo.is_empty() and not s.mazzo_vuoto:
						s.mazzo_vuoto = true; s.innescata = true; s["vuoto_da"] = s.turni
						diario(s, "Il mazzo è finito: da ora si può passare.")
		"pesca_fine":
			s.coda.push_front({"op": "finestra", "ev": "fine_turno", "dati": {}})
			if not s.giocatori[s.turno].passato:
				if s.ventures: _passo6(s, s.turno)
				elif s.giocatori[s.turno].mano.size() <= 4: pesca(s, s.turno)
		"turno_fine": _turno_fine(s)
		"era_fine": _era_fine(s)
		"era_fine_2": _fine_partita(s)
		"eredita":
			var g3: int = int(op.g)
			var opzioni: Array = []
			if s.ventures and not bool(hq_dati(s, g3).get("eredita", true)): return
			for f in fonti_produzione(s, g3):
				if f.sito != "eredita": opzioni.append(f)
			if not opzioni.is_empty(): _attendi(s, g3, "eredita", {"opzioni": opzioni})
		"era_nuova":
			for p in s.giocatori:
				for b in Dati.BASI: p.basi[b] = Dati.BASI_NUM[b]
				if p.eredita != null: p.basi[p.eredita.tipo] -= 1
				p.team_ris = 4
			s.era += 1
			_prepara_era(s)

static func _turno_fine(s: Dictionary) -> void:
	var n: int = s.giocatori.size()
	var g: int = s.turno
	var az: String = s.t.get("azione", "")
	var pg: Dictionary = s.giocatori[g]
	pg["ripeti"] = (int(pg.get("ripeti", 0)) + 1) if (az == pg.get("ult", "") and az == "progresso") else 0
	pg["ult"] = az
	if s.get("solo", false):
		Solo.turno_fine(s, g); return
	if s.ventures and int(s.era) == 3 and not s.dichiarato and int(s.fatti_era) >= 2:
		s.dichiarato = true
		s.coda = _scelte_punteggio(s, g) + [{"op": "turno_fine"}] + s.coda
		return
	var extra_v: bool = s.t.get("extra_v", false)
	if vr(s, g, "adatt_rapido") and s.t.get("genetica_fatta", false) and s.t.get("adatt_preso", false) and not (vr(s, g, "non_umani") and leader(s) == g):
		extra_v = true
	if extra_v and not pg.passato:
		diario(s, "%s fa un altro turno (regola del suo HQ)." % nome(s, g), g)
		s.coda.push_front({"op": "turno_inizio"}); return
	if s.t.get("extra", false):
		diario(s, "%s fa un altro turno." % nome(s, g), g)
		s.coda.push_front({"op": "turno_inizio"}); return
	if s.ultimi == null:
		var innesco := false
		if s.fatti_era >= 6:
			innesco = true
			diario(s, "Sei contratti completati: ogni altro giocatore fa un ultimo turno.")
		elif s.mazzo_vuoto:
			var passati := 0
			for p in s.giocatori:
				if p.passato: passati += 1
			if passati >= (1 if n == 2 else 2) or passati == n:
				innesco = true
				diario(s, "Ultimo turno per chi non ha passato.")
		if innesco:
			s.innescata = true
			s.ultimi = []
			for d in range(1, n):
				var k: int = (g + d) % n
				if not s.giocatori[k].passato: s.ultimi.append(k)
	if s.ultimi != null:
		while not s.ultimi.is_empty() and s.giocatori[int(s.ultimi[0])].passato: s.ultimi.pop_front()
		if s.ultimi.is_empty():
			s.coda.push_front({"op": "era_fine"}); return
		s.turno = int(s.ultimi.pop_front())
		s.coda.push_front({"op": "turno_inizio"}); return
	for d in range(1, n + 1):
		var k2: int = (g + d) % n
		if not s.giocatori[k2].passato:
			s.turno = k2
			s.coda.push_front({"op": "turno_inizio"}); return
	s.coda.push_front({"op": "era_fine"})

static func _era_fine(s: Dictionary) -> void:
	var n: int = s.giocatori.size()
	diario(s, "Finisce l'era %s." % Dati.ERE_NOME[s.era])
	if not s.spec.is_empty():
		for sp in s.spec:
			var k: int = int(sp.g)
			s.giocatori[k].team_ris += 1
			if vr(s, k, "fallita"): guadagna(s, k, -1, "Speculazione fallita")
		s.spec = []
	if s.era >= s.era_finale and s.ventures and int(s.era) == 3 and not s.dichiarato:
		s.dichiarato = true
		s.coda = _scelte_punteggio(s, int(s.turno)) + [{"op": "era_fine_2"}]
		return
	if s.era >= s.era_finale:
		_fine_partita(s); return
	if s.get("solo", false): Solo.bonus_fine_era(s)
	var ops: Array = []
	for g in n:
		if g != Solo.comp(s): ops.append({"op": "eredita", "g": g})
	ops.append({"op": "era_nuova"})
	s.coda = ops

static func _fine_partita(s: Dictionary) -> void:
	var n: int = s.giocatori.size()
	s.punteggi = []
	for g in n:
		var p: Dictionary = s.giocatori[g]
		var riga := {"g": g, "prima": p.profitto, "voci": []}
		if g == Solo.comp(s):
			riga["totale"] = p.profitto; riga["spareggio"] = [0, 0]
			s.punteggi.append(riga)
			continue
		if s.era == 3:
			for r in colonie_di(s, g):
				if Dati.colonie[s.colonie[r].nome].effetto == "contratto_fine_era":
					var best := 0; var quale := -1
					for k in 7:
						if int(s.contr[k]) < 3 and premio_contratto(s, k) > best: best = premio_contratto(s, k); quale = k
					if quale >= 0:
						s.contr[quale] = 3; p.profitto += best
						riga.voci.append(["Colonia %s: contratto %d" % [s.colonie[r].nome, quale + 1], best])
			var nc: int = colonie_di(s, g).size()
			var bonus: int = [-1, 1, 4, 8, 13][mini(nc, 4)]
			var voce: String = "1 colonia" if nc == 1 else "%d colonie" % nc
			var h: int = int(p.hq)
			if s.ventures and int(p.alt) > 0:
				if h == 2:
					var cp := _miglior_copia(s, g)
					bonus = int(cp[0])
					if int(cp[1]) >= 0: voce = "copia la carta di %s" % nome(s, int(cp[1]))
				elif h != 10:
					bonus = alt_valore(s, g, h); voce = "profitto alternativo"
			if s.ventures and int(p.alt) > 0 and h == 10:
				riga["nova"] = true
			else:
				p.profitto = maxi(0, p.profitto + bonus)
				riga.voci.append([voce, bonus])
				riga["agg"] = bonus
			var val := 0
			for r in colonie_di(s, g): val += Dati.colonie[s.colonie[r].nome].valore
			riga["spareggio"] = [val, p.prog.size()]
		else:
			if 1 in p.oltre: p.profitto += 3; riga.voci.append(["1º Oltre", 3])
			if 2 in p.oltre: p.profitto += 1; riga.voci.append(["2º Oltre", 1])
			if s.era == 1 and p.gen > 0: p.profitto += p.gen; riga.voci.append(["Genetica", p.gen])
			riga["spareggio"] = [_mie_basi(s, g).size(), 0]
		riga["totale"] = p.profitto
		s.punteggi.append(riga)
	for riga in s.punteggi:
		if not riga.get("nova", false): continue
		var g2: int = int(riga.g)
		var p2: Dictionary = s.giocatori[g2]
		var avv: int = int(p2.alt_avv)
		if avv < 0: continue
		var agg := {}
		for r2 in s.punteggi:
			if r2.has("agg"): agg[int(r2.g)] = int(r2.agg)
		var v: int = int(agg.get(avv, 0))
		var piu_alto := true
		for k in agg:
			if int(k) != g2 and int(agg[k]) > v: piu_alto = false
		if piu_alto: v += 4
		p2.profitto = maxi(0, p2.profitto + v)
		riga.voci.append(["come l'adeguamento di %s%s" % [nome(s, avv), " (il più alto, +4)" if piu_alto else ""], v])
		riga["totale"] = p2.profitto
	var ordine: Array = s.punteggi.duplicate()
	ordine.sort_custom(func(a, b):
		if a.totale != b.totale: return a.totale > b.totale
		if a.spareggio[0] != b.spareggio[0]: return a.spareggio[0] > b.spareggio[0]
		return a.spareggio[1] > b.spareggio[1])
	s.vincitori = []
	for r in ordine:
		if r.totale == ordine[0].totale and r.spareggio == ordine[0].spareggio: s.vincitori.append(r.g)
	s.finita = true
	s.attesa = null
	if s.get("solo", false): s.esito = Solo.esito(s)
	var nomi: Array = []
	for v in s.vincitori: nomi.append(nome(s, v))
	diario(s, "Partita finita. Vince %s." % " e ".join(nomi))

# ------------------------------------------------------------------ Ventures: preparazione delle ere
## Ordine dei giocatori dal numero di HQ piu' basso (primo giocatore dell'era Marinai).
static func _ordine_hq(s: Dictionary) -> Array:
	var o: Array = range(s.giocatori.size())
	o.sort_custom(func(a, b): return int(s.giocatori[a].hq) < int(s.giocatori[b].hq))
	return o

static func _mani_ventures(s: Dictionary, iniziali: Array, altre: Array) -> void:
	var era: int = s.era
	var n: int = s.giocatori.size()
	var tempo: Array = []
	for i in range(1, 9): tempo.append("T%d" % i)
	_mescola(s, tempo)
	_mescola(s, iniziali)
	var mazzo: Array = altre
	for p in s.giocatori:
		p.mano = []; p.passato = false
	var ordine := _ordine_hq(s)
	if era >= 2:
		ordine = []
		for d in n: ordine.append((int(s.turno) + d) % n)
	for g in ordine:
		var p: Dictionary = s.giocatori[g]
		for c in hq_dati(s, g).carte[era - 1]:
			match String(c):
				"S":
					if not iniziali.is_empty(): p.mano.append(iniziali.pop_back())
				"T":
					if not tempo.is_empty(): p.mano.append(tempo.pop_back())
				"T3":
					if n >= 3 and not tempo.is_empty(): p.mano.append(tempo.pop_back())
				"T4":
					if n >= 4 and not tempo.is_empty(): p.mano.append(tempo.pop_back())
				_:
					if Dati.carte.has(c):
						mazzo.erase(c); iniziali.erase(c)
						p.mano.append(c)
	_mescola(s, mazzo)
	mazzo.append_array(iniziali)
	s.mazzo = mazzo
	if era == 1:
		s.turno = ordine[0]
		s.oltre_disp = [1, 2]

static func _inizio_era_ventures(s: Dictionary) -> void:
	var era: int = s.era
	var n: int = s.giocatori.size()
	for g in n:
		var p: Dictionary = s.giocatori[g]
		var d := hq_dati(s, g)
		for b in d.get("basi_max", {}):
			p.basi[b] = mini(int(p.basi[b]), int(d.basi_max[b]))
		for c in d.carte[era - 1]:
			if Dati.progresso.has(c) and c in s.prog_disp and not ha_prog(s, g, Dati.progresso[c].chiave):
				_prendi_progresso(s, g, c)
	# ottavo contratto
	var chi := -1
	if era == 1:
		var o := _ordine_hq(s); chi = o[o.size() - 1]
	else:
		var minimo := 999999
		for g in n:
			var v: int = s.giocatori[g].profitto
			if v < minimo or (v == minimo and int(s.giocatori[g].hq) > int(s.giocatori[chi].hq)):
				minimo = v; chi = g
	var mazzetto: Array = Dati.contratti8[str(era)]
	var carta: Dictionary = mazzetto[_rnd(s) % mazzetto.size()]
	var opzioni: Array = []
	for lato in ["a", "b"]:
		var c8: Array = carta[lato]
		if contiene(c8[3], n):
			opzioni.append({"testo": "%s (%dŦ)" % [c8[4], int(c8[2])], "ia": randf(), "cond": c8[0], "n": int(c8[1]), "premio": int(c8[2]), "nome": c8[4]})
	chiedi(s, chi, "ottavo", "Scegli l'ottavo contratto dell'era", opzioni, true)

static func contiene(a: Array, n: int) -> bool:
	for x in a:
		if int(x) == n: return true
	return false

static func n_contratti(s: Dictionary) -> int:
	return 8 if s.get("ventures", false) else 7

## Testo, condizione, valore e premio del contratto r nell'era in corso.
static func contratto(s: Dictionary, r: int) -> Dictionary:
	if r == 7:
		var o = s.ottavo[int(s.era) - 1]
		if o == null: return {}
		return o
	var c: Array = _righe_contratti(s)[r][_colonna(s.era)]
	return {"cond": c[0], "n": int(c[1]), "premio": int(c[2]), "nome": String(Dati.contratti.testi[c[0]]).replace("{n}", str(int(c[1])))}

## Condizioni degli ottavi contratti di Ventures.
static func _condizione_v(s: Dictionary, g: int, cond: String, n: int, basi: Array) -> bool:
	var p: Dictionary = s.giocatori[g]
	var era: int = s.era
	if cond.begins_with("basi_tipo:"):
		var tipo: String = cond.substr(10)
		var c := 0
		for sid in s.siti:
			for b in basi_sito(s, sid):
				if b.g == g and e_tipo(s, b, tipo): c += 1
		return c >= n
	match cond:
		"basi_su_esotici", "basi_su_minerali", "base_su_pirati":
			var nome_t: String = {"basi_su_esotici": "Elementi esotici", "basi_su_minerali": "Minerali abbondanti", "base_su_pirati": "Pirati!"}[cond]
			var c2 := 0
			for b in basi:
				var k: int = s.siti[b.sito].t[b.i]
				if k >= 0 and Dati.tessere[k].nome == nome_t: c2 += 1
			return c2 >= n
		"base_su_reclamata":
			for b in basi:
				var rec: int = s.siti[b.sito].rec
				if rec >= 0 and s.team[rec].g != g and s.team[rec].sito == b.sito: return true
			return false
		"oltre_e_basi": return not p.oltre.is_empty() and basi.size() >= n
		"carte_in_mano": return p.mano.size() >= n
		"seconda_base_marte":
			var c3 := 0
			for b in basi:
				if Dati.sito(era, b.sito).tipo == "marte": c3 += 1
			return c3 >= n
		"basi_stesso_tipo":
			var per := {}
			for b in basi: per[b.tipo] = int(per.get(b.tipo, 0)) + 1
			for t in per:
				if per[t] >= n: return true
			return false
		"ricerca_4": return int(s.t.get("ricerca_prese", 0)) >= n
		"colonie_vicine":
			var mie := colonie_di(s, g)
			for a in mie:
				for b2 in mie:
					if a != b2 and vicine(s, a, b2): return true
			return false
		"avanzamenti": return conta_prog(s, g, "avanzamento") >= n
		"adattamenti": return conta_prog(s, g, "adattamento") >= n
		"team_orione":
			var siti := {}
			for t in s.team:
				if t.g == g and t.sito != "" and s.siti.has(t.sito) and Dati.sito(era, t.sito).tipo == "orione": siti[t.sito] = true
			return siti.size() >= n
		"colonie_una_tessera":
			var c4 := 0
			for r in colonie_di(s, g):
				if Dati.sito(3, r).caselle.size() == 1: c4 += 1
			return c4 >= n
	return false

# ------------------------------------------------------------------ Ventures: effetti puntuali
static func _penale_genetica(s: Dictionary, g: int, c: String) -> void:
	if c == "" or not vr(s, g, "penale"): return
	for o in Dati.carte[c].opzioni:
		if o.tipo == "genetica":
			guadagna(s, g, int(o.valore), "Penale: carta Genetica"); return

static func _dopo_scoperta(s: Dictionary, g: int, t: Dictionary) -> void:
	if not s.get("ventures", false): return
	if vr(s, g, "compenso") and not (vr(s, g, "antitrust") and leader(s) == g):
		guadagna(s, g, 1, "Compenso dello scopritore")
	if vr(s, g, "puri") and int(t.gen) > 0 and leader(s) != g:
		guadagna(s, g, int(t.gen), "Restiamo puri")
	if vr(s, g, "ricadute") and int(t.riv) > 0 and s.offerte.any(func(x): return x != ""):
		s.coda.push_front({"op": "offerta", "g": g, "riv": false, "facoltativa": true, "titolo": "Ricadute tecnologiche: prendi una carta dalle offerte"})

static func _paga_speculazioni(s: Dictionary, cosa: String, chi: String, g: int) -> void:
	var resto: Array = []
	for sp in s.spec:
		if sp.cosa == cosa and sp.chi == chi and (cosa == "contratto" or int(sp.g) != g):
			var k: int = int(sp.g)
			s.giocatori[k].team_ris += 1
			var premio: int = {"contratto": 1, "progresso": 2, "colonia": 3}[cosa]
			diario(s, "La speculazione di %s va a segno: il team torna al quartier generale." % nome(s, k), k)
			if vr(s, k, "materie"):
				var poche: bool = s.giocatori[k].mano.size() < 5
				chiedi(s, k, "materie", "Speculazione riuscita: Ŧ o carte?", [
					{"testo": "Ottieni %dŦ" % premio, "ia": 1.0 + premio, "n": premio, "soldi": true},
					{"testo": "Pesca %d carte dal mazzo" % premio, "ia": (1.2 * premio) if poche else 0.4, "n": premio, "soldi": false}])
			else:
				guadagna(s, k, premio, "speculazione")
		else:
			resto.append(sp)
	s.spec = resto

static func _opzioni_speculazione(s: Dictionary, g: int) -> Array:
	var out: Array = []
	if not vr(s, g, "speculazione") or int(s.giocatori[g].team_ris) <= 0: return out
	var gia := {}
	for sp in s.spec:
		if int(sp.g) == g: gia[sp.cosa + ":" + sp.chi] = true
	for r in n_contratti(s):
		if int(s.contr[r]) >= s.era or gia.has("contratto:%d" % r): continue
		var cc := contratto(s, r)
		if cc.is_empty(): continue
		out.append({"testo": "Specula sul contratto %d: %s" % [r + 1, cc.nome], "ia": 1.1 - 0.12 * float(6 - int(s.fatti_era)), "cosa": "contratto", "chi": str(r)})
	if vr(s, g, "spec_prog"):
		var visti := {}
		for id in s.prog_disp:
			var ch: String = Dati.progresso[id].chiave
			if visti.has(ch) or gia.has("progresso:" + ch): continue
			visti[ch] = true
			out.append({"testo": "Specula sulla carta Progresso %s" % Dati.progresso[id].nome, "ia": 1.0, "cosa": "progresso", "chi": ch})
	if vr(s, g, "spec_col"):
		for nome_c in s.col_disp:
			if gia.has("colonia:" + nome_c): continue
			out.append({"testo": "Specula sulla colonia %s" % nome_c, "ia": 1.3, "cosa": "colonia", "chi": nome_c})
	return out

## Regioni che il giocatore protegge (Stellar Security).
static func regioni_protette(s: Dictionary, g: int) -> int:
	var tb: Dictionary = Dati.tab(s.era)
	var proiez := vr(s, g, "proiezione")
	var sic := {}   # regione -> {g: true}
	var occupate := {}
	for sid in s.siti:
		var reg: String = tb.regione_di[sid]
		for b in basi_sito(s, sid):
			if e_tipo(s, b, "sicurezza"):
				if not sic.has(reg): sic[reg] = {}
				sic[reg][int(b.g)] = true
			if int(b.g) != g: occupate[reg] = true
	for t in s.team:
		if int(t.g) != g and t.sito != "" and tb.regione_di.has(t.sito): occupate[tb.regione_di[t.sito]] = true
	var n := 0
	for reg in occupate:
		var mia := false; var altrui := false
		for r2 in sic:
			if r2 != reg and not (proiez and vicine(s, reg, r2)): continue
			for k in sic[r2]:
				if int(k) == g: mia = true
				else: altrui = true
		if mia and not altrui: n += 1
	return n

# ------------------------------------------------------------------ Ventures: azioni speciali
static func _base_da_migrare(s: Dictionary, g: int, sid: String) -> Variant:
	if not s.siti.has(sid): return null
	var st: Dictionary = s.siti[sid]
	var pref := ["spazioporto", "sicurezza", "ricerca", "scudi", "industriale", "biolab", "raffineria", "attrazione"]
	var meglio = null; var best := 99
	for i in st.b.size():
		var tot := 0
		for b in st.b[i]:
			if int(b.g) == g: tot += 1
		if vr(s, g, "zavorrati") and tot < 2: continue
		for b in st.b[i]:
			if int(b.g) != g or b.tipo == "sfruttamento": continue
			var k := pref.find(String(b.tipo))
			if k >= 0 and k < best:
				best = k; meglio = {"i": i, "tipo": b.tipo}
	return meglio

## Caselle Infra su cui il giocatore puo' fare Progresso.
static func caselle_infra(s: Dictionary, g: int) -> Array:
	var out: Array = s.giocatori[g].infra.keys()
	out.sort()
	if vr(s, g, "infra3_adatt") and conta_prog(s, g, "adattamento") < 2: out.erase("3")
	return out

## Mosse di Progresso: carte dalla mano (e dalle offerte per InfraMaxx).
static func mosse_progresso(s: Dictionary, g: int, offerte: bool, escludi_casella: String = "") -> Array:
	var out: Array = []
	var p: Dictionary = s.giocatori[g]
	for slot in caselle_infra(s, g):
		if slot == escludi_casella: continue
		for id in p.mano:
			if not Dati.carte[id].infra: continue
			out.append({"t": "progresso", "carta": id, "casella": slot, "carte": [], "hq": g, "premi": [],
				"testo": "Progresso: %s nella casella Infra %s" % [Dati.testo_carta(id), slot]})
		if offerte:
			for i in 4:
				var id2: String = s.offerte[i]
				if id2 == "" or not Dati.carte[id2].infra: continue
				out.append({"t": "progresso", "carta": id2, "offerta": i, "casella": slot, "carte": [], "hq": g, "premi": [],
					"testo": "Progresso dalle offerte: %s nella casella Infra %s" % [Dati.testo_carta(id2), slot]})
	return out

## Polaris GCI: sostituire una propria base costruita in un turno precedente.
static func _mosse_riconversione(s: Dictionary, g: int) -> Array:
	var out: Array = []
	var nuove := {}
	for c in s.t.get("costruite", []): nuove[c.sito] = true
	for sid in s.siti:
		if nuove.has(sid): continue
		for i in s.siti[sid].b.size():
			for b in s.siti[sid].b[i]:
				if int(b.g) != g or b.tipo == "sfruttamento": continue
				for tipo in tipi_possibili(s, g, sid, i, [b.tipo]):
					out.append({"t": "riconverti", "sito": sid, "i": i, "da": b.tipo, "tipo": tipo, "carte": [], "hq": g, "premi": [],
						"testo": "Riconverti su %s: da %s a %s" % [Dati.sito(s.era, sid).nome, Dati.BASI_NOME[b.tipo], Dati.BASI_NOME[tipo]]})
	return out

static func _riconverti(s: Dictionary, g: int, m: Dictionary) -> void:
	var lista: Array = s.siti[m.sito].b[int(m.i)]
	for k in lista.size():
		if int(lista[k].g) == g and lista[k].tipo == m.da:
			lista.remove_at(k); break
	diario(s, "%s riconverte la base %s su %s." % [nome(s, g), Dati.BASI_NOME[m.da], Dati.sito(s.era, m.sito).nome], g)
	s.eventi.append({"e": "base_via", "g": g, "sito": m.sito, "i": int(m.i), "tipo": m.da})
	_piazza_base(s, g, m.sito, int(m.i), m.tipo)

## D.P. Roberts: Razzia, allontana il team di un avversario da un sito dove c'e' un tuo team.
static func _mosse_razzia(s: Dictionary, g: int) -> Array:
	var out: Array = []
	var visti := {}
	for ti in team_attivi(s, g):
		var sid: String = s.team[ti].sito
		if visti.has(sid) or sid == Dati.casa(s.era): continue
		visti[sid] = true
		var reg := Dati.regione_di(s.era, sid)
		for tj in team_in(s, sid):
			var k: int = int(s.team[tj].g)
			if k == g or s.team[tj].get("fuori", false): continue
			var protetto := false
			for sid2 in s.siti:
				var r2 := Dati.regione_di(s.era, sid2)
				if r2 != reg and not vicine(s, reg, r2): continue
				for b in basi_sito(s, sid2):
					if int(b.g) == k and e_tipo(s, b, "sicurezza"): protetto = true
			if protetto: continue
			out.append({"t": "razzia", "team": tj, "sito": sid, "carte": [], "hq": g, "premi": [],
				"testo": "Razzia: allontana il team di %s da %s" % [nome(s, k), Dati.sito(s.era, sid).nome]})
	return out

static func _razzia(s: Dictionary, g: int, m: Dictionary) -> void:
	var tj: int = int(m.team)
	var k: int = int(s.team[tj].g)
	diario(s, "%s fa una Razzia: il team di %s lascia %s." % [nome(s, g), nome(s, k), Dati.sito(s.era, m.sito).nome], g)
	var opzioni: Array = [{"testo": Dati.sito(s.era, Dati.casa(s.era)).nome, "ia": 0.0, "sito": Dati.casa(s.era), "team": tj}]
	for sid in s.siti:
		if sid == m.sito: continue
		for b in basi_sito(s, sid):
			if int(b.g) == k:
				opzioni.append({"testo": Dati.sito(s.era, sid).nome, "ia": 1.0 + randf(), "sito": sid, "team": tj}); break
	chiedi(s, k, "razzia", "Razzia: dove ricollochi il team?", opzioni)

static func _ha_anomalia(s: Dictionary, sid: String) -> bool:
	if not s.siti.has(sid): return false
	for k in s.siti[sid].t:
		if k >= 0 and Dati.tessere[k].nome == "Anomalia": return true
	return false

static func fai_progresso(s: Dictionary, g: int, m: Dictionary) -> void:
	var p: Dictionary = s.giocatori[g]
	if m.has("offerta"):
		s.offerte[int(m.offerta)] = ""
	else:
		p.mano.erase(m.carta)
	var vecchia: String = p.infra[m.casella]
	if vecchia != "":
		if Dati.carte[vecchia].era == s.era: p.mano.append(vecchia)
	p.infra[m.casella] = m.carta
	s.eventi.append({"e": "infra", "g": g, "casella": m.casella, "carta": m.carta})
	diario(s, "%s fa Progresso: %s diventa Infra." % [p.nome, Dati.carte[m.carta].titolo], g)

## Progresso facoltativo dato da una regola (Prefabbricati, Rover veloci, Capi progetto).
static func _chiedi_progresso(s: Dictionary, g: int, titolo: String, escludi: String = "") -> void:
	var p: Dictionary = s.giocatori[g]
	var opz: Array = []
	for m in mosse_progresso(s, g, vr(s, g, "infra_offerte"), escludi):
		var vuota: bool = p.infra[m.casella] == ""
		var v := 1.6 if vuota else 0.1
		if m.casella == "1" and vuota: v = 0.8
		if p.mano.size() <= 2 and not m.has("offerta"): v -= 1.0
		opz.append({"testo": m.testo, "ia": v, "m": m})
	if opz.is_empty(): return
	opz.append({"testo": "Nessun Progresso", "ia": 0.5})
	chiedi(s, g, "progresso_extra", titolo, opz)

static func _dopo_progresso(s: Dictionary, g: int, c: Dictionary) -> void:
	if c.tipo == "avanzamento":
		for k in s.giocatori.size():
			if k != g and vr(s, k, "dissertazioni") and not (vr(s, k, "troppo_furbi") and leader(s) == k):
				diario(s, "Dissertazioni: %s avanza la Rivelazione." % nome(s, k), k)
				avanza_cubo(s, k, "riv", 1)
	else:
		if g == int(s.turno): s.t["adatt_preso"] = true
		if vr(s, g, "popolare") and int(s.giocatori[g].team_ris) > 0:
			var opz: Array = []
			var visti := {}
			for b in _mie_basi(s, g):
				if visti.has(b.sito): continue
				visti[b.sito] = true
				opz.append({"testo": "Nuovo team su %s" % Dati.sito(s.era, b.sito).nome, "ia": 1.0 + randf(), "sito": b.sito})
			if not opz.is_empty():
				opz.append({"testo": "Nessun nuovo team", "ia": 0.2})
				chiedi(s, g, "popolare", "Popolare: poni un team su una tua base?", opz)
	_paga_speculazioni(s, "progresso", c.chiave, g)

## Applica la decisione generica scelta dal giocatore.
static func _scelta_fatta(s: Dictionary, g: int, a: Dictionary, o: Dictionary) -> void:
	var p: Dictionary = s.giocatori[g]
	match a.scopo:
		"ottavo":
			s.ottavo[int(s.era) - 1] = {"cond": o.cond, "n": int(o.n), "premio": int(o.premio), "nome": o.nome}
			diario(s, "%s sceglie l'ottavo contratto: %s." % [p.nome, o.nome], g)
		"materie":
			if o.soldi: guadagna(s, g, int(o.n), "speculazione")
			else:
				for i in int(o.n): pesca(s, g)
		"razzia":
			_muovi(s, int(o.team), o.sito, true)
			diario(s, "%s ricolloca il team su %s." % [p.nome, Dati.sito(s.era, o.sito).nome], g)
		"popolare":
			if o.has("sito"):
				p.team_ris -= 1
				s.team.append({"g": g, "sito": o.sito, "pista": 0, "fermo": false})
				s.eventi.append({"e": "muovi", "team": s.team.size() - 1, "da": "", "a": o.sito})
				diario(s, "%s pone un nuovo team su %s." % [p.nome, Dati.sito(s.era, o.sito).nome], g)
		"avanguardia":
			avanza_cubo(s, g, o.quale, 1)
		"proconcorrenza":
			if o.get("si", false):
				s.t["solo_propri"] = int(o.chi)
				diario(s, "%s dichiara la Pro-concorrenza: %s usa solo le proprie Infra e basi." % [p.nome, nome(s, int(o.chi))], g)
		"passo6":
			match String(o.cosa):
				"pesca": pesca(s, g)
				"offerta":
					var c := _prendi_offerta(s, g, int(o.i))
					if c == "": pesca(s, g)
					else: diario(s, "%s prende %s dalle offerte." % [p.nome, Dati.testo_carta(c)], g)
				"specula":
					p.team_ris -= 1
					s.spec.append({"g": g, "cosa": o.spec, "chi": o.chi})
					diario(s, "%s specula: %s." % [p.nome, String(o.testo).replace("Specula ", "")], g)
		"complesso":
			if o.has("i"):
				var c2 := _prendi_offerta(s, g, int(o.i))
				if c2 == "": guadagna(s, g, 1, "Complesso militare-industriale")
				else: diario(s, "%s prende %s dalle offerte." % [p.nome, Dati.testo_carta(c2)], g)
			else: guadagna(s, g, 1, "Complesso militare-industriale")
		"sposta":
			if o.get("sito", "") != "":
				_muovi(s, int(o.team), o.sito, bool(o.get("diretto", true)))
				diario(s, "%s sposta il team su %s." % [p.nome, Dati.sito(s.era, o.sito).nome], g)
		"progresso_extra":
			if o.has("m"): fai_progresso(s, g, o.m)
		"riconversione":
			if o.has("m"): _riconverti(s, g, o.m)
		"punteggio":
			p.alt = int(o.alt); p.alt_avv = int(o.get("avv", -1))
			diario(s, "%s sceglie il profitto finale %s." % [p.nome, "alternativo del suo HQ" if int(o.alt) > 0 else "standard (colonie)"], g)
		_:
			if s.get("solo", false): Solo.scelta(s, a, o)

static func _dopo_costruzione(s: Dictionary, g: int, op: Dictionary) -> void:
	var p: Dictionary = s.giocatori[g]
	var ti: int = int(op.team)
	var sid: String = op.sito
	var opz: Array = []
	if op.get("stabilisci", false):
		if s.siti[sid].rec == ti: s.siti[sid].rec = -1
		s.team[ti].sito = ""; s.team[ti].fermo = true; s.team[ti]["fuori"] = true
		p.team_ris += 1
		s.eventi.append({"e": "muovi", "team": ti, "da": sid, "a": ""})
		diario(s, "%s si Stabilisce: il team torna al quartier generale." % p.nome, g)
	elif "spazioporto" in op.fatte and s.team[ti].sito == sid:
		var reg := Dati.regione_di(s.era, sid)
		if vr(s, g, "lancia") and s.era == 2:
			for s2 in Dati.tab(2).regioni[reg].siti:
				if s2 != sid: opz.append({"testo": "Costruisci e lancia: vai su %s" % Dati.sito(2, s2).nome, "ia": 1.0 + randf(), "sito": s2, "team": ti, "diretto": true})
		if vr(s, g, "salta") and s.era == 3:
			for st in Dati.tab(3).siti:
				if st.tipo != "stella" or st.id == sid or not vicine(s, reg, Dati.regione_di(3, st.id)): continue
				opz.append({"testo": "Costruisci e salta: vai sulla stella di %s" % st.nome, "ia": 1.0 + randf(), "sito": st.id, "team": ti, "diretto": true})
		if not opz.is_empty():
			opz.append({"testo": "Il team resta dov'è", "ia": 0.8})
			chiedi(s, g, "sposta", "Spazioporto costruito: sposti il team?", opz)
	if op.get("azione", false):
		if vr(s, g, "bonus_ric") and leader(s) != g:
			var r: Array = []
			for m in _mosse_riconversione(s, g):
				r.append({"testo": m.testo, "ia": 0.6 + randf(), "m": m})
			if not r.is_empty():
				r.append({"testo": "Nessuna riconversione", "ia": 1.0})
				chiedi(s, g, "riconversione", "Bonus di riconversione: riconverti una base?", r)
		if vr(s, g, "prefab"): _chiedi_progresso(s, g, "Prefabbricati: vuoi fare Progresso?")

static func _chiedi_grand_tour(s: Dictionary, g: int, ti: int) -> void:
	var sid: String = s.team[ti].sito
	if sid == "" or not s.siti.has(sid): return
	var reg := Dati.regione_di(s.era, sid)
	var opz: Array = []
	for s2 in Dati.tab(s.era).regioni[reg].siti:
		if s2 == sid or not team_in(s, s2).is_empty() or not basi_sito(s, s2).is_empty(): continue
		if Dati.sito(s.era, s2).tipo in ["casa", "oltre", "orione"]: continue
		opz.append({"testo": "Grand Tour: vai su %s" % Dati.sito(s.era, s2).nome, "ia": 0.5 + 0.4 * Motore._caselle_esplorabili(s, s2).size(), "sito": s2, "team": ti, "diretto": true})
	if opz.is_empty(): return
	opz.append({"testo": "Il team resta dov'è", "ia": 0.9})
	chiedi(s, g, "sposta", "Grand Tour: sposti l'esploratore?", opz)

# ------------------------------------------------------------------ Ventures: turno, passo 6, fine era e punteggio
static func _inizio_turno_ventures(s: Dictionary, g: int) -> void:
	var p: Dictionary = s.giocatori[g]
	var n: int = s.giocatori.size()
	for k in n:
		if k != g and vr(s, k, "proconcorrenza") and leader(s) == g:
			chiedi(s, k, "proconcorrenza", "Pro-concorrenza: %s è il Leader. Lo limiti alle sue Infra e basi?" % nome(s, g),
				[{"testo": "Sì, dichiaro la Pro-concorrenza", "ia": 1.0, "si": true, "chi": g}, {"testo": "No", "ia": 0.2}])
	if int(p.get("primo", 0)) == int(s.era): return
	p.primo = int(s.era)
	if vr(s, g, "avanguardia"):
		var vg := 1.0 + (0.8 if s.era == 1 else 0.0) + (1.5 if int(p.gen) % 3 == 2 and s.era >= 2 else 0.0)
		var vrv := 0.6 + (1.5 if int(p.riv) % 3 == 2 and s.era >= 2 else 0.0)
		chiedi(s, g, "avanguardia", "Avanguardia: quale cubo avanzi di uno spazio?",
			[{"testo": "Genetica", "ia": vg, "quale": "gen"}, {"testo": "Rivelazione", "ia": vrv, "quale": "riv"}])
	if vr(s, g, "editing"):
		diario(s, "Editing genetico: %s avanza la Genetica." % p.nome, g)
		avanza_cubo(s, g, "gen", 1)
	if vr(s, g, "eta_oro"):
		diario(s, "Età dell'oro: %s avanza la Rivelazione." % p.nome, g)
		avanza_cubo(s, g, "riv", 1)
	if vr(s, g, "segreti"):
		s.coda.push_front({"op": "progresso", "g": g, "tipo": "qualsiasi"})

static func _passo6(s: Dictionary, g: int) -> void:
	var d := hq_dati(s, g)
	var p: Dictionary = s.giocatori[g]
	var poche: bool = p.mano.size() <= int(d.get("soglia_pesca", 4))
	var modo: String = String(d.get("passo6", "normale"))
	var opz: Array = []
	if modo == "speculazione":
		for o in _opzioni_speculazione(s, g):
			opz.append({"testo": o.testo, "ia": o.ia, "cosa": "specula", "spec": o.cosa, "chi": o.chi})
		if poche and not s.mazzo.is_empty(): opz.append({"testo": "Pesca una carta", "ia": 2.0 if p.mano.size() <= 3 else 1.0, "cosa": "pesca"})
		if opz.is_empty(): return
		opz.append({"testo": "Niente", "ia": 0.3, "cosa": "niente"})
		chiedi(s, g, "passo6", "Passo 6: speculi o peschi?", opz)
		return
	if not poche: return
	if modo == "normale":
		pesca(s, g); return
	for i in 4:
		var id: String = s.offerte[i]
		if id == "": continue
		var c: Dictionary = Dati.carte[id]
		var ok := modo == "offerta"
		if modo == "iniziale": ok = c.iniziale
		for o in c.opzioni:
			if (modo == "costruzione" and o.tipo == "costruzione") or (modo == "genetica" and o.tipo == "genetica"): ok = true
		if ok: opz.append({"testo": "Prendi %s" % Dati.testo_carta(id), "ia": 1.8 + randf() * 0.8, "cosa": "offerta", "i": i})
	if modo == "iniziale":
		if opz.is_empty(): pesca(s, g)
		else: chiedi(s, g, "passo6", "Passo 6: prendi una carta Iniziale dalle offerte", opz)
		return
	if not s.mazzo.is_empty(): opz.append({"testo": "Pesca dal mazzo", "ia": 2.2, "cosa": "pesca"})
	chiedi(s, g, "passo6", "Passo 6: prendi una carta dalle offerte o pesca", opz)

## Profitto finale alternativo dell'HQ h per il giocatore g (stato attuale).
static func alt_valore(s: Dictionary, g: int, h: int) -> int:
	var p: Dictionary = s.giocatori[g]
	var n: int = s.giocatori.size()
	var tb: Dictionary = Dati.tab(3)
	var basi := _mie_basi(s, g) if s.era == 3 else []
	var reg_basi := {}
	for b in basi: reg_basi[b.reg] = true
	var reg_team := {}
	for t in s.team:
		if int(t.g) == g and t.sito != "" and not t.get("fuori", false) and tb.regione_di.has(t.sito): reg_team[tb.regione_di[t.sito]] = true
	var mie_col := colonie_di(s, g)
	match h:
		1: return p.prog.size()
		3:
			var v := 0
			var visti := {}
			for b in basi:
				if b.tipo == "spazioporto" and not visti.has(b.reg):
					visti[b.reg] = true
					v += 2 + (2 if s.colonie.has(b.reg) else 0)
			return v
		4:
			var tipi := {}
			for b in basi: tipi[b.tipo] = true
			return tipi.size() + (4 if tipi.size() >= 9 else 0)
		5:
			var r5 := reg_basi.duplicate(); r5.merge(reg_team)
			r5.erase("sol")
			return 2 * r5.size()
		6:
			var bl := 0
			for b in basi:
				if b.tipo == "biolab": bl += 1
			return conta_prog(s, g, "adattamento") + bl
		7:
			var rc := 0
			for b in basi:
				if b.tipo == "ricerca": rc += 1
			return conta_prog(s, g, "avanzamento") + rc
		8:
			var v8: int = mie_col.size()
			for t in s.team:
				if int(t.g) != g or t.sito == "" or t.get("fuori", false) or not tb.regione_di.has(t.sito): continue
				var r: String = tb.regione_di[t.sito]
				if s.colonie.has(r) and int(s.colonie[r].g) != g: v8 += 3
			return v8
		9: return s.colonie.size() * (2 if n == 2 else 1)
		11: return mie_col.size() + 3 * regioni_protette(s, g)
		12:
			var ch := {}
			for id in s.prog_disp:
				if Dati.progresso[id].tipo == "adattamento": ch[Dati.progresso[id].chiave] = true
			return ch.size() + s.colonie.size()
		13:
			var v13 := 0
			for r in reg_basi:
				v13 += 2 + (1 if s.colonie.has(r) else 0)
			return v13
		14:
			var v14 := 0
			for r in mie_col:
				if tb.regioni[r].get("multi", false) or _ha_anomalia(s, r): v14 += 4
			return v14
	return 0

static func bonus_colonie(s: Dictionary, g: int) -> int:
	return [-1, 1, 4, 8, 13][mini(colonie_di(s, g).size(), 4)]

## SpaceCorp: la carta Punteggio piu' conveniente fra la propria standard e quelle degli altri (non Nova Capital).
static func _miglior_copia(s: Dictionary, g: int) -> Array:
	var best := bonus_colonie(s, g); var chi := -1
	for k in s.giocatori.size():
		var h: int = int(s.giocatori[k].hq)
		if k == g or h == 10 or h <= 0: continue
		var v := alt_valore(s, g, h)
		if v > best: best = v; chi = k
	return [best, chi]

static func _scelte_punteggio(s: Dictionary, da: int) -> Array:
	var ops: Array = []
	var n: int = s.giocatori.size()
	for d in n:
		var g: int = (da + d) % n
		var p: Dictionary = s.giocatori[g]
		var h: int = int(p.hq)
		var std := bonus_colonie(s, g)
		var opz: Array = [{"testo": "Profitto standard per le colonie (ora %+dŦ)" % std, "ia": float(std) + 2.5, "alt": 0}]
		if h == 10:
			for k in n:
				if k == g: continue
				var stima: int = maxi(bonus_colonie(s, k), alt_valore(s, k, int(s.giocatori[k].hq)) if int(s.giocatori[k].hq) not in [2, 10] else 0)
				opz.append({"testo": "Nova Capital: quanto ottiene %s con l'adeguamento finale (ora circa %+dŦ)" % [nome(s, k), stima], "ia": float(stima) + 2.0 + 0.1 * k, "alt": 1, "avv": k})
		elif h == 2:
			opz.append({"testo": "SpaceCorp: alla fine copi la carta Punteggio più conveniente (ora %+dŦ)" % int(_miglior_copia(s, g)[0]), "ia": float(_miglior_copia(s, g)[0]) + 2.6, "alt": 1})
		else:
			var v := alt_valore(s, g, h)
			opz.append({"testo": "%s (ora %+dŦ)" % [String(Dati.hq[h].punteggio_alt), v], "ia": float(v) + 2.0, "alt": 1})
		ops.append({"op": "scelta", "g": g, "scopo": "punteggio", "titolo": "Profitto finale: standard o alternativo?", "opzioni": opz})
	return ops
