class_name IA
extends RefCounted
## Avversario artificiale: valuta ogni mossa lecita con criteri di buon senso
## (rendimento della mossa meno il costo delle carte spese) e sceglie la migliore.

static func scegli(s: Dictionary, ms: Array) -> Dictionary:
	if ms.size() == 1:
		return ms[0]
	var a: Dictionary = s.attesa
	var g: int = a.g
	var livello: int = s.giocatori[g].get("livello", 2)
	var rumore: float = [2.5, 1.0, 0.3][clampi(livello - 1, 0, 2)]
	var meglio: Dictionary = ms[0]; var best := -1e9
	for m in ms:
		var v := _valuta(s, g, a, m) + randf() * rumore
		if v > best:
			best = v; meglio = m
	return meglio

static func _valuta(s: Dictionary, g: int, a: Dictionary, m: Dictionary) -> float:
	match a.tipo:
		"azione": return _azione(s, g, m)
		"ricerca", "offerta":
			if int(m.da) >= 0: return valore_carta(s, g, s.offerte[int(m.da)])
			if int(m.da) == -1: return 2.2
			if int(m.da) == -3: return 2.6
			return 0.0
		"tipo_base": return _tipo_base(s, g, a, m)
		"progresso":
			var ordine := ["rete", "massa", "efficienza", "salto", "quantistica", "materia", "tolleranza", "radiazioni", "ibridi", "figli", "campi", "trasmettitore", "empatia", "focus", "socio", "trasferimento"]
			if m.id == "": return 13.0
			var c: Dictionary = Dati.progresso[m.id]
			return 20.0 - ordine.find(c.chiave) + c.premio * 2.0
		"trasporto":
			if int(m.team) < 0: return 0.5
			var qui := _valore_sito(s, g, s.team[int(m.team)].sito, int(m.team))
			return _valore_sito(s, g, m.a, int(m.team)) - qui - 1.0
		"secondo":
			if m.get("salta", false): return 0.1
			if m.azione == "movimento": return _valore_sito(s, g, m.a, int(m.team)) - _valore_sito(s, g, s.team[int(m.team)].sito, int(m.team)) - int(m.get("penale", 0))
			return 3.0
		"eredita":
			if m.sito == "": return 0.0
			for f in a.opzioni:
				if f.sito == m.sito and int(f.i) == int(m.i): return float(f.v)
			return 1.0
		"vantaggio": return _vantaggio(s, g, a, m)
		"scarta_infra":
			var id: String = s.giocatori[g].infra[m.casella]
			return -_valore_infra(id)
		"sito":
			var st: Dictionary = Dati.sito(s.era, m.sito)
			return 3.0 + st.caselle.size() - st.e * 0.1 - Motore.basi_sito(s, m.sito).size() * 2.0
		"team":
			return 1.0 if s.team[int(m.team)].sito == "sol" else 0.0
		"scelta": return float(m.get("ia", 0.0))
	return 0.0

## Quanto vale per il giocatore avere un team in questo sito (cose da fare).
static func _valore_sito(s: Dictionary, g: int, sid: String, team_i: int = -1) -> float:
	var st: Dictionary = Dati.sito(s.era, sid)
	if st.tipo == "casa": return 0.0
	if st.tipo == "oltre":
		if s.era < s.era_finale and not s.oltre_disp.is_empty(): return 3.2 if s.fatti_era >= 3 or s.mazzo.size() < 12 else 1.2
		return -5.0
	if st.tipo == "orione": return 3.5 if s.orione == 0 else 0.8
	var v := 0.0
	var basi := Motore.basi_sito(s, sid)
	if not basi.is_empty():
		return -0.5
	var esplorabili := Motore._caselle_esplorabili(s, sid).size()
	if esplorabili > 0:
		v = 3.0 + 1.3 * (esplorabili - 1)
	elif st.caselle.is_empty():
		v = 2.6 if st.tipo == "lagrange" else 0.0
	elif Motore._costruibile(s, g, sid):
		v = 3.6
		var rec: int = s.siti[sid].rec
		if rec >= 0 and s.team[rec].g != g: v -= 1.6
		for k in s.siti[sid].t:
			if k >= 0: v += 0.5 * maxi(0, Dati.tessere[k].P) + 0.7 * Dati.tessere[k].col
	v -= st.b * 0.12
	for ti in Motore.team_in(s, sid):
		if ti == team_i: continue
		if s.team[ti].g == g: v *= 0.15
		else: v -= 0.8
	return v

static func _azione(s: Dictionary, g: int, m: Dictionary) -> float:
	var p: Dictionary = s.giocatori[g]
	var costo: float = float(m.get("costo", 0.0)) * 0.45 + 0.8 * (int(m.get("spesa", 0)) + int(m.get("penale", 0)))
	var mano: int = p.mano.size()
	match m.t:
		"passa":
			if not s.mazzo_vuoto: return -0.2
			return 1.4 + 0.35 * float(s.turni - int(s.get("vuoto_da", s.turni))) / s.giocatori.size()
		"ricerca":
			var k := 1.4 if mano <= 3 else (1.0 if mano <= 5 else 0.45)
			return float(m.valore) * k - costo * 1.4
		"genetica", "rivelazione":
			var v := float(m.valore) * 1.25
			if m.t == "genetica" and s.era == 1 and int(s.contr[4]) == 0 and p.gen < 2: v += 1.5
			if s.era >= 2:
				var cubo: int = p.gen if m.t == "genetica" else p.riv
				if (cubo % 3) + int(m.valore) >= 3: v += 3.0
			return v - costo
		"produzione":
			var v2 := float(m.guadagno) * 1.15
			if s.era == 1 and int(s.contr[0]) == 0: v2 += 2.5
			return v2 - costo
		"movimento":
			var ti: int = int(m.team)
			var qui := _valore_sito(s, g, s.team[ti].sito, ti)
			var la := _valore_sito(s, g, m.a, ti)
			if s.era == 3: la *= 0.85
			if m.get("migra", false):
				var fine_vicina: bool = s.fatti_era >= 4 or s.mazzo.size() < 10
				costo = 2.0 + (1.5 if fine_vicina else 0.0) + (1.0 if m.base_tipo in ["attrazione", "raffineria"] else 0.0)
			return la - maxf(0.0, qui) * 1.1 - costo - 0.6
		"esplorazione":
			var n := Motore._caselle_esplorabili(s, m.sito).size()
			return 3.3 + 1.5 * (n - 1) - costo
		"costruzione":
			var v3 := 4.2
			for k2 in s.siti[m.sito].t:
				if k2 >= 0: v3 += 0.6 * maxi(0, Dati.tessere[k2].P) + 0.8 * Dati.tessere[k2].col + 0.4
			var rec: int = s.siti[m.sito].rec
			if rec >= 0 and s.team[rec].g != g: v3 -= 1.6
			if m.get("stabilisci", false): v3 -= 1.6 + (1.0 if s.era == 3 else 0.0)
			return v3 - costo
		"riconverti":
			var v6 := _tipo_base(s, g, {"sito": m.sito, "i": m.i}, {"tipo": m.tipo}) - _tipo_base(s, g, {"sito": m.sito, "i": m.i}, {"tipo": m.da})
			return v6 - 0.8
		"razzia":
			var k: int = int(s.team[int(m.team)].g)
			return 1.2 + (1.0 if k == Motore.leader(s) else 0.0) + _valore_sito(s, k, m.sito, int(m.team)) * 0.4
		"progresso":
			var c: Dictionary = Dati.carte[m.carta]
			var attuale: String = p.infra[m.casella]
			var nuovo := _valore_infra(m.carta)
			var v4 := 0.0
			if attuale == "":
				v4 = 0.9 + nuovo
				if m.casella == "1": v4 -= 0.9
				if int(s.contr[5]) < s.era and (s.era == 1 or not c.iniziale): v4 += 1.2
			else:
				v4 = (nuovo - _valore_infra(attuale)) * (1.0 if Dati.carte[attuale].era < s.era else 0.6)
				if s.era >= 2 and Dati.carte[attuale].era < s.era and int(s.contr[5]) < s.era and not c.iniziale: v4 += 1.0
			if mano <= 2: v4 -= 1.0
			return v4 - 0.9 * int(p.get("ripeti", 0)) - (0.9 if p.get("ult", "") == "progresso" else 0.0)
		"speciale":
			match Dati.carte[m.carta].speciale:
				"brevetto": return 2.0
				"sonda": return 2.3
				"prototipo": return _valore_sito(s, g, m.sito, int(m.team)) + 0.5
		"colonizza":
			var col: Dictionary = Dati.colonie[m.colonia]
			var v5: float = 7.0 + 0.5 * col.valore
			if col.effetto == "nessuno": v5 -= 1.0
			return v5 - costo
	return 0.0

static func _valore_infra(id: String) -> float:
	if id == "": return 0.0
	var v := 0.0
	for o in Dati.carte[id].opzioni:
		var x: float = float(o.valore) * (2.2 if o.moltiplica else 0.55)
		if o.schermato: x += 0.4
		v = maxf(v, x)
	return v

## Quanto conviene avere in mano questa carta.
static func valore_carta(s: Dictionary, g: int, id: String) -> float:
	if id == "": return 0.0
	var c: Dictionary = Dati.carte[id]
	if c.get("tempo", false): return 3.5
	var v := 1.0
	for o in c.opzioni:
		var peso: float = {"movimento": 0.45, "esplorazione": 0.6, "costruzione": 0.55, "produzione": 0.8, "ricerca": 0.3, "genetica": 0.9, "rivelazione": 1.0}[o.tipo]
		v += peso * (float(o.valore) * (2.0 if o.moltiplica else 1.0))
	if c.vantaggio != "": v += 1.0
	if c.speciale != "": v += 1.2
	if c.infra: v += 0.6
	return v

static func _tipo_base(s: Dictionary, g: int, a: Dictionary, m: Dictionary) -> float:
	if m.tipo == "": return 0.3
	var sid: String = a.sito
	var i: int = int(a.i)
	var k: int = s.siti[sid].t[i]
	var t: Dictionary = Dati.tessere[k] if k >= 0 else {}
	var P: int = maxi(0, t.get("P", 0))
	var haP: bool = not t.is_empty() and t.P >= 0
	var reg := Dati.regione_di(s.era, sid)
	var fine_vicina: bool = s.fatti_era >= 4 or s.mazzo.size() < 10
	match m.tipo:
		"raffineria": return (2.0 + P * 1.4) if not fine_vicina else 1.0 + P * 0.5
		"sfruttamento": return (P + (t.get("col", 0) if s.era == 3 else 0)) * (1.6 if fine_vicina else 0.9)
		"attrazione": return 3.0 if not fine_vicina else 1.2
		"biolab": return 3.2
		"ricerca": return 2.4
		"spazioporto": return 2.8 if s.era == 1 else 1.6
		"industriale": return 2.2 if s.era == 3 else 1.5
		"scudi": return 2.6 if Motore.radiazioni(s, reg) and Motore._chi_ha_base_regione(s, reg, g, "scudi") != g else 0.6
		"sicurezza":
			var avv := 0
			for b in Motore.basi_regione(s, reg):
				if b.g != g: avv += 1
			if not t.is_empty() and t.speciale in ["pirati", "fobi"]: return 9.0
			return 0.8 + avv * 1.2
	return 1.0

static func _vantaggio(s: Dictionary, g: int, a: Dictionary, m: Dictionary) -> float:
	if not m.si: return 1.0
	if s.get("solo", false): return 2.0
	var p: Dictionary = s.giocatori[g]
	match Dati.carte[a.carta].vantaggio:
		"intercettazione": return 2.0 if p.mano.size() >= 4 else 0.0
		"piratare", "fuga", "trattative": return 3.0
		"mercato21", "mercato32": return 3.0
		"rubare": return 0.6 + s.t.giocate.size() * 0.8
		"diversione": return float(a.dati.guadagno) * 0.5
		"competitori": return 0.0
		"recupero_nome":
			var n := 0
			for id in s.offerte:
				if id == "": continue
				for o in Dati.carte[id].opzioni:
					if o.tipo == m.azione: n += 1; break
			return float(n) - 0.9
		"sabotaggio":
			if g == s.turno: return 0.0
			var caldo := {"colonizza": 1.6 if s.era == 3 else 0.0, "produzione": 1.1, "costruzione": 1.2}
			return float(caldo.get(m.azione, 0.0)) if s.fatti_era >= 3 else 0.0
		"microbi":
			var mio := 0; var loro := 0
			for sid in s.siti:
				for i in s.siti[sid].t.size():
					var k: int = s.siti[sid].t[i]
					if k >= 0 and "v" in Dati.tessere[k].icone:
						for b in s.siti[sid].b[i]:
							if b.g == g: mio += 1
							else: loro += 1
			return float(loro - mio * 2) + 0.2
		"incompatibile":
			var mio2 := 0; var loro2 := 0
			for k2 in s.giocatori.size():
				for slot in s.giocatori[k2].infra:
					var idc: String = s.giocatori[k2].infra[slot]
					if idc != "" and Dati.carte[idc].era < s.era:
						if k2 == g: mio2 += 1
						else: loro2 += 1
			return float(loro2) - mio2 * 1.5
	return 0.0
