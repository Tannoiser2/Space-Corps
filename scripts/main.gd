extends Control
## Space Corps: menu, schermata di gioco, scelte del giocatore, stanza online con telefoni.

var S: Dictionary = {}                 # stato della partita
var posti: Array = []                  # per ogni giocatore: "locale", "ia" oppure uid remoto
var tavolo: Tavolo
var rete: Rete
var strato: Control                    # interfaccia di gioco
var sopra: Control                     # finestre sopra tutto
var modo := "menu"                     # menu, gioco
var ospito := false                    # sono io a tenere la partita (sempre vero in locale)
var ospite := false                    # sono entrato nella stanza di un altro
var tv := false                        # questo schermo fa solo da tavolo
var mio_uid := ""
var n_stato := 0
var sel: Array = []                    # carte selezionate in mano
var sel_tempo := "x2"
var sel_hq := -1
var team_sel := -1
var sito_sel := ""
var in_attesa: Dictionary = {}         # mossa da confermare
var vista_g := 0                       # giocatore di cui si vede la mano
var carte_a_lato := false
var due_d := false
var ia_timer := 0.0
var opz := {"n": 3, "tipi": ["locale", "ia", "ia", "ia"], "livelli": [2, 2, 2, 2], "era_finale": 3, "nomi": ["", "", "", ""], "ventures": false, "hq": [0, 0, 0, 0], "solo_v": false}
var stanza_posti: Array = []           # chi e' entrato nella stanza: {uid, nome}
var _barra_stato: Label
var _pan_sin: VBoxContainer
var _pan_des: VBoxContainer
var _azioni: HFlowContainer
var _mano: Control
var _zoom: TextureRect
var _avviso: Label
var _avviso_t := 0.0
var _basso: Control
var _titolo_scelta: Label
var _ultimo_diario := 0

const L_SIN := 300.0
const L_DES := 340.0
const A_ALTO := 58.0
const A_MANO := 262.0

func _ready() -> void:
	Dati.carica()
	theme = UI.tema()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	tavolo = Tavolo.new()
	add_child(tavolo)
	tavolo.sito_toccato.connect(_sito_toccato)
	rete = Rete.new()
	add_child(rete)
	rete.evento.connect(_evento_rete)
	strato = Control.new(); strato.set_anchors_preset(Control.PRESET_FULL_RECT); strato.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strato)
	sopra = Control.new(); sopra.set_anchors_preset(Control.PRESET_FULL_RECT); sopra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sopra)
	get_viewport().size_changed.connect(_ridimensiona)
	var pref := rete.carica("spacecorps_pref")
	if pref != "":
		var p = JSON.parse_string(pref)
		if p is Dictionary:
			carte_a_lato = bool(p.get("lato", false)); due_d = bool(p.get("2d", false))
	var par := rete.parametri()
	_menu()
	if par.has("s"):
		_entra_stanza(String(par.s))

func _ridimensiona() -> void:
	if modo == "gioco":
		_costruisci_gioco()
		_aggiorna()

func larghezza() -> float:
	return get_viewport().get_visible_rect().size.x

func altezza() -> float:
	return get_viewport().get_visible_rect().size.y

func _unhandled_input(e: InputEvent) -> void:
	if modo == "gioco":
		tavolo.ingresso(e)

func _process(d: float) -> void:
	if _avviso != null and is_instance_valid(_avviso) and _avviso_t > 0.0:
		_avviso_t -= d
		_avviso.modulate.a = clampf(_avviso_t, 0.0, 1.0)
	if modo != "gioco" or S.is_empty() or S.finita or ospite:
		return
	if S.attesa != null and posti[int(S.attesa.g)] == "ia":
		ia_timer -= d
		if ia_timer <= 0.0:
			var ms := Motore.mosse(S)
			if not ms.is_empty():
				_esegui(IA.scegli(S, ms))

# ------------------------------------------------------------------ menu
func _sfondo_menu() -> void:
	var bg := TextureRect.new()
	bg.texture = UI.img("res://assets/img/tabellone_3.jpg")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.modulate = Color(0.32, 0.36, 0.5)
	sopra.add_child(bg)

func _menu() -> void:
	modo = "menu"
	tavolo.visible = false
	UI.svuota(strato); UI.svuota(sopra)
	_sfondo_menu()
	var centro := CenterContainer.new(); centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	sopra.add_child(centro)
	var col := UI.colonna(14)
	centro.add_child(col)
	var t := UI.testo("SPACE CORPS", 92, UI.ROSSO, true)
	t.add_theme_color_override("font_outline_color", Color(1, 1, 1)); t.add_theme_constant_override("outline_size", 6)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	var st := UI.testo("2025 - 2300 d.C.   Marinai, Cercatori di Pianeti, Viaggiatori delle Stelle", 24, UI.GHIACCIO, true)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(st)
	var pan := UI.pannello()
	pan.custom_minimum_size = Vector2(1000, 0)
	col.add_child(pan)
	var v := UI.colonna(12)
	pan.add_child(v)
	var r1 := UI.riga(10)
	r1.add_child(_etichetta("Giocatori", 200))
	for n in [1, 2, 3, 4]:
		var b := UI.bottone("1: solitario" if n == 1 else str(n), func(): opz.n = n; _menu(), 170 if n == 1 else 80, 24, UI.ORO if opz.n == n else UI.BORDO)
		r1.add_child(b)
	v.add_child(r1)
	for i in int(opz.n):
		var r := UI.riga(10)
		r.add_child(UI.disco(Dati.COLORI[i], 30))
		r.add_child(_etichetta(Dati.COLORI_NOME[i], 160))
		for tipo in ["locale", "ia"]:
			var nome_t: String = "Giocatore" if tipo == "locale" else "IA"
			r.add_child(UI.bottone(nome_t, func(): opz.tipi[i] = tipo; _menu(), 170, 22, UI.ORO if opz.tipi[i] == tipo else UI.BORDO))
		if opz.tipi[i] == "ia":
			r.add_child(UI.spazio(20, 0))
			for liv in [1, 2, 3]:
				r.add_child(UI.bottone(["Facile", "Media", "Esperta"][liv - 1], func(): opz.livelli[i] = liv; _menu(), 130, 20, UI.GHIACCIO if opz.livelli[i] == liv else UI.BORDO))
		v.add_child(r)
	var rv := UI.riga(10)
	rv.add_child(_etichetta("Espansione", 200))
	rv.add_child(UI.bottone("Gioco base", func(): opz.ventures = false; _menu(), 250, 20, UI.ORO if not opz.ventures else UI.BORDO))
	rv.add_child(UI.bottone("Ventures: quartier generali", func(): opz.ventures = true; _menu(), 340, 20, UI.ORO if opz.ventures else UI.BORDO))
	if int(opz.n) > 1: v.add_child(rv)
	else:
		v.add_child(UI.paragrafo("Solitario ufficiale: giochi contro la Competizione, guidata dal mazzo dell'era successiva.", 900, 18, UI.GRIGIO))
		var rs := UI.riga(10)
		rs.add_child(_etichetta("Azioni Sito", 200))
		rs.add_child(UI.bottone("Regole base", func(): opz.solo_v = false; _menu(), 250, 20, UI.ORO if not opz.solo_v else UI.BORDO))
		rs.add_child(UI.bottone("Aggiornate di Ventures (più dure)", func(): opz.solo_v = true; _menu(), 360, 20, UI.ORO if opz.solo_v else UI.BORDO))
		v.add_child(rs)
	if opz.ventures and int(opz.n) > 1:
		var rh := HFlowContainer.new()
		rh.add_theme_constant_override("h_separation", 10); rh.add_theme_constant_override("v_separation", 8)
		rh.custom_minimum_size.x = 960
		for i in int(opz.n):
			var cella := UI.riga(4)
			cella.add_child(UI.disco(Dati.COLORI[i], 22))
			var h: int = int(opz.hq[i])
			if h > 0 and not Motore.contiene(Dati.hq[h].giocatori, int(opz.n)): h = 0; opz.hq[i] = 0
			cella.add_child(UI.bottone(Dati.hq[h].nome if h > 0 else "HQ casuale", func(): _cambia_hq(i), 230, 18, UI.GHIACCIO.darkened(0.45) if h > 0 else UI.BORDO))
			if h > 0: cella.add_child(UI.bottone("Leggi", func(): _mostra_hq(h), 90, 16))
			rh.add_child(cella)
		v.add_child(rh)
	var r3 := UI.riga(10)
	r3.add_child(_etichetta("Durata", 200))
	for e in [3, 2, 1]:
		var nomi := {3: "Tutte e tre le ere", 2: "Fino a Cercatori di Pianeti", 1: "Solo Marinai"}
		r3.add_child(UI.bottone(nomi[e], func(): opz.era_finale = e; _menu(), 250, 20, UI.ORO if opz.era_finale == e else UI.BORDO))
	v.add_child(r3)
	var r4 := UI.riga(14)
	r4.alignment = BoxContainer.ALIGNMENT_CENTER
	r4.add_child(UI.bottone("Nuova partita", _nuova, 260, 28, UI.VERDE))
	if rete.carica("spacecorps_partita") != "":
		r4.add_child(UI.bottone("Riprendi", _riprendi, 200, 28, UI.ORO))
	v.add_child(r4)
	var r5 := UI.riga(14)
	r5.alignment = BoxContainer.ALIGNMENT_CENTER
	r5.add_child(UI.bottone("Tavolo sulla TV con i telefoni", func(): _apri_stanza(true), 400, 22))
	r5.add_child(UI.bottone("Apri una stanza online", func(): _apri_stanza(false), 300, 22))
	r5.add_child(UI.bottone("Entra in una stanza", func(): _entra_stanza(""), 260, 22))
	v.add_child(r5)
	var nota := UI.testo("Gioco di John Butterfield, GMT Games 2018. Versione digitale per uso personale.", 16, UI.GRIGIO)
	nota.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(nota)

func _etichetta(t: String, larg: float) -> Label:
	var l := UI.grassetto(t, 22, UI.GHIACCIO)
	l.custom_minimum_size.x = larg
	return l

func _nuova() -> void:
	var gioc: Array = []
	posti = []
	for i in int(opz.n):
		var ia: bool = opz.tipi[i] == "ia"
		var nome_g: String = opz.nomi[i] if opz.nomi[i] != "" else (("IA " + Dati.COLORI_NOME[i]) if ia else Dati.COLORI_NOME[i])
		gioc.append({"nome": nome_g, "ia": ia, "livello": opz.livelli[i], "colore": i})
		posti.append(opz.tipi[i])
	var solo: bool = int(opz.n) == 1
	if solo: posti.append("ia")
	else: _assegna_hq(gioc)
	S = Motore.nuova({"giocatori": gioc, "era_finale": opz.era_finale, "seme": randi() % 1000000000, "ventures": opz.ventures and not solo, "solo": solo, "solo_v": opz.solo_v})
	ospito = true; ospite = false
	_avvia_gioco()

func _riprendi() -> void:
	var j = JSON.parse_string(rete.carica("spacecorps_partita"))
	if not (j is Dictionary) or not j.has("s"):
		return
	S = Motore.normalizza(j.s)
	posti = j.posti
	for i in posti.size():
		if not posti[i] in ["locale", "ia"]: posti[i] = "locale"
	ospito = true; ospite = false; tv = false
	_avvia_gioco()

func _salva() -> void:
	if ospite: return
	if S.finita:
		rete.salva("spacecorps_partita", "")
		return
	var j := JSON.stringify({"s": S, "posti": posti})
	rete.salva("spacecorps_partita", j)

func _avvia_gioco() -> void:
	modo = "gioco"
	tavolo.visible = true
	sel = []; team_sel = -1; sito_sel = ""; in_attesa = {}
	_ultimo_diario = S.diario.size()
	_costruisci_gioco()
	tavolo.due_d = due_d
	tavolo.era = 0
	tavolo.aggiorna(S)
	_aggiorna()
	_pubblica()

# ------------------------------------------------------------------ schermata di gioco
func _costruisci_gioco() -> void:
	UI.svuota(strato); UI.svuota(sopra)
	var W := larghezza()
	var H := altezza()
	var stretto := W < 1700.0
	var ls := 250.0 if stretto else L_SIN
	var ld := 290.0 if stretto else L_DES
	var mano_sotto := not carte_a_lato and not tv
	# barra in alto
	var alto := UI.pannello(UI.PANNELLO, UI.BORDO, 6)
	alto.set_anchors_preset(Control.PRESET_TOP_WIDE)
	alto.custom_minimum_size.y = A_ALTO; alto.size.y = A_ALTO
	strato.add_child(alto)
	var ra := UI.riga(12)
	alto.add_child(ra)
	var logo := UI.testo("SPACE CORPS", 26, UI.ROSSO, true)
	ra.add_child(logo)
	_barra_stato = UI.grassetto("", 22, UI.CHIARO)
	_barra_stato.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_barra_stato.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_barra_stato.clip_text = true
	ra.add_child(_barra_stato)
	ra.add_child(UI.bottone("Tabellone", func(): tavolo.vista_iniziale(), 120, 18))
	ra.add_child(UI.bottone("Contratti", func(): tavolo.guarda("contratti"), 120, 18))
	ra.add_child(UI.bottone("Tecnologie", func(): tavolo.guarda("laterale"), 130, 18))
	ra.add_child(UI.bottone("Vista 3D" if due_d else "Vista 2D", _cambia_vista, 120, 18))
	if not tv:
		ra.add_child(UI.bottone("Carte sotto" if carte_a_lato else "Carte a lato", _cambia_carte, 150, 18))
	ra.add_child(UI.bottone("Diario", _mostra_diario, 100, 18))
	ra.add_child(UI.bottone("Menu", _menu_gioco, 100, 18))
	# pannello sinistro: giocatori
	var sin := UI.pannello(UI.PANNELLO, UI.BORDO, 8)
	sin.position = Vector2(0, A_ALTO + 4)
	sin.custom_minimum_size = Vector2(ls, 0)
	sin.size = Vector2(ls, H - A_ALTO - 4 - (A_MANO + 70 if mano_sotto else 0))
	strato.add_child(sin)
	_pan_sin = UI.colonna(6)
	sin.add_child(_pan_sin)
	# pannello destro: contratti, mazzo, diario (o mano a lato)
	var des := UI.pannello(UI.PANNELLO, UI.BORDO, 8)
	des.position = Vector2(W - ld, A_ALTO + 4)
	des.custom_minimum_size = Vector2(ld, 0)
	des.size = Vector2(ld, H - A_ALTO - 4 - (A_MANO + 70 if mano_sotto else 0))
	strato.add_child(des)
	_pan_des = UI.colonna(4)
	des.add_child(_pan_des)
	# in basso: azioni e mano
	_basso = Control.new()
	_basso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strato.add_child(_basso)
	var sfondo := Panel.new()
	sfondo.add_theme_stylebox_override("panel", UI.stile_pannello(UI.PANNELLO, UI.BORDO, 6))
	_basso.add_child(sfondo)
	var colb := UI.colonna(4)
	_basso.add_child(colb)
	_titolo_scelta = UI.grassetto("", 20, UI.ORO)
	_titolo_scelta.clip_text = true
	colb.add_child(_titolo_scelta)
	_azioni = HFlowContainer.new()
	_azioni.add_theme_constant_override("h_separation", 8); _azioni.add_theme_constant_override("v_separation", 6)
	colb.add_child(_azioni)
	_mano = Control.new()
	_mano.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if mano_sotto:
		_basso.position = Vector2(0, H - A_MANO - 66)
		_basso.size = Vector2(W, A_MANO + 66)
		sfondo.position = Vector2.ZERO; sfondo.size = _basso.size
		colb.position = Vector2(10, 4); colb.size = Vector2(W - 20, 60)
		_mano.position = Vector2(10, 68); _mano.size = Vector2(W - 20, A_MANO - 6)
		_basso.add_child(_mano)
		tavolo.margini = Vector4(ls, A_ALTO, ld, A_MANO + 66)
	else:
		var hb := 118.0
		_basso.position = Vector2(ls + 6, H - hb)
		_basso.size = Vector2(W - ls - ld - 12, hb)
		sfondo.position = Vector2.ZERO; sfondo.size = _basso.size
		colb.position = Vector2(10, 4); colb.size = Vector2(_basso.size.x - 20, hb - 8)
		tavolo.margini = Vector4(ls, A_ALTO, ld, hb)
	_avviso = UI.grassetto("", 24, Color.WHITE)
	_avviso.add_theme_color_override("font_outline_color", Color(0, 0, 0)); _avviso.add_theme_constant_override("outline_size", 8)
	_avviso.position = Vector2(ls + 20, A_ALTO + 14)
	_avviso.size = Vector2(W - ls - ld - 40, 110)
	_avviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_avviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_avviso.modulate.a = 0.0
	strato.add_child(_avviso)
	_zoom = TextureRect.new()
	_zoom.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_zoom.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_zoom.size = Vector2(380, 534)
	_zoom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zoom.visible = false
	sopra.add_child(_zoom)
	tavolo.vista_iniziale()

func _cambia_vista() -> void:
	due_d = not due_d
	tavolo.imposta_2d(due_d)
	_salva_pref()
	_costruisci_gioco(); _aggiorna()

func _cambia_carte() -> void:
	carte_a_lato = not carte_a_lato
	_salva_pref()
	_costruisci_gioco(); _aggiorna()

func _salva_pref() -> void:
	rete.salva("spacecorps_pref", JSON.stringify({"lato": carte_a_lato, "2d": due_d}))

func avvisa(t: String) -> void:
	if _avviso == null or not is_instance_valid(_avviso): return
	_avviso.text = t
	_avviso_t = 4.0

# ------------------------------------------------------------------ chi gioca da questo schermo
func mio(g: int) -> bool:
	if tv or S.is_empty(): return false
	if ospite: return posti[g] == mio_uid
	return posti[g] == "locale"

func mio_turno() -> bool:
	return not S.is_empty() and not S.finita and S.attesa != null and mio(int(S.attesa.g))

func _filtro() -> Dictionary:
	if sel.is_empty(): return {}
	var f := {"carte": sel.duplicate(), "hq": sel_hq if sel_hq >= 0 else int(S.attesa.g), "tempo": ""}
	for id in sel:
		if Dati.carte[id].get("tempo", false): f.tempo = sel_tempo
	return f

var _M: Array = []

func _aggiorna() -> void:
	if S.is_empty() or modo != "gioco": return
	if S.attesa != null and mio(int(S.attesa.g)): vista_g = int(S.attesa.g)
	elif ospite:
		for i in posti.size():
			if posti[i] == mio_uid: vista_g = i
	elif not mio(vista_g):
		for i in posti.size():
			if posti[i] == "locale": vista_g = i; break
	_pannello_giocatori()
	_pannello_destro()
	_barra()
	_disegna_mano()
	_stato_testo()
	_scelta()
	# diario: le novita' passano come avviso sopra il tavolo
	if S.diario.size() > _ultimo_diario or S.diario.size() < _ultimo_diario:
		var nuove: Array = []
		for d in S.diario.slice(maxi(0, mini(_ultimo_diario, S.diario.size()) ), S.diario.size()): nuove.append(d.t)
		_ultimo_diario = S.diario.size()
		if not nuove.is_empty(): avvisa("\n".join(nuove.slice(-3)))
	if S.finita and sopra.get_node_or_null("punteggi") == null:
		_punteggi()

func _stato_testo() -> void:
	var t := "Era %s" % Dati.ERE_NOME[int(S.era)]
	if S.finita: t += "  -  Partita finita"
	elif S.attesa != null:
		var g: int = int(S.attesa.g)
		t += "  -  Turno di %s" % S.giocatori[int(S.turno)].nome
		if g != int(S.turno): t += " (decide %s)" % S.giocatori[g].nome
		if S.innescata: t += "  -  ultimi turni dell'era"
	_barra_stato.text = t

# ------------------------------------------------------------------ pannelli laterali
func _mini_carta(id: String, w: float) -> Control:
	var tr := TextureRect.new()
	tr.texture = UI.carta(id)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(w, w * 1.405)
	tr.mouse_filter = Control.MOUSE_FILTER_PASS
	tr.mouse_entered.connect(func(): _mostra_zoom(id, tr))
	tr.mouse_exited.connect(func(): _zoom.visible = false)
	return tr

func _casella_vuota(testo: String, w: float) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.riquadro(Color(0.12, 0.16, 0.26), UI.BORDO.darkened(0.3), 1, 4, 2))
	p.custom_minimum_size = Vector2(w, w * 1.405)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UI.testo(testo, 13, UI.GRIGIO)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = w - 6
	p.add_child(l)
	return p

func _testo_intrinseco(txt: String) -> String:
	var parti: Array = []
	for tok in txt.split(" ", false):
		var sch: bool = tok.begins_with("s")
		var t2: String = tok.substr(1) if sch else tok
		var nome_a: String = {"M": "Mov.", "E": "Espl.", "B": "Costr.", "R": "Ric."}.get(t2.substr(0, 1), "")
		parti.append("%s %s%s" % [nome_a, t2.substr(1), " sch." if sch else ""])
	return "\n".join(parti)

func _pallini(pieni: int, col: Color) -> HBoxContainer:
	var r := UI.riga(3)
	for i in 3:
		r.add_child(UI.disco(col if i < pieni else Color(0.16, 0.19, 0.27), 14, true))
	return r

func _pannello_giocatori() -> void:
	UI.svuota(_pan_sin)
	var n: int = S.giocatori.size()
	var w_mini := 46.0 if n >= 4 else 54.0
	for i in n:
		var p: Dictionary = S.giocatori[i]
		var col: Color = Dati.COLORI[int(p.colore)]
		var di_turno: bool = not S.finita and int(S.turno) == i
		var pan := PanelContainer.new()
		pan.add_theme_stylebox_override("panel", UI.riquadro(UI.PANNELLO2 if di_turno else Color(0.07, 0.10, 0.17), col if di_turno else col.darkened(0.45), 3 if di_turno else 1, 6, 6))
		pan.mouse_filter = Control.MOUSE_FILTER_STOP
		pan.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: _plancia(i))
		_pan_sin.add_child(pan)
		var v := UI.colonna(3)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pan.add_child(v)
		var r1 := UI.riga(6); r1.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r1.add_child(UI.disco(col, 20))
		var nm := UI.grassetto(p.nome, 19, Color.WHITE)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL; nm.clip_text = true
		r1.add_child(nm)
		r1.add_child(UI.grassetto("%dŦ" % int(p.profitto), 27, UI.ORO))
		v.add_child(r1)
		if p.get("comp", false):
			var rc := UI.riga(8); rc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if String(S.comp_carta) != "": rc.add_child(_mini_carta(S.comp_carta, w_mini + 8))
			var tazza := 0
			for b in Dati.BASI: tazza += int(p.basi[b])
			var cc := UI.colonna(2); cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cc.add_child(UI.testo("Team nella scatola %d" % int(p.team_ris), 15, UI.GRIGIO))
			cc.add_child(UI.testo("Basi nella tazza %d" % tazza, 15, UI.GRIGIO))
			cc.add_child(UI.testo("Mazzo %d carte" % S.comp_mazzo.size(), 15, UI.GRIGIO))
			var nc2 := Motore.colonie_di(S, i).size()
			if nc2 > 0: cc.add_child(UI.testo("Colonie %d" % nc2, 15, UI.GHIACCIO))
			if 1 in p.oltre: cc.add_child(UI.testo("1º Oltre", 15, UI.GHIACCIO))
			rc.add_child(cc)
			v.add_child(rc)
			continue
		var info := "Carte %d   Team liberi %d" % [p.mano.size(), int(p.team_ris)]
		if int(p.hq) > 0: info = "%s   Carte %d   Team %d" % [Dati.hq[int(p.hq)].nome, p.mano.size(), int(p.team_ris)]
		if p.passato: info += "   PASSATO"
		var il := UI.testo(info, 15, UI.GRIGIO); il.clip_text = true; il.custom_minimum_size.x = 270
		v.add_child(il)
		var r3 := UI.riga(4); r3.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var intr := Motore.infra_intrinseca(S, i)
		var caselle: Array = p.infra.keys(); caselle.sort()
		if caselle.size() >= 4: w_mini = 40.0
		for slot in caselle:
			var id: String = p.infra[slot]
			if id != "": r3.add_child(_mini_carta(id, w_mini))
			else: r3.add_child(_casella_vuota(_testo_intrinseco(intr.get(slot, "")) if intr.has(slot) else "Infra " + slot, w_mini))
		var cv := UI.colonna(2); cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(UI.testo("Ricerca %d" % Motore.ricerca_base(S, i), 14, UI.COL_AZ.ricerca.lightened(0.5)))
		var rg := UI.riga(4); rg.add_child(UI.testo("Gen", 14, UI.GRIGIO)); rg.add_child(_pallini(int(p.gen) % 3, Color(0.85, 0.72, 0.5)))
		cv.add_child(rg)
		var rr := UI.riga(4); rr.add_child(UI.testo("Riv", 14, UI.GRIGIO)); rr.add_child(_pallini(int(p.riv) % 3, Color(0.75, 0.75, 0.8)))
		cv.add_child(rr)
		var extra: Array = []
		if p.prog.size() > 0: extra.append("Progr. %d" % p.prog.size())
		for o in p.oltre: extra.append("%dº Oltre" % int(o))
		var nc := Motore.colonie_di(S, i).size()
		if nc > 0: extra.append("Colonie %d" % nc)
		if not extra.is_empty(): cv.add_child(UI.testo("  ".join(extra), 13, UI.GHIACCIO))
		r3.add_child(cv)
		v.add_child(r3)

func _pannello_destro() -> void:
	UI.svuota(_pan_des)
	var era: int = int(S.era)
	var W: float = _pan_des.get_parent().custom_minimum_size.x - 20
	_pan_des.add_child(UI.testo("CONTRATTI", 20, UI.GHIACCIO, true))
	for r in Motore.n_contratti(S):
		var cc := Motore.contratto(S, r)
		var fatto: bool = int(S.contr[r]) >= era
		var riga := UI.riga(6)
		var num := UI.grassetto(str(r + 1), 16, UI.SCURO)
		var cerchio := PanelContainer.new()
		cerchio.add_theme_stylebox_override("panel", UI.riquadro(Color(0.45, 0.5, 0.6) if fatto else Color(0.95, 0.6, 0.2), Color.WHITE, 0, 11, 2))
		cerchio.custom_minimum_size = Vector2(24, 24)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cerchio.add_child(num)
		riga.add_child(cerchio)
		var testo_c: String = String(cc.nome) if not cc.is_empty() else "Ottavo contratto: da scegliere"
		if S.get("solo", false) and r in S.comp_contr: testo_c += "  [team della Competizione]"
		var l := UI.testo(testo_c, 15, UI.GRIGIO.darkened(0.25) if fatto else UI.CHIARO)
		l.custom_minimum_size.x = W - 90
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		riga.add_child(l)
		riga.add_child(UI.grassetto("fatto" if fatto else "%dŦ" % Motore.premio_contratto(S, r), 16, UI.GRIGIO.darkened(0.25) if fatto else UI.ORO))
		_pan_des.add_child(riga)
	var info := UI.testo("Mazzo %d carte    Contratti dell'era %d su 6" % [S.mazzo.size(), int(S.fatti_era)], 15, UI.GHIACCIO)
	_pan_des.add_child(info)
	if not S.blocchi.is_empty():
		var nomi: Array = []
		for b in S.blocchi: nomi.append(Dati.AZIONI_NOME[b.azione])
		_pan_des.add_child(UI.testo("Azioni bloccate: " + ", ".join(nomi), 15, UI.ROSSO.lightened(0.3)))
	if tv and rete.codice != "":
		_pan_des.add_child(_riquadro_qr(150))
	if carte_a_lato and not tv:
		return   # la mano viene disegnata qui sotto da _disegna_mano
	_pan_des.add_child(UI.testo("DIARIO", 18, UI.GHIACCIO, true))
	var quante: int = 9 if not carte_a_lato else 5
	for d in S.diario.slice(-quante):
		var col: Color = Dati.COLORI[int(S.giocatori[int(d.g)].colore)].lightened(0.45) if int(d.g) >= 0 else UI.GRIGIO
		var dl := UI.paragrafo(d.t, W, 14, col)
		dl.max_lines_visible = 2
		_pan_des.add_child(dl)

# ------------------------------------------------------------------ mano
func _mostra_zoom(id: String, vicino: Control) -> void:
	_zoom.texture = UI.carta(id)
	var r := vicino.get_global_rect()
	var W := larghezza()
	var x := clampf(r.position.x + r.size.x / 2 - 190, 4, W - 384)
	var y := r.position.y - 540
	if y < 4:
		y = clampf(r.position.y - 200, 4, altezza() - 538)
		x = r.position.x + r.size.x + 8 if r.position.x < W / 2 else r.position.x - 388
	_zoom.position = Vector2(x, y)
	_zoom.visible = true

func _disegna_mano() -> void:
	if tv: return
	UI.svuota(_mano)
	if S.is_empty(): return
	var carte: Array = S.giocatori[vista_g].mano
	var attivo: bool = mio_turno() and S.attesa.tipo == "azione" and in_attesa.is_empty()
	if carte_a_lato:
		var W: float = _pan_des.get_parent().custom_minimum_size.x - 20
		_pan_des.add_child(UI.testo("MANO DI %s" % String(S.giocatori[vista_g].nome).to_upper(), 16, UI.GHIACCIO, true))
		var griglia := HFlowContainer.new()
		griglia.add_theme_constant_override("h_separation", 4); griglia.add_theme_constant_override("v_separation", 4)
		_pan_des.add_child(griglia)
		var per_riga: int = 3 if carte.size() <= 9 else 4
		var w: float = floor((W - 4.0 * (per_riga - 1)) / per_riga)
		if carte.size() > per_riga * 3: w = floor(w * 0.86)
		for id in carte: griglia.add_child(_carta_mano(id, w, attivo))
		return
	var disp: float = _mano.size.x
	var n: int = maxi(1, carte.size())
	var w2: float = minf(182.0, (A_MANO - 36.0) / 1.405)
	var passo: float = minf(w2 + 8.0, (disp - w2) / maxf(1.0, n - 1)) if n > 1 else 0.0
	var tot: float = passo * (n - 1) + w2
	var x0: float = (disp - tot) / 2.0
	for i in carte.size():
		var c := _carta_mano(carte[i], w2, attivo)
		c.position = Vector2(x0 + passo * i, 22.0 if not carte[i] in sel else 0.0)
		c.size = Vector2(w2, w2 * 1.405)
		_mano.add_child(c)

func _carta_mano(id: String, w: float, attivo: bool) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = UI.carta(id)
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.custom_minimum_size = Vector2(w, w * 1.405)
	b.focus_mode = Control.FOCUS_NONE
	if id in sel:
		var cornice := Panel.new()
		cornice.add_theme_stylebox_override("panel", UI.riquadro(Color(0, 0, 0, 0), UI.ORO, 4, 10, 0))
		cornice.set_anchors_preset(Control.PRESET_FULL_RECT)
		cornice.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(cornice)
	elif not attivo:
		b.modulate = Color(0.78, 0.78, 0.82)
	b.pressed.connect(func(): _tocca_carta(id))
	b.mouse_entered.connect(func(): _mostra_zoom(id, b))
	b.mouse_exited.connect(func(): _zoom.visible = false)
	return b

func _tocca_carta(id: String) -> void:
	if not (mio_turno() and S.attesa.tipo == "azione"): return
	in_attesa = {}
	if id in sel: sel.erase(id)
	else: sel.append(id)
	_zoom.visible = false
	_aggiorna()

# ------------------------------------------------------------------ barra delle azioni
func _bott_azione(testo: String, tipo: String, f: Callable, larg := 0.0) -> Button:
	var col: Color = UI.COL_AZ.get(tipo, UI.BORDO)
	var b := UI.bottone(testo, f, maxf(larg, 60.0 + testo.length() * 11.5), 20, col)
	return b

func _serve_conferma(m: Dictionary) -> bool:
	if int(m.get("spesa", 0)) > 0 or int(m.get("penale", 0)) > 0: return true
	if not sel.is_empty(): return false
	return not m.get("carte", []).is_empty() or int(m.get("hq", int(S.attesa.g))) != int(S.attesa.g) or not m.get("premi", []).is_empty()

func _proponi(m: Dictionary) -> void:
	if _serve_conferma(m):
		in_attesa = m
		_aggiorna()
	else:
		_esegui(m)

func _barra() -> void:
	UI.svuota(_azioni)
	_titolo_scelta.text = ""
	tavolo.evidenzia({})
	_M = []
	if S.finita:
		_titolo_scelta.text = "Partita finita."
		_azioni.add_child(UI.bottone("Punteggi", _punteggi, 180, 20, UI.ORO))
		return
	if S.attesa == null: return
	var a: Dictionary = S.attesa
	var g: int = int(a.g)
	if not mio(g):
		_titolo_scelta.text = "%s sta decidendo..." % S.giocatori[g].nome
		return
	if a.tipo != "azione":
		return
	if not in_attesa.is_empty():
		var m: Dictionary = in_attesa
		var dett: Array = []
		if int(m.get("hq", g)) != g: dett.append("usi l'Infra di %s" % S.giocatori[int(m.hq)].nome)
		if int(m.get("spesa", 0)) > 0: dett.append("spendi %dŦ per il valore mancante" % int(m.spesa))
		if int(m.get("penale", 0)) > 0: dett.append("non schermato: perdi %dŦ" % int(m.penale))
		for k in m.get("premi", []): dett.append("ricompensa a %s" % S.giocatori[int(k)].nome)
		_titolo_scelta.text = "%s%s" % [m.testo, ("  -  " + ", ".join(dett)) if not dett.is_empty() else ""]
		_azioni.add_child(UI.bottone("Conferma", func(): _esegui(m), 170, 22, UI.VERDE))
		_azioni.add_child(UI.bottone("Annulla", func(): in_attesa = {}; _aggiorna(), 150, 22, UI.ROSSO.darkened(0.2)))
		if not m.get("carte", []).is_empty():
			_azioni.add_child(UI.testo("  Carte usate:", 18, UI.GRIGIO))
			for id in m.carte: _azioni.add_child(_mini_carta(id, 38))
		return
	var filtro := _filtro()
	_M = Motore.mosse(S, filtro)
	var manuale := not sel.is_empty()
	# azioni senza bersaglio sulla mappa
	for m in _M:
		if m.t in ["ricerca", "genetica", "rivelazione"]:
			_azioni.add_child(_bott_azione(m.testo, m.t, func(): _proponi(m)))
		elif m.t == "produzione":
			_azioni.add_child(_bott_azione(m.testo, "produzione", func(): _proponi(m)))
		elif m.t == "passa":
			_azioni.add_child(_bott_azione(m.testo, "passa", func(): _esegui(m)))
		elif m.t == "progresso" and m.has("offerta") and not manuale:
			_azioni.add_child(_bott_azione(m.testo.replace("Progresso dalle offerte: ", "Dalle offerte: "), "progresso", func(): _esegui(m)))
	# con una sola carta scelta: Progresso e Speciale
	if sel.size() == 1:
		for m in Motore.mosse(S):
			if m.t == "progresso" and m.carta == sel[0]:
				_azioni.add_child(_bott_azione("Progresso: casella Infra %s" % m.casella, "progresso", func(): _esegui(m)))
			elif m.t == "speciale" and m.carta == sel[0] and not m.has("sito"):
				_azioni.add_child(_bott_azione(m.testo, "speciale", func(): _esegui(m)))
			elif m.t == "speciale" and m.carta == sel[0]:
				_M.append(m)
	if not manuale:
		var regioni := {}
		for m in _M:
			if m.t == "colonizza": regioni[m.regione] = true
		for reg in regioni:
			_azioni.add_child(_bott_azione("Colonizza %s" % Dati.sito(3, reg).nome, "colonizza", func(): _scegli_colonia(reg)))
	if manuale:
		var ha_tempo := false
		for id in sel:
			if Dati.carte[id].get("tempo", false): ha_tempo = true
		if ha_tempo:
			_azioni.add_child(UI.bottone("Tempo: raddoppia il valore" if sel_tempo == "x2" else "Tempo: due team", func(): sel_tempo = "due" if sel_tempo == "x2" else "x2"; _aggiorna(), 290, 18, UI.ORO))
		if not S.innescata and S.giocatori.size() > 1:
			var chi: int = sel_hq if sel_hq >= 0 else g
			_azioni.add_child(UI.bottone("Infra di: %s" % S.giocatori[chi].nome, func(): sel_hq = ((sel_hq if sel_hq >= 0 else g) + 1) % S.giocatori.size(); _aggiorna(), 220, 18))
		_azioni.add_child(UI.bottone("Deseleziona", func(): sel = []; sel_hq = -1; _aggiorna(), 150, 18, UI.ROSSO.darkened(0.3)))
	# azioni del sito scelto sulla mappa
	if sito_sel != "":
		for m in _M:
			if m.t in ["esplorazione", "costruzione", "riconverti", "razzia"] and m.sito == sito_sel:
				_azioni.add_child(_bott_azione(m.testo, m.t if m.t in ["esplorazione", "costruzione"] else "speciale", func(): _proponi(m)))
	# evidenziazioni sulla mappa
	var ev := {}
	for m in _M:
		if m.t == "movimento":
			if team_sel < 0:
				var da: String = S.team[int(m.team)].sito
				if not ev.has(da): ev[da] = Color(0.4, 0.9, 1.0)
			elif int(m.team) == team_sel: ev[m.a] = Color(0.45, 1.0, 0.45)
	for m in _M:
		if m.t == "esplorazione" and not (team_sel >= 0 and ev.has(m.sito)): ev[m.sito] = Color(0.3, 0.6, 1.0)
		elif m.t == "costruzione" and not (team_sel >= 0 and ev.has(m.sito)): ev[m.sito] = Color(1.0, 0.65, 0.2)
		elif m.t == "speciale" and m.has("sito"): ev[m.sito] = Color(0.85, 0.6, 1.0)
		elif m.t in ["riconverti", "razzia"] and not ev.has(m.sito): ev[m.sito] = Color(0.85, 0.6, 1.0) if m.t == "riconverti" else Color(1.0, 0.35, 0.3)
	tavolo.evidenzia(ev)
	if team_sel >= 0:
		_titolo_scelta.text = "Team su %s: tocca la destinazione (anelli verdi), oppure un altro sito." % Dati.sito(int(S.era), S.team[team_sel].sito).nome
	elif manuale:
		_titolo_scelta.text = "Carte scelte: scegli l'azione qui sotto o un sito sulla mappa."
	else:
		_titolo_scelta.text = "Tocca a te, %s: tocca le carte da giocare, un'azione qui sotto o un sito sulla mappa." % S.giocatori[g].nome

func _titolo_di(a: Dictionary) -> String:
	match a.tipo:
		"ricerca": return "Ricerca: prendi una carta (ne restano %d)." % int(a.op.n)
		"tipo_base": return "Quale base costruisci su %s?" % Dati.sito(int(S.era), a.sito).nome
		"progresso": return "Scegli una carta %s." % {"adattamento": "Adattamento", "avanzamento": "Avanzamento"}.get(a.cosa, "Progresso")
		"trasporto": return "Trasporto gratuito di un team (facoltativo)."
		"secondo": return "Carta Tempo: la stessa azione con un secondo team."
		"eredita": return "Fine dell'era: quale produzione tieni in eredità?"
		"vantaggio": return "Vuoi giocare il Vantaggio %s?" % Dati.carte[a.carta].titolo
	return a.get("titolo", "Scegli.")

func _sito_toccato(id: String) -> void:
	if not mio_turno(): return
	var a: Dictionary = S.attesa
	if a.tipo != "azione":
		for m in Motore.mosse(S):
			if m.get("sito", "") == id or m.get("a", "") == id:
				_esegui(m); return
		return
	if not in_attesa.is_empty(): return
	if team_sel >= 0:
		var scelte: Array = []
		for m in _M:
			if m.t == "movimento" and int(m.team) == team_sel and m.a == id: scelte.append(m)
		if scelte.size() == 1:
			_proponi(scelte[0]); return
		if scelte.size() > 1:
			_finestra("Come raggiungi %s?" % Dati.sito(int(S.era), id).nome, func(v: VBoxContainer):
				for m in scelte:
					v.add_child(UI.bottone(m.testo, func(): _chiudi_finestra(); _proponi(m), 720, 20, UI.COL_AZ.movimento)))
			return
	for m in _M:
		if m.t == "speciale" and m.get("sito", "") == id:
			_esegui(m); return
	var miei: Array = []
	for m in _M:
		if m.t == "movimento" and S.team[int(m.team)].sito == id and not int(m.team) in miei: miei.append(int(m.team))
	sito_sel = id
	if miei.is_empty(): team_sel = -1
	else:
		var k: int = miei.find(team_sel)
		team_sel = miei[(k + 1) % miei.size()]
	_aggiorna()

func _esegui(m: Dictionary) -> void:
	if ospite:
		rete.azione("mossa", {"n": n_stato, "m": m})
		_titolo_scelta.text = "Mossa inviata..."
		UI.svuota(_azioni)
		return
	var facile: bool = S.attesa != null and S.attesa.tipo != "azione"
	Motore.applica(S, m)
	_dopo(facile)

func _dopo(facile := false) -> void:
	sel = []; sel_hq = -1; team_sel = -1; sito_sel = ""; in_attesa = {}
	ia_timer = 0.45 if facile else 0.95
	tavolo.aggiorna(S)
	_aggiorna()
	_salva()
	_pubblica()

# ------------------------------------------------------------------ scelte (non azione): pannello sopra la barra
func _scelta() -> void:
	var vecchio := sopra.get_node_or_null("scelta")
	if vecchio != null:
		sopra.remove_child(vecchio); vecchio.queue_free()
	if not mio_turno() or S.attesa.tipo == "azione": return
	var a: Dictionary = S.attesa
	var ms := Motore.mosse(S)
	var pan := UI.pannello(UI.PANNELLO2, UI.ORO, 12)
	pan.name = "scelta"
	sopra.add_child(pan)
	var v := UI.colonna(8)
	pan.add_child(v)
	v.add_child(UI.grassetto(_titolo_di(a), 22, UI.ORO))
	var W := larghezza()
	var flusso := HFlowContainer.new()
	flusso.custom_minimum_size.x = minf(W - 700.0, 1100.0)
	flusso.add_theme_constant_override("h_separation", 10); flusso.add_theme_constant_override("v_separation", 8)
	flusso.alignment = FlowContainer.ALIGNMENT_CENTER
	v.add_child(flusso)
	if a.tipo == "vantaggio":
		flusso.add_child(_mini_carta(a.carta, 150))
	var ev := {}
	for m in ms:
		if m.t in ["ricerca", "offerta"] and int(m.da) >= 0:
			var c := UI.immagine(UI.carta(S.offerte[int(m.da)]), Vector2(150, 211), func(): _esegui(m))
			flusso.add_child(c)
		elif m.t == "ricerca" and int(m.da) == -1:
			var cv := UI.colonna(2)
			cv.add_child(UI.immagine(UI.carta("dorso"), Vector2(150, 211), func(): _esegui(m)))
			var et := UI.testo("Pesca dal mazzo", 16, UI.CHIARO); et.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cv.add_child(et)
			flusso.add_child(cv)
		elif m.t == "progresso_scelta" and m.id != "":
			var cp := UI.colonna(2)
			cp.add_child(UI.immagine(UI.img("res://assets/img/progresso/%02d.webp" % int(Dati.progresso[m.id].img)), Vector2(260, 185), func(): _esegui(m)))
			flusso.add_child(cp)
		elif m.t == "tipo_base" and m.tipo != "":
			flusso.add_child(UI.bottone(Dati.BASI_NOME[m.tipo], func(): _esegui(m), 190, 22, Dati.COLORI[int(S.giocatori[int(a.g)].colore)].darkened(0.2)))
		else:
			var colb: Color = UI.BORDO
			if m.t == "vantaggio": colb = UI.ROSSO.darkened(0.1) if m.si else UI.BORDO
			flusso.add_child(UI.bottone(m.testo, func(): _esegui(m), minf(560.0, 80.0 + String(m.testo).length() * 11.0), 19, colb))
		if m.has("sito") and m.sito != "": ev[m.sito] = Color(1.0, 0.85, 0.3)
		elif m.has("a"): ev[m.a] = Color(0.45, 1.0, 0.45)
	if a.tipo == "tipo_base": ev[a.sito] = Color(1.0, 0.65, 0.2)
	tavolo.evidenzia(ev)
	pan.reset_size()
	await get_tree().process_frame
	if not is_instance_valid(pan): return
	var basso_y: float = _basso.position.y - 10.0
	pan.position = Vector2((W - pan.size.x) / 2.0, basso_y - pan.size.y)

func _scegli_colonia(reg: String) -> void:
	_finestra("Quale colonia fondi su %s?" % Dati.sito(3, reg).nome, func(v: VBoxContainer):
		var flusso := HFlowContainer.new()
		flusso.custom_minimum_size.x = 1000
		flusso.add_theme_constant_override("h_separation", 12); flusso.add_theme_constant_override("v_separation", 10)
		v.add_child(flusso)
		for m in _M:
			if m.t != "colonizza" or m.regione != reg: continue
			var c: Dictionary = Dati.colonie[m.colonia]
			var col := UI.colonna(2)
			col.custom_minimum_size.x = 230
			col.add_child(UI.immagine(UI.img("res://assets/img/colonie/%s.png" % c.img), Vector2(150, 130), func(): _chiudi_finestra(); _proponi_colonia(m)))
			col.add_child(UI.grassetto("%s  (valore %d)" % [c.nome, int(c.valore)], 17, UI.ORO))
			col.add_child(UI.paragrafo(c.testo, 220, 14, UI.CHIARO))
			var usa: Array = []
			for u in m.extra: usa.append({"costruzione": "carte Costruzione", "spesa": "5Ŧ", "team": "un team"}[u.cosa])
			if not usa.is_empty(): col.add_child(UI.paragrafo("Paghi: " + ", ".join(usa), 220, 14, UI.ROSSO.lightened(0.35)))
			flusso.add_child(col))

func _proponi_colonia(m: Dictionary) -> void:
	_esegui(m)

# ------------------------------------------------------------------ finestre
func _finestra(titolo: String, riempi: Callable, chiudibile := true) -> void:
	_chiudi_finestra()
	var velo := ColorRect.new()
	velo.name = "finestra"
	velo.color = Color(0, 0, 0.03, 0.6)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_STOP
	sopra.add_child(velo)
	var centro := CenterContainer.new(); centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.add_child(centro)
	var pan := UI.pannello(UI.PANNELLO2, UI.GHIACCIO, 18)
	centro.add_child(pan)
	var v := UI.colonna(10)
	pan.add_child(v)
	var r := UI.riga(20)
	var t := UI.testo(titolo, 28, UI.GHIACCIO, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(t)
	if chiudibile: r.add_child(UI.bottone("Chiudi", _chiudi_finestra, 130, 20, UI.ROSSO.darkened(0.2)))
	v.add_child(r)
	riempi.call(v)

func _chiudi_finestra() -> void:
	var f := sopra.get_node_or_null("finestra")
	if f != null:
		sopra.remove_child(f); f.queue_free()

func _plancia(i: int) -> void:
	var p: Dictionary = S.giocatori[i]
	_finestra("Quartier generale di %s" % p.nome, func(v: VBoxContainer):
		var r := UI.riga(14)
		v.add_child(r)
		var intr := Motore.infra_intrinseca(S, i)
		var cr := UI.colonna(4)
		cr.add_child(UI.grassetto("Infra Ricerca", 18, UI.GHIACCIO))
		cr.add_child(_casella_vuota("Ricerca %d" % Motore.ricerca_base(S, i), 150))
		r.add_child(cr)
		var caselle: Array = p.infra.keys(); caselle.sort()
		for slot in caselle:
			var c := UI.colonna(4)
			c.add_child(UI.grassetto("Casella Infra " + slot, 18, UI.GHIACCIO))
			if p.infra[slot] != "": c.add_child(_mini_carta(p.infra[slot], 150))
			else: c.add_child(_casella_vuota(_testo_intrinseco(intr.get(slot, "")) if intr.has(slot) else "vuota", 150))
			r.add_child(c)
		var info := UI.colonna(4)
		info.custom_minimum_size.x = 330
		info.add_child(UI.grassetto("Profitto %dŦ" % int(p.profitto), 22, UI.ORO))
		info.add_child(UI.testo("Carte in mano: %d" % p.mano.size(), 18))
		info.add_child(UI.testo("Genetica: %d spazi   Rivelazione: %d spazi" % [int(p.gen), int(p.riv)], 18))
		info.add_child(UI.grassetto("Basi disponibili", 18, UI.GHIACCIO))
		var gr := GridContainer.new(); gr.columns = 2
		gr.add_theme_constant_override("h_separation", 14)
		for b in Dati.BASI:
			gr.add_child(UI.testo("%s  %d" % [Dati.BASI_NOME[b], int(p.basi[b])], 16, UI.CHIARO if int(p.basi[b]) > 0 else UI.GRIGIO.darkened(0.3)))
		info.add_child(gr)
		if p.eredita != null:
			info.add_child(UI.grassetto("Produzione ereditata", 18, UI.GHIACCIO))
			var re := UI.riga(8)
			re.add_child(UI.immagine(UI.img("res://assets/img/tessere/%d.webp" % int(p.eredita.t)), Vector2(90, 90)))
			re.add_child(UI.testo("base %s" % Dati.BASI_NOME[p.eredita.tipo], 16))
			info.add_child(re)
		r.add_child(info)
		if not p.prog.is_empty():
			v.add_child(UI.grassetto("Carte Progresso", 18, UI.GHIACCIO))
			var fl := HFlowContainer.new()
			fl.custom_minimum_size.x = 1000
			for id in p.prog:
				fl.add_child(UI.immagine(UI.img("res://assets/img/progresso/%02d.webp" % int(Dati.progresso[id].img)), Vector2(240, 171)))
			v.add_child(fl)
		var cols := Motore.colonie_di(S, i)
		if not cols.is_empty():
			var nomi: Array = []
			for reg in cols: nomi.append("%s (%s)" % [S.colonie[reg].nome, Dati.sito(3, reg).nome])
			v.add_child(UI.paragrafo("Colonie: " + ", ".join(nomi), 900, 18, UI.ORO))
		if int(p.hq) > 0:
			var rq := UI.riga(12)
			rq.add_child(UI.grassetto("Quartier generale: %s" % Dati.hq[int(p.hq)].nome, 20, UI.GHIACCIO))
			var h: int = int(p.hq)
			rq.add_child(UI.bottone("Regole speciali", func(): _mostra_hq(h), 220, 18))
			v.add_child(rq)
			var note: Array = []
			for sp in S.spec:
				if int(sp.g) == i:
					match String(sp.cosa):
						"contratto": note.append("contratto %d" % (int(sp.chi) + 1))
						"progresso":
							var nome_p: String = sp.chi
							for id in Dati.progresso:
								if Dati.progresso[id].chiave == sp.chi: nome_p = Dati.progresso[id].nome
							note.append("carta %s" % nome_p)
						_: note.append("colonia %s" % sp.chi)
			if not note.is_empty(): v.add_child(UI.paragrafo("Team in speculazione: " + ", ".join(note), 900, 17, UI.CHIARO))
			if int(p.alt) >= 0 and S.dichiarato:
				v.add_child(UI.paragrafo("Profitto finale scelto: " + ("alternativo del quartier generale" if int(p.alt) > 0 else "standard per le colonie"), 900, 17, UI.ORO)))

func _mostra_diario() -> void:
	_finestra("Diario di bordo", func(v: VBoxContainer):
		var r := UI.riga(30)
		v.add_child(r)
		var voci: Array = S.diario.slice(-44)
		for k in 2:
			var c := UI.colonna(2)
			c.custom_minimum_size.x = 620
			for d in voci.slice(k * 22, k * 22 + 22):
				var col: Color = Dati.COLORI[int(S.giocatori[int(d.g)].colore)].lightened(0.45) if int(d.g) >= 0 else UI.GRIGIO
				var l := UI.paragrafo(d.t, 600, 16, col)
				l.max_lines_visible = 2
				c.add_child(l)
			r.add_child(c))

func _menu_gioco() -> void:
	_finestra("Space Corps", func(v: VBoxContainer):
		v.add_child(UI.paragrafo("La partita si salva da sola a ogni mossa: puoi riprenderla dal menu.", 520, 18, UI.GRIGIO))
		v.add_child(UI.bottone("Continua", _chiudi_finestra, 520, 24, UI.VERDE))
		v.add_child(UI.bottone("Inquadra tutto il tabellone", func(): tavolo.vista_iniziale(); _chiudi_finestra(), 520, 22))
		v.add_child(UI.bottone("Schermo intero", func(): rete.schermo_intero(), 520, 22))
		if rete.codice != "" and not ospite:
			v.add_child(UI.bottone("Mostra il codice QR della stanza", func(): _chiudi_finestra(); _mostra_qr(), 520, 22))
		v.add_child(UI.bottone("Torna al menu principale", func(): rete.chiudi(); tv = false; _menu(), 520, 22, UI.ROSSO.darkened(0.2))))

func _punteggi() -> void:
	_finestra("Fine della partita", func(v: VBoxContainer):
		var nomi: Array = []
		for g in S.vincitori: nomi.append(S.giocatori[int(g)].nome)
		if S.get("solo", false): v.add_child(UI.testo(String(S.esito), 30, UI.ORO, true))
		else: v.add_child(UI.testo("Vince %s" % " e ".join(nomi), 34, UI.ORO, true))
		var ordine: Array = S.punteggi.duplicate()
		ordine.sort_custom(func(a, b): return int(a.totale) > int(b.totale))
		for riga in ordine:
			var p: Dictionary = S.giocatori[int(riga.g)]
			var r := UI.riga(12)
			r.add_child(UI.disco(Dati.COLORI[int(p.colore)], 26))
			var n := UI.grassetto(p.nome, 24); n.custom_minimum_size.x = 260
			r.add_child(n)
			var parti: Array = ["prima %dŦ" % int(riga.prima)]
			for voce in riga.voci: parti.append("%s %s%dŦ" % [voce[0], "+" if int(voce[1]) >= 0 else "", int(voce[1])])
			var d := UI.testo(",  ".join(parti), 18, UI.GRIGIO); d.custom_minimum_size.x = 560
			r.add_child(d)
			r.add_child(UI.grassetto("%dŦ" % int(riga.totale), 32, UI.ORO))
			v.add_child(r)
		v.add_child(UI.bottone("Torna al menu", func(): rete.chiudi(); tv = false; _menu(), 300, 24, UI.VERDE)))
	sopra.get_node("finestra").name = "punteggi"

# ------------------------------------------------------------------ stanza online: TV, telefoni, ospiti
func _disegna_qr(testo: String, lato: float) -> Control:
	var bits := rete.qr(testo)
	var n := int(sqrt(float(bits.length())))
	var c := Control.new()
	c.custom_minimum_size = Vector2(lato, lato)
	if n <= 0: return c
	var im := Image.create(n + 4, n + 4, false, Image.FORMAT_RGB8)
	im.fill(Color.WHITE)
	for y in n:
		for x in n:
			if bits[y * n + x] == "1": im.set_pixel(x + 2, y + 2, Color.BLACK)
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(im)
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.custom_minimum_size = Vector2(lato, lato)
	return tr

func _riquadro_qr(lato: float) -> Control:
	var v := UI.colonna(2)
	v.add_child(UI.testo("STANZA %s" % rete.codice, 22, UI.ORO, true))
	v.add_child(_disegna_qr(rete.url, lato))
	v.add_child(UI.paragrafo("Inquadra il codice con il telefono per entrare.", lato, 14, UI.GRIGIO))
	return v

func _mostra_qr() -> void:
	_finestra("Stanza %s" % rete.codice, func(v: VBoxContainer):
		var c := CenterContainer.new()
		c.add_child(_disegna_qr(rete.url, 420))
		v.add_child(c)
		v.add_child(UI.paragrafo(rete.url, 600, 16, UI.GRIGIO)))

func _apri_stanza(come_tv: bool) -> void:
	if not rete.web:
		_finestra("Stanza online", func(v: VBoxContainer): v.add_child(UI.paragrafo("Le stanze online funzionano nella versione web del gioco (quella pubblicata).", 620, 20)))
		return
	tv = come_tv
	stanza_posti = []
	ospito = true; ospite = false
	rete.avvia("")
	_sala()

func _sala() -> void:
	_finestra("Stanza %s" % (rete.codice if rete.codice != "" else "..."), func(v: VBoxContainer):
		var r := UI.riga(30)
		v.add_child(r)
		var sin := UI.colonna(8)
		sin.custom_minimum_size.x = 430
		if rete.codice != "": sin.add_child(_disegna_qr(rete.url, 380))
		else: sin.add_child(UI.testo("Apro la stanza...", 22))
		sin.add_child(UI.paragrafo("Telefoni: inquadrate il codice. Computer e iPad: «Entra in una stanza» con il codice %s." % rete.codice, 420, 16, UI.GRIGIO))
		r.add_child(sin)
		var des := UI.colonna(8)
		des.custom_minimum_size.x = 620
		des.add_child(UI.grassetto("Giocatori al tavolo (%d posti)" % int(opz.n), 22, UI.GHIACCIO))
		var rn := UI.riga(8)
		for n in [2, 3, 4]:
			rn.add_child(UI.bottone("%d posti" % n, func(): opz.n = n; _sala(), 130, 18, UI.ORO if opz.n == n else UI.BORDO))
		des.add_child(rn)
		for i in int(opz.n):
			var riga := UI.riga(8)
			riga.add_child(UI.disco(Dati.COLORI[i], 26))
			var chi: String
			if i < stanza_posti.size(): chi = stanza_posti[i].nome
			elif not tv and i == stanza_posti.size(): chi = "tu, da questo schermo"
			else: chi = "IA (posto libero)"
			riga.add_child(UI.testo(chi, 22, UI.CHIARO if i < stanza_posti.size() else UI.GRIGIO))
			des.add_child(riga)
		des.add_child(UI.paragrafo("I posti liberi li gioca l'IA. Chi entra dopo l'inizio guarda soltanto.", 600, 16, UI.GRIGIO))
		var rb := UI.riga(12)
		rb.add_child(UI.bottone("Comincia", _comincia_stanza, 240, 26, UI.VERDE))
		rb.add_child(UI.bottone("Annulla", func(): rete.chiudi(); tv = false; _menu(), 180, 22, UI.ROSSO.darkened(0.2)))
		des.add_child(rb)
		r.add_child(des), false)

func _comincia_stanza() -> void:
	var gioc: Array = []
	posti = []
	var n: int = int(opz.n)
	var remoti: Array = stanza_posti.slice(0, n)
	for i in n:
		if i < remoti.size():
			gioc.append({"nome": remoti[i].nome, "ia": false, "colore": i}); posti.append(remoti[i].uid)
		elif not tv and i == remoti.size():
			gioc.append({"nome": Dati.COLORI_NOME[i], "ia": false, "colore": i}); posti.append("locale")
		else:
			gioc.append({"nome": "IA " + Dati.COLORI_NOME[i], "ia": true, "livello": 2, "colore": i}); posti.append("ia")
	var solo: bool = n == 1
	if solo: posti.append("ia")
	else: _assegna_hq(gioc)
	S = Motore.nuova({"giocatori": gioc, "era_finale": opz.era_finale, "seme": randi() % 1000000000, "ventures": opz.ventures and not solo, "solo": solo, "solo_v": opz.solo_v})
	_chiudi_finestra()
	_avvia_gioco()

func _entra_stanza(codice: String) -> void:
	if not rete.web:
		_finestra("Stanza online", func(v: VBoxContainer): v.add_child(UI.paragrafo("Le stanze online funzionano nella versione web del gioco (quella pubblicata).", 620, 20)))
		return
	if codice == "": codice = rete.chiedi("Codice della stanza (4 lettere)", "")
	if codice.strip_edges() == "": return
	var nome_g := rete.carica("spacecorps_nome")
	nome_g = rete.chiedi("Il tuo nome", nome_g if nome_g != "" else "Giocatore")
	if nome_g.strip_edges() == "": nome_g = "Giocatore"
	rete.salva("spacecorps_nome", nome_g)
	ospite = true; ospito = false; tv = false
	rete.entra(codice.strip_edges().to_upper(), nome_g)
	_finestra("Stanza %s" % codice.to_upper(), func(v: VBoxContainer):
		v.add_child(UI.paragrafo("Sei dentro. Aspetta che chi ospita cominci la partita.", 600, 22))
		v.add_child(UI.bottone("Esci", func(): rete.chiudi(); ospite = false; _menu(), 200, 22, UI.ROSSO.darkened(0.2))), false)

## Quello che vedono telefoni e ospiti: lo stato intero piu', per chi deve decidere, l'elenco delle mosse.
func _pubblica(filtro_tel: Dictionary = {}) -> void:
	if ospite or rete.codice == "" or S.is_empty(): return
	n_stato += 1
	var tel := {}
	if S.attesa != null and not S.finita:
		var g: int = int(S.attesa.g)
		if not posti[g] in ["locale", "ia"]:
			var tutte := Motore.mosse(S, filtro_tel)
			var ms: Array = []
			var una: String = filtro_tel.carte[0] if filtro_tel.get("carte", []).size() == 1 else ""
			for m in tutte:
				if S.attesa.tipo == "azione" and filtro_tel.is_empty() and m.t in ["progresso", "speciale"] and not m.has("offerta"): continue
				ms.append(m)
			if una != "":
				for m in Motore.mosse(S):
					if m.t in ["progresso", "speciale"] and m.carta == una: ms.append(m)
			var lista: Array = []
			for m in ms:
				var voce := {"t": m.t, "x": m.testo}
				for k in ["carte", "da", "si", "hq", "spesa", "penale"]:
					if m.has(k): voce[k] = m[k]
				if m.t == "progresso_scelta" and m.id != "": voce["img"] = int(Dati.progresso[m.id].img)
				lista.append(voce)
			tel = {"g": g, "tipo": S.attesa.tipo, "titolo": _titolo_di(S.attesa) if S.attesa.tipo != "azione" else "", "mosse": lista, "filtro": filtro_tel.get("carte", []),
				"carta": S.attesa.get("carta", "")}
			_mosse_tel = ms
	rete.stato({"n": n_stato, "s": S, "posti": posti, "tel": tel})

var _mosse_tel: Array = []

func _evento_rete(e: Dictionary) -> void:
	match e.get("e", ""):
		"stanza":
			mio_uid = rete.uid
			if modo == "menu": _sala()
		"entra":
			var trovato := false
			for p in stanza_posti:
				if p.uid == e.uid: p.nome = e.nome; trovato = true
			if not trovato: stanza_posti.append({"uid": e.uid, "nome": e.nome})
			if modo == "menu" and ospito: _sala()
			elif modo == "gioco": _pubblica()
		"esce":
			if modo == "menu" and ospito:
				stanza_posti = stanza_posti.filter(func(p): return p.uid != e.uid)
				_sala()
		"dentro":
			mio_uid = rete.uid
		"errore":
			_finestra("Stanza online", func(v: VBoxContainer): v.add_child(UI.paragrafo(String(e.get("msg", "errore")), 620, 20)))
		"stato":
			if not ospite: return
			var j = JSON.parse_string(String(e.j))
			if not (j is Dictionary) or not j.has("s"): return
			n_stato = int(j.n)
			S = Motore.normalizza(j.s)
			posti = j.posti
			if modo != "gioco":
				_chiudi_finestra()
				modo = "gioco"; tavolo.visible = true
				_ultimo_diario = S.diario.size()
				_costruisci_gioco()
				tavolo.due_d = due_d; tavolo.era = 0
			sel = []; team_sel = -1; sito_sel = ""; in_attesa = {}
			tavolo.aggiorna(S)
			_aggiorna()
		"azione":
			if ospite or S.is_empty() or S.finita or S.attesa == null: return
			var g: int = int(S.attesa.g)
			if posti[g] != e.uid: return
			var v = JSON.parse_string(String(e.p))
			if not (v is Dictionary) or int(v.get("n", -1)) != n_stato: return
			if e.k == "mossa" and v.has("m"):
				Motore.applica(S, Motore.normalizza(v.m)); _dopo()
			elif e.k == "indice":
				var i: int = int(v.i)
				if i >= 0 and i < _mosse_tel.size():
					Motore.applica(S, _mosse_tel[i]); _dopo()
			elif e.k == "filtro":
				var f := {}
				var carte: Array = v.get("carte", [])
				if not carte.is_empty():
					f = {"carte": carte, "hq": g, "tempo": ""}
					for id in carte:
						if Dati.carte.has(id) and Dati.carte[id].get("tempo", false): f.tempo = String(v.get("tempo", "x2"))
				_pubblica(f)

# ------------------------------------------------------------------ Ventures: quartier generali
func _hq_validi(n: int) -> Array:
	var out: Array = []
	for h in Dati.hq:
		if Motore.contiene(Dati.hq[h].giocatori, n): out.append(int(h))
	out.sort()
	return out

func _cambia_hq(i: int) -> void:
	var lista: Array = [0] + _hq_validi(int(opz.n))
	var k: int = lista.find(int(opz.hq[i]))
	var guardia := 0
	while guardia < 20:
		guardia += 1
		k = (k + 1) % lista.size()
		var h: int = lista[k]
		var preso := false
		for j in int(opz.n):
			if j != i and int(opz.hq[j]) == h and h > 0: preso = true
		if not preso: break
	opz.hq[i] = lista[k]
	_menu()

func _assegna_hq(gioc: Array) -> void:
	if not opz.ventures: return
	var n: int = gioc.size()
	var liberi: Array = _hq_validi(n)
	for i in n:
		var h: int = int(opz.hq[i])
		if h > 0 and h in liberi:
			gioc[i]["hq"] = h; liberi.erase(h)
	liberi.shuffle()
	for i in n:
		if not gioc[i].has("hq"): gioc[i]["hq"] = liberi.pop_back()

## Testo delle regole speciali di un HQ, diviso per era.
func _regole_hq(h: int, larg: float) -> VBoxContainer:
	var d: Dictionary = Dati.hq[h]
	var v := UI.colonna(4)
	var gruppi := {"tutte": "Tutte le ere", "2-3": "Solo Cercatori di Pianeti e Viaggiatori delle Stelle", "3": "Solo Viaggiatori delle Stelle"}
	for k in ["tutte", "2-3", "3"]:
		var righe: Array = []
		for r in d.regole:
			if r[0] == k: righe.append(r)
		if righe.is_empty(): continue
		v.add_child(UI.grassetto(gruppi[k], 17, UI.GHIACCIO))
		for r in righe:
			var t: String = (("%s: %s" % [r[1], r[2]]) if r[1] != "!" else ("Limite: " + String(r[2])))
			v.add_child(UI.paragrafo(t, larg, 16, UI.ROSSO.lightened(0.45) if r[1] == "!" else UI.CHIARO))
	var extra: Array = []
	extra.append("Team per era: %d / %d / %d" % [int(d.team[0]), int(d.team[1]), int(d.team[2])])
	extra.append("Ricerca %d" % int(d.ricerca))
	extra.append("%d caselle Infra" % int(d.caselle))
	if not d.eredita: extra.append("nessuna Produzione ereditata")
	if not d.genetica: extra.append("niente cubo Genetica")
	if not d.rivelazione: extra.append("niente cubo Rivelazione")
	for b in d.basi_max: extra.append("basi %s: %d" % [Dati.BASI_NOME[b], int(d.basi_max[b])])
	if int(d.soglia_pesca) != 4: extra.append("peschi se hai %d carte o meno" % int(d.soglia_pesca))
	if d.has("no_contratti"): extra.append("non può completare il contratto 6")
	var p6 := {"iniziale": "Passo 6: prendi una carta Iniziale dalle offerte, se non c'è peschi",
		"costruzione": "Passo 6: puoi prendere dalle offerte una carta con Costruzione invece di pescare",
		"offerta": "Passo 6: puoi prendere una carta dalle offerte invece di pescare",
		"genetica": "Passo 6: puoi prendere dalle offerte una carta con Genetica invece di pescare",
		"speculazione": "Passo 6: puoi Speculare oppure pescare"}
	if p6.has(d.passo6): extra.append(p6[d.passo6])
	if h == 3: extra.append("Passo 4: trasporto gratuito fra tue basi di qualsiasi tipo")
	v.add_child(UI.paragrafo(". ".join(extra) + ".", larg, 15, UI.GRIGIO))
	v.add_child(UI.grassetto("Profitto finale alternativo", 17, UI.ORO))
	v.add_child(UI.paragrafo(d.punteggio_alt, larg, 16, UI.CHIARO))
	return v

func _mostra_hq(h: int) -> void:
	_finestra(Dati.hq[h].nome, func(v: VBoxContainer): v.add_child(_regole_hq(h, 860)))
