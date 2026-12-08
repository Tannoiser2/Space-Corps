class_name Tavolo
extends Node3D
## Il tavolo di gioco: tabellone dell'era steso su un piano, tessere, basi 3D, team, colonie.
## Vista 3D (camera orbitale) oppure 2D dall'alto. Mouse e tocco: trascina, pizzica, ruota con due dita.

signal sito_toccato(id: String)
signal offerta_toccata(i: int)

const U := 0.01               # unita' di mondo per pixel del tabellone
var era := 0
var lato := 1869.0
var cam: Camera3D
var bersaglio := Vector3.ZERO
var dist := 24.0
var imb := 0.0
var incl := 1.05
var due_d := false
var margini := Vector4(0, 0, 0, 0)   # sinistra, sopra, destra, sotto in pixel dello schermo logico
var tocchi := {}
var trascinato := 0.0
var premuto := false
var tasto_gira := false
var fermo_camera := false
var _tab: MeshInstance3D
var _pezzi: Node3D
var _luci: Node3D
var _anelli: Node3D
var _mat_cache := {}
var _modelli := {}
var _evidenziati := {}
var _tempo := 0.0
var _S: Dictionary = {}

func _ready() -> void:
	_ambiente()
	cam = Camera3D.new()
	cam.fov = 38; cam.near = 0.2; cam.far = 300
	add_child(cam)
	_pezzi = Node3D.new(); add_child(_pezzi)
	_anelli = Node3D.new(); add_child(_anelli)
	for b in Dati.BASI:
		var sc: PackedScene = load("res://assets/modelli/%s.glb" % b)
		if sc != null:
			var n := sc.instantiate()
			var mi := _trova_mesh(n)
			if mi != null: _modelli[b] = mi.mesh
			n.free()
	_metti_camera()

func _trova_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D: return n
	for c in n.get_children():
		var r := _trova_mesh(c)
		if r != null: return r
	return null

func _ambiente() -> void:
	_luci = Node3D.new(); add_child(_luci)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.015, 0.02, 0.045)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.86, 0.90, 1.0)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = e
	_luci.add_child(we)
	var sole := DirectionalLight3D.new()
	sole.rotation_degrees = Vector3(-58, 32, 0)
	sole.light_energy = 0.45
	sole.light_color = Color(1.0, 0.97, 0.92)
	sole.shadow_enabled = true
	sole.shadow_opacity = 0.5
	sole.directional_shadow_max_distance = 70.0
	_luci.add_child(sole)
	var piano := PlaneMesh.new()
	piano.size = Vector2(120, 90)
	var mi := MeshInstance3D.new()
	mi.mesh = piano
	mi.material_override = mat(Color(0.03, 0.04, 0.07), 0.95)
	mi.position = Vector3(0, -0.12, 0)
	add_child(mi)

func mat(col: Color, ruv := 0.75, metallo := 0.0) -> StandardMaterial3D:
	var k := "%s_%.2f_%.2f" % [col.to_html(), ruv, metallo]
	if not _mat_cache.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = ruv
		m.metallic = metallo
		_mat_cache[k] = m
	return _mat_cache[k]

func mat_tex(tex: Texture2D, piatto := true) -> StandardMaterial3D:
	var k := "t%d_%s" % [tex.get_instance_id(), piatto]
	if not _mat_cache.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if piatto:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color(0.94, 0.94, 0.94)
		_mat_cache[k] = m
	return _mat_cache[k]

func mondo(px: float, py: float, su := 0.0) -> Vector3:
	return Vector3((px - lato / 2.0) * U, su, (py - lato / 2.0) * U)

func pos_sito(id: String, su := 0.0) -> Vector3:
	var st: Dictionary = Dati.sito(era, id)
	return mondo(st.x, st.y, su)

func pos_casella(id: String, i: int, su := 0.0) -> Vector3:
	var st: Dictionary = Dati.sito(era, id)
	if st.caselle.is_empty(): return mondo(st.x, st.y, su)
	return mondo(st.caselle[i][0], st.caselle[i][1], su)

# ------------------------------------------------------------------ tabellone
func imposta_era(e: int) -> void:
	if e == era: return
	era = e
	_evidenziati = {}
	lato = float(Dati.tab(era).lato)
	if _tab != null: _tab.queue_free()
	_tab = MeshInstance3D.new()
	var q := BoxMesh.new()
	q.size = Vector3(lato * U, 0.1, lato * U)
	_tab.mesh = q
	_tab.position = Vector3(0, -0.05, 0)
	var m := mat_tex(UI.img("res://assets/img/tabellone_%d.jpg" % era))
	_tab.set_surface_override_material(0, mat(Color(0.05, 0.06, 0.09)))
	add_child(_tab)
	# la faccia stampata: un piano appena sopra il blocco
	var faccia := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(lato * U, lato * U)
	faccia.mesh = pm; faccia.material_override = m; faccia.position = Vector3(0, 0.052, 0)
	_tab.add_child(faccia)
	vista_iniziale()

func vista_iniziale() -> void:
	imb = 0.0
	incl = 1.02
	var vp := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1920, 1080)
	var aspetto := vp.x / maxf(200.0, vp.y)
	var fw := clampf((vp.x - margini.x - margini.z) / maxf(200.0, vp.x), 0.2, 1.0)
	var fh := clampf((vp.y - margini.y - margini.w) / maxf(200.0, vp.y), 0.2, 1.0)
	# la parte utile del tabellone: senza la fascia in basso con titolo e tabelle
	bersaglio = Vector3(0, 0, -1.15)
	if due_d:
		dist = maxf(16.4 / fh, 19.0 / (aspetto * fw)) / 0.82
	else:
		var t := tan(deg_to_rad(19.0))
		dist = clampf(maxf(19.4 * sin(incl) / (2.0 * t * fh), 21.5 / (2.0 * t * aspetto * fw)), 10.0, 95.0)
	_metti_camera()

func imposta_2d(si: bool) -> void:
	due_d = si
	vista_iniziale()
	if not _S.is_empty(): aggiorna(_S)

func _metti_camera() -> void:
	if cam == null: return
	var vp := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1920, 1080)
	var fx := (margini.x - margini.z) * 0.5 / maxf(1.0, vp.x * 0.5)
	var fy := (margini.w - margini.y) * 0.5 / maxf(1.0, vp.y * 0.5)
	var mezza := (dist * 0.82 * 0.5) if due_d else dist * tan(deg_to_rad(19.0))
	cam.h_offset = -fx * mezza * vp.x / maxf(1.0, vp.y)
	cam.v_offset = -fy * mezza
	if due_d:
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = dist * 0.82
		cam.position = bersaglio + Vector3(0, 50, 0)
		cam.look_at(bersaglio, Vector3(-sin(imb), 0, -cos(imb)))
	else:
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		var d := Vector3(sin(imb) * cos(incl), sin(incl), cos(imb) * cos(incl))
		cam.position = bersaglio + d * dist
		cam.look_at(bersaglio, Vector3.UP)

# ------------------------------------------------------------------ ingresso: mouse e tocco
func ingresso(e: InputEvent) -> void:
	if fermo_camera: return
	if e is InputEventScreenTouch:
		if e.pressed:
			tocchi[e.index] = e.position
			if tocchi.size() == 1: trascinato = 0.0
		else:
			if tocchi.size() == 1 and tocchi.has(e.index) and trascinato < 14.0: _tocco(e.position)
			tocchi.erase(e.index)
		return
	if e is InputEventScreenDrag:
		if not tocchi.has(e.index): return
		if tocchi.size() == 1:
			trascinato += e.relative.length()
			_sposta(e.relative)
		elif tocchi.size() >= 2:
			var k: Array = tocchi.keys()
			var altro: Vector2 = tocchi[k[1]] if k[0] == e.index else tocchi[k[0]]
			var prima: Vector2 = tocchi[e.index]
			var dopo: Vector2 = e.position
			var d0 := (prima - altro).length()
			var d1 := (dopo - altro).length()
			if d0 > 10 and d1 > 10:
				_zoom(d0 / d1)
				_gira((dopo - altro).angle_to(prima - altro), 0.0)
			if absf(d1 - d0) < 3.0: _gira(0.0, e.relative.y * 0.002)
			trascinato += 100.0
		tocchi[e.index] = e.position
		_metti_camera()
		return
	if e is InputEventMouse and e.device == InputEvent.DEVICE_ID_EMULATION: return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed: _zoom(0.9)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed: _zoom(1.1)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				premuto = true; trascinato = 0.0
			else:
				if premuto and trascinato < 8.0: _tocco(e.position)
				premuto = false
		elif e.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]: tasto_gira = e.pressed
		_metti_camera()
	elif e is InputEventMouseMotion:
		if tasto_gira: _gira(-e.relative.x * 0.006, e.relative.y * 0.005)
		elif premuto:
			trascinato += e.relative.length()
			_sposta(e.relative)
		_metti_camera()
	elif e is InputEventMagnifyGesture:
		_zoom(1.0 / e.factor); _metti_camera()
	elif e is InputEventPanGesture:
		_sposta(-e.delta * 12.0); _metti_camera()

func _zoom(f: float) -> void:
	dist = clampf(dist * f, 4.0, 95.0)

func _gira(dimb: float, dincl: float) -> void:
	imb += dimb
	incl = clampf(incl + dincl, 0.35, 1.5)

func _sposta(rel: Vector2) -> void:
	var k := dist * 0.0011 * (1080.0 / maxf(300.0, get_viewport().get_visible_rect().size.y))
	var dx := Vector3(cos(imb), 0, -sin(imb))
	var dz := Vector3(sin(imb), 0, cos(imb))
	bersaglio -= dx * rel.x * k + dz * rel.y * k * (1.0 if due_d else 1.0 / maxf(0.45, sin(incl)))
	bersaglio.x = clampf(bersaglio.x, -11, 11)
	bersaglio.z = clampf(bersaglio.z, -11, 11)
	_metti_camera()

func a_schermo(p: Vector3) -> Vector2:
	if cam.is_position_behind(p): return Vector2(-9999, -9999)
	return cam.unproject_position(p)

func _tocco(p: Vector2) -> void:
	if era == 0: return
	var lim := 70.0 * get_viewport().get_visible_rect().size.y / 1080.0
	var best := ""; var bd := lim
	for st in Dati.tab(era).siti:
		var punti: Array = [mondo(st.x, st.y)]
		for c in st.caselle: punti.append(mondo(c[0], c[1]))
		if st.has("pista"):
			for c in st.pista: punti.append(mondo(c[0], c[1]))
		for q in punti:
			var d := a_schermo(q).distance_to(p)
			if d < bd: bd = d; best = st.id
	if best != "":
		sito_toccato.emit(best); return
	var off: Array = Dati.tab(era).offerte
	for i in off.size():
		if a_schermo(mondo(off[i][0], off[i][1])).distance_to(p) < lim * 1.8:
			offerta_toccata.emit(i); return

# ------------------------------------------------------------------ evidenziazioni
## lista: {id sito: colore}. Anelli luminosi piatti sul tabellone, che pulsano.
func evidenzia(lista: Dictionary) -> void:
	_evidenziati = lista
	for c in _anelli.get_children(): c.queue_free()
	for id in lista:
		var st: Dictionary = Dati.sito(era, id)
		var col: Color = lista[id]
		var an := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.50; tm.outer_radius = 0.62; tm.rings = 24; tm.ring_segments = 6
		an.mesh = tm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = col
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		an.material_override = m
		an.scale = Vector3(1, 0.15, 1)
		var p := mondo(st.x, st.y, 0.09)
		if not st.caselle.is_empty() and st.tipo != "stella":
			p = (p + pos_casella(id, 0, 0.09)) * 0.5
			an.scale = Vector3(1.35, 0.15, 1.35)
		an.position = p
		_anelli.add_child(an)

func _process(d: float) -> void:
	_tempo += d
	var k := 0.55 + 0.45 * sin(_tempo * 4.0)
	for an in _anelli.get_children():
		var m: StandardMaterial3D = an.material_override
		m.albedo_color.a = 0.45 + 0.5 * k

# ------------------------------------------------------------------ pezzi
func _carta_piana(tex: Texture2D, dim: Vector2, pos: Vector3, spess := 0.03, giro := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new(); b.size = Vector3(dim.x, spess, dim.y)
	mi.mesh = b
	mi.material_override = mat(Color(0.82, 0.84, 0.88), 0.8)
	mi.position = pos + Vector3(0, spess / 2.0, 0)
	mi.rotation.y = giro
	var f := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = dim
	f.mesh = pm; f.material_override = mat_tex(tex); f.position = Vector3(0, spess / 2.0 + 0.003, 0)
	mi.add_child(f)
	_pezzi.add_child(mi)
	return mi

func _base(tipo: String, col: Color, pos: Vector3, scala := 0.62) -> void:
	if due_d or not _modelli.has(tipo):
		var d := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = scala * 0.5; cm.bottom_radius = scala * 0.5; cm.height = 0.08
		d.mesh = cm; d.material_override = mat(col, 0.6); d.position = pos + Vector3(0, 0.04, 0)
		_pezzi.add_child(d)
		var l := Label3D.new()
		l.text = Dati.BASI_NOME[tipo].substr(0, 3).to_upper()
		l.font = UI.font_stretto; l.font_size = 64; l.pixel_size = 0.004
		l.modulate = Color(0.05, 0.06, 0.1); l.outline_size = 0
		l.rotation_degrees = Vector3(-90, 0, 0); l.position = pos + Vector3(0, 0.09, 0)
		_pezzi.add_child(l)
		return
	var zoccolo := MeshInstance3D.new()
	var cz := CylinderMesh.new(); cz.top_radius = scala * 0.56; cz.bottom_radius = scala * 0.6; cz.height = 0.05
	zoccolo.mesh = cz; zoccolo.material_override = mat(col.darkened(0.25), 0.6); zoccolo.position = pos + Vector3(0, 0.025, 0)
	_pezzi.add_child(zoccolo)
	var mi := MeshInstance3D.new()
	mi.mesh = _modelli[tipo]
	mi.material_override = mat(col, 0.55, 0.15)
	mi.scale = Vector3.ONE * scala
	mi.position = pos + Vector3(0, 0.05, 0)
	_pezzi.add_child(mi)

func _team(col: Color, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new(); b.size = Vector3(0.26, 0.26, 0.26)
	mi.mesh = b
	mi.material_override = mat(col, 0.45)
	mi.position = pos + Vector3(0, 0.13, 0)
	mi.rotation.y = 0.35
	_pezzi.add_child(mi)

func aggiorna(S: Dictionary) -> void:
	_S = S
	imposta_era(int(S.era))
	for c in _pezzi.get_children(): c.queue_free()
	_plance(S)
	var tb: Dictionary = Dati.tab(era)
	# offerte e mazzo
	for i in 4:
		var id: String = S.offerte[i]
		if id != "":
			_carta_piana(UI.carta(id), Vector2(2.5, 3.5), mondo(tb.offerte[i][0], tb.offerte[i][1], 0.06), 0.02)
	# tessere, basi
	for sid in S.siti:
		var st: Dictionary = Dati.sito(era, sid)
		var ss: Dictionary = S.siti[sid]
		for i in ss.t.size():
			var k: int = int(ss.t[i])
			var p := pos_casella(sid, i, 0.055)
			if k >= 0:
				# nelle prime due ere le caselle del tabellone sono rombi: la tessera segue la scritta "e1/e2/e3", girata di 45 gradi
				var tess := _carta_piana(UI.img("res://assets/img/tessere/%d.webp" % k), Vector2(0.98, 0.98), p, 0.04, -PI / 4.0 if era < 3 else 0.0)
				if ss.sf[i]: tess.get_child(0).material_override = _sbiadito(k)
			var lista: Array = ss.b[i]
			for j in lista.size():
				var b: Dictionary = lista[j]
				var pb: Vector3
				if st.caselle.is_empty(): pb = mondo(st.x, st.y, 0.055) + Vector3(0.0, 0, 0.0)
				else: pb = p + Vector3(0.22 + 0.5 * j, 0.045, -0.22)
				_base(b.tipo, Dati.COLORI[int(S.giocatori[int(b.g)].colore)], pb, (0.44 if era == 3 else 0.52) if not st.caselle.is_empty() else 0.6)
	# colonie
	for reg in S.colonie:
		var col: Dictionary = S.colonie[reg]
		var st2: Dictionary = Dati.sito(3, reg)
		var pc := mondo(st2.x + 62, st2.y - 62, 0.06)
		_carta_piana(UI.img("res://assets/img/colonie/%s.png" % Dati.colonie[col.nome].img), Vector2(1.0, 0.86), pc, 0.05)
		var segno := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = 0.13; cm.bottom_radius = 0.13; cm.height = 0.06
		segno.mesh = cm; segno.material_override = mat(Dati.COLORI[int(S.giocatori[int(col.g)].colore)], 0.5)
		segno.position = pc + Vector3(0.42, 0.09, -0.36)
		_pezzi.add_child(segno)
	# segnalini Oltre
	if tb.sito.has("oltre"):
		for i in S.oltre_disp.size():
			_carta_piana(UI.img("res://assets/img/oltre_%d.png" % int(S.oltre_disp[i])), Vector2(0.7, 0.7), pos_sito("oltre", 0.06) + Vector3(-0.8 - 0.75 * i, 0, 0.75), 0.04)
	# team: raggruppati per sito
	var per_posto := {}
	for ti in S.team.size():
		var t: Dictionary = S.team[ti]
		if t.sito == "" or t.get("fuori", false): continue
		var chiave := "%s/%d" % [t.sito, int(t.pista)]
		if not per_posto.has(chiave): per_posto[chiave] = []
		per_posto[chiave].append(ti)
	for chiave in per_posto:
		var lista2: Array = per_posto[chiave]
		for n in lista2.size():
			var ti2: int = lista2[n]
			var t2: Dictionary = S.team[ti2]
			var st3: Dictionary = Dati.sito(era, t2.sito)
			var base_p: Vector3
			if int(t2.pista) > 0 and st3.has("pista"):
				var c: Array = st3.pista[3 - int(t2.pista)]
				base_p = mondo(c[0], c[1], 0.055)
			elif S.siti[t2.sito].rec == ti2:
				base_p = pos_casella(t2.sito, 0, 0.1) + Vector3(-0.22, 0, 0.2)
			else:
				base_p = mondo(st3.x, st3.y, 0.055)
				if st3.tipo == "casa": base_p += Vector3(0.9, 0, 0.5)
			var off := Vector3((n % 3) * 0.3 - 0.3 * mini(2, lista2.size() - 1) / 2.0, 0, (n / 3) * 0.3)
			_team(Dati.COLORI[int(S.giocatori[int(t2.g)].colore)], base_p + off)
	evidenzia(_evidenziati)

func _sbiadito(k: int) -> StandardMaterial3D:
	var m: StandardMaterial3D = mat_tex(UI.img("res://assets/img/tessere/%d.webp" % k)).duplicate()
	m.albedo_color = Color(0.5, 0.5, 0.55)
	return m


# ------------------------------------------------------------------ Scheda del Business e Plancia laterale
const SCHEDA_W := 12.0          # larghezza della Scheda del Business sul tavolo
const LATERALE_W := 12.5        # lato della Plancia laterale
const RIGHE_Y := [190, 286, 382, 478, 574, 671, 768]                     # righe dei contratti (pixel della scheda 1210x935)
const PREMI_X := [[490, 500, 504, 508, 506, 496, 489], [772, 784, 788, 792, 786, 781, 771], [1052, 1062, 1068, 1070, 1066, 1058, 1052]]
const SEGNALINO_X := [190, 195, 198, 200, 198, 193, 187]
const SLOT_PROG := {"massa": [0, 0], "efficienza": [1, 0], "empatia": [0, 1], "focus": [1, 1], "radiazioni": [0, 2], "quantistica": [1, 2],
	"campi": [0, 3], "rete": [1, 3], "tolleranza": [2, 0], "ibridi": [3, 0], "socio": [2, 1], "figli": [3, 1],
	"trasmettitore": [2, 2], "salto": [3, 2], "materia": [2, 3], "trasferimento": [3, 3]}

func centro_scheda() -> Vector3:
	return Vector3(lato * U / 2.0 + 0.7 + SCHEDA_W / 2.0, 0, -lato * U / 2.0 + SCHEDA_W * 935.0 / 1210.0 / 2.0)

func centro_laterale() -> Vector3:
	return Vector3(-lato * U / 2.0 - 0.7 - LATERALE_W / 2.0, 0, -lato * U / 2.0 + LATERALE_W / 2.0)

func _su_scheda(px: float, py: float, su := 0.0) -> Vector3:
	var k := SCHEDA_W / 1210.0
	return centro_scheda() + Vector3((px - 605.0) * k, su, (py - 467.5) * k)

func _su_laterale(px: float, py: float, su := 0.0) -> Vector3:
	var k := LATERALE_W / 1870.0
	return centro_laterale() + Vector3((px - 935.0) * k, su, (py - 935.0) * k)

func _pos_profitto(n: int) -> Vector2:
	n = n % 50
	var f := 1210.0 / 1200.0
	var p: Vector2
	if n <= 14: p = Vector2(55 + 75 * n, 50)
	elif n <= 24: p = Vector2(1113, 125 + 75 * (n - 15))
	elif n <= 39: p = Vector2(1105 - 75 * (n - 25), 878)
	else: p = Vector2(55, 800 - 75 * (n - 40))
	return p * f

func _plancia(tex: Texture2D, dim: Vector2, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new(); b.size = Vector3(dim.x, 0.08, dim.y)
	mi.mesh = b; mi.material_override = mat(Color(0.05, 0.06, 0.09))
	mi.position = pos + Vector3(0, -0.04, 0)
	var f := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = dim
	f.mesh = pm; f.material_override = mat_tex(tex); f.position = Vector3(0, 0.042, 0)
	mi.add_child(f)
	_pezzi.add_child(mi)

func _disco(col: Color, pos: Vector3, r := 0.26, h := 0.07) -> void:
	var d := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = r; cm.bottom_radius = r; cm.height = h
	d.mesh = cm; d.material_override = mat(col, 0.55)
	d.position = pos + Vector3(0, h / 2.0, 0)
	_pezzi.add_child(d)

func _plance(S: Dictionary) -> void:
	var n: int = S.giocatori.size()
	var quale := "12" if n <= 2 else "34"
	_plancia(UI.img("res://assets/img/scheda_%s.jpg" % quale), Vector2(SCHEDA_W, SCHEDA_W * 935.0 / 1210.0), centro_scheda())
	_plancia(UI.img("res://assets/img/laterale.jpg"), Vector2(LATERALE_W, LATERALE_W), centro_laterale())
	var arancio := Color(0.93, 0.52, 0.16)
	# segnalini dei contratti completati: nel cerchio di partenza o sull'ultimo contratto completato
	for r in 7:
		var e: int = int(S.contr[r])
		var p: Vector3
		if e <= 0: p = _su_scheda(SEGNALINO_X[r], RIGHE_Y[r], 0.0)
		else: p = _su_scheda(PREMI_X[e - 1][r] - 4, RIGHE_Y[r], 0.0)
		_disco(arancio, p, 0.3, 0.08)
	# team della Competizione sui contratti (solitario)
	for r in S.get("comp_contr", []):
		_team(Dati.COLORI[int(S.giocatori[int(S.comp)].colore)], _su_scheda(PREMI_X[int(S.era) - 1][int(r)] - 120, RIGHE_Y[int(r)], 0.0))
	# segnalini del profitto sulla pista
	var per_casella := {}
	for g in n:
		var v: int = int(S.giocatori[g].profitto)
		var k: int = v % 50
		var gia: int = int(per_casella.get(k, 0))
		per_casella[k] = gia + 1
		var q := _pos_profitto(k)
		_disco(Dati.COLORI[int(S.giocatori[g].colore)], _su_scheda(q.x, q.y, 0.075 * gia), 0.24, 0.07)
		if v >= 50:
			var l := Label3D.new(); l.text = "+50"; l.font_size = 40; l.pixel_size = 0.004
			l.rotation_degrees = Vector3(-90, 0, 0); l.position = _su_scheda(q.x, q.y, 0.075 * gia + 0.09)
			l.modulate = Color.WHITE; l.outline_size = 8
			_pezzi.add_child(l)
	# carte Progresso ancora disponibili sulla Plancia laterale (quella con il premio sopra)
	var prima := {}
	for id in S.get("prog_disp", []):
		var c: Dictionary = Dati.progresso[id]
		if not prima.has(c.chiave) or int(c.premio) > int(Dati.progresso[prima[c.chiave]].premio): prima[c.chiave] = id
	var f := 1870.0 / 1200.0
	for chiave in prima:
		if not SLOT_PROG.has(chiave): continue
		var sl: Array = SLOT_PROG[chiave]
		var cx: float = [167.0, 432.0, 767.0, 1032.0][int(sl[0])] * f
		var cy: float = [105.0, 297.0, 484.0, 670.0][int(sl[1])] * f
		_carta_piana(UI.img("res://assets/img/progresso/%02d.webp" % int(Dati.progresso[prima[chiave]].img)),
			Vector2(250.0 * f * LATERALE_W / 1870.0, 178.0 * f * LATERALE_W / 1870.0), _su_laterale(cx, cy, 0.0), 0.03)
	# colonie ancora disponibili, sotto la Plancia laterale
	var col_disp: Array = S.get("col_disp", [])
	for i in col_disp.size():
		var cpos := centro_laterale() + Vector3(-LATERALE_W / 2.0 + 0.75 + (i % 10) * 1.22, 0.0, LATERALE_W / 2.0 + 0.8 + (i / 10) * 1.1)
		_carta_piana(UI.img("res://assets/img/colonie/%s.png" % Dati.colonie[col_disp[i]].img), Vector2(1.1, 0.95), cpos, 0.05)

## Inquadra una delle plance accanto al tabellone.
func guarda(cosa: String) -> void:
	bersaglio = centro_scheda() if cosa == "contratti" else centro_laterale()
	imb = 0.0
	var grande := cosa != "contratti"
	if due_d: dist = 18.0 if grande else 14.0
	else:
		incl = 1.32
		dist = 22.0 if grande else 17.0
	_metti_camera()
