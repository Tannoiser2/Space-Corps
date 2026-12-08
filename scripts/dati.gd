class_name Dati
extends RefCounted
## Dati di gioco di Space Corps, letti dai file JSON della cartella dati/.

static var carte: Dictionary = {}        # id -> carta
static var tessere: Dictionary = {}      # indice -> tipo di tessera
static var pile: Dictionary = {}         # "era:pila" -> elenco di indici
static var progresso: Dictionary = {}    # id -> carta progresso
static var colonie: Dictionary = {}      # nome -> colonia
static var tabelloni: Dictionary = {}    # "1".."3"
static var contratti: Dictionary = {}
static var hq: Dictionary = {}           # id -> plancia Ventures
static var contratti8: Dictionary = {}
static var competizione: Dictionary = {}  # id carta -> azione della Competizione (solitario)
static var _pronto := false

const BASI := ["attrazione", "biolab", "sfruttamento", "industriale", "raffineria", "ricerca", "sicurezza", "scudi", "spazioporto"]
const BASI_NUM := {"attrazione": 2, "biolab": 3, "sfruttamento": 1, "industriale": 4, "raffineria": 4, "ricerca": 3, "sicurezza": 3, "scudi": 3, "spazioporto": 4}
const BASI_NOME := {"attrazione": "Attrazione", "biolab": "Bio Lab", "sfruttamento": "Sfruttamento", "industriale": "Industriale",
	"raffineria": "Raffineria", "ricerca": "Ricerca", "sicurezza": "Sicurezza", "scudi": "Fabbrica di Scudi", "spazioporto": "Spazioporto", "casa": "Base"}
const ERE_NOME := ["", "Marinai", "Cercatori di Pianeti", "Viaggiatori delle Stelle"]
const AZIONI_NOME := {"ricerca": "Ricerca", "movimento": "Movimento", "esplorazione": "Esplorazione", "costruzione": "Costruzione",
	"produzione": "Produzione", "genetica": "Genetica", "rivelazione": "Rivelazione", "progresso": "Progresso", "speciale": "Speciale", "colonizza": "Colonizzare"}
const COLORI := [Color(0.62, 0.36, 0.78), Color(0.93, 0.83, 0.22), Color(0.2, 0.72, 0.36), Color(0.2, 0.62, 0.95)]
const COLORI_NOME := ["Viola", "Giallo", "Verde", "Azzurro"]

static func _leggi(nome: String) -> Variant:
	var f := FileAccess.open("res://dati/%s.json" % nome, FileAccess.READ)
	if f == null:
		push_error("Manca il file dati/%s.json" % nome)
		return null
	return JSON.parse_string(f.get_as_text())

static func carica() -> void:
	if _pronto:
		return
	_pronto = true
	for c in _leggi("carte"):
		c["era"] = int(c["era"])
		for o in c["opzioni"]:
			o["valore"] = int(o["valore"])
		carte[c["id"]] = c
	var t: Dictionary = _leggi("tessere")
	for k in t["tipi"]:
		var x: Dictionary = t["tipi"][k]
		for campo in ["premio", "base", "gen", "riv", "col", "img"]:
			x[campo] = int(x[campo])
		x["P"] = -1 if x["P"] == null else int(x["P"])
		tessere[int(k)] = x
	for k in t["pile"]:
		var l: Array = []
		for v in t["pile"][k]:
			l.append(int(v))
		pile[k] = l
	for c in _leggi("progresso"):
		c["era"] = int(c["era"]); c["premio"] = int(c["premio"]); c["img"] = int(c["img"])
		progresso[c["id"]] = c
	for c in _leggi("colonie"):
		c["valore"] = int(c["valore"])
		var g: Array = []
		for v in c["giocatori"]:
			g.append(int(v))
		c["giocatori"] = g
		colonie[c["nome"]] = c
	tabelloni = _leggi("tabelloni")
	for e in tabelloni:
		var tb: Dictionary = tabelloni[e]
		var per_id := {}
		for st in tb["siti"]:
			for campo in ["e", "b", "gravita", "solo"]:
				st[campo] = int(st[campo])
			per_id[st["id"]] = st
		tb["sito"] = per_id
		var reg_di := {}
		for r in tb["regioni"]:
			for sid in tb["regioni"][r]["siti"]:
				reg_di[sid] = r
		tb["regione_di"] = reg_di
		var vicini := {}
		for r in tb["regioni"]:
			vicini[r] = []
		for c in tb["confini"]:
			vicini[c[0]].append([c[1], int(c[2])])
			vicini[c[1]].append([c[0], int(c[2])])
		tb["vicini"] = vicini
	contratti = _leggi("contratti")
	var v: Dictionary = _leggi("ventures")
	for h in v["hq"]:
		hq[int(h["id"])] = h
	contratti8 = v["contratti8"]
	competizione = _leggi("competizione")

static func tab(era: int) -> Dictionary:
	return tabelloni[str(era)]

static func sito(era: int, id: String) -> Dictionary:
	return tabelloni[str(era)]["sito"][id]

static func regione_di(era: int, id: String) -> String:
	return tabelloni[str(era)]["regione_di"][id]

static func casa(era: int) -> String:
	return ["", "terra", "interno", "sol"][era]

## Testo breve di una carta azione, per diario e telefono.
static func testo_carta(id: String) -> String:
	var c: Dictionary = carte[id]
	if c.get("tempo", false):
		return "Tempo"
	var parti: Array = []
	for o in c["opzioni"]:
		parti.append(testo_opzione(o))
	if c["vantaggio"] != "":
		parti.append("Vantaggio")
	if c["speciale"] != "":
		parti.append("Speciale")
	return "%s (%s)" % [c["titolo"], " / ".join(parti)]

static func testo_opzione(o: Dictionary) -> String:
	return "%s %s%d%s" % [AZIONI_NOME[o["tipo"]], "x" if o["moltiplica"] else "", o["valore"], " schermato" if o["schermato"] else ""]
