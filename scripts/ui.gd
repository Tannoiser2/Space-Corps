class_name UI
## Stile dell'interfaccia: spazio profondo, pannelli blu notte con bordi azzurro ghiaccio,
## Audiowide per i titoli (come il logo del gioco) ed Exo 2 per i testi.

static var font_titoli: Font
static var font_testo: Font
static var font_grassetto: Font
static var font_stretto: Font
static var cache := {}

const GHIACCIO := Color(0.55, 0.82, 0.98)
const CHIARO := Color(0.90, 0.93, 0.98)
const SCURO := Color(0.03, 0.05, 0.09)
const PANNELLO := Color(0.06, 0.09, 0.16, 0.94)
const PANNELLO2 := Color(0.10, 0.14, 0.24, 0.96)
const BORDO := Color(0.30, 0.48, 0.70)
const ROSSO := Color(0.86, 0.20, 0.22)
const ORO := Color(0.98, 0.80, 0.30)
const GRIGIO := Color(0.60, 0.66, 0.76)
const VERDE := Color(0.42, 0.72, 0.36)
const LILLA := Color(0.80, 0.78, 0.88)
const COL_AZ := {"movimento": Color(0.41, 0.67, 0.33), "esplorazione": Color(0.16, 0.54, 0.82), "costruzione": Color(0.94, 0.58, 0.17),
	"produzione": Color(0.92, 0.82, 0.22), "ricerca": Color(0.67, 0.30, 0.45), "genetica": Color(0.70, 0.64, 0.46), "rivelazione": Color(0.30, 0.28, 0.25),
	"progresso": Color(0.35, 0.45, 0.62), "speciale": Color(0.50, 0.55, 0.60), "colonizza": Color(0.55, 0.42, 0.75), "passa": Color(0.36, 0.38, 0.44)}

static func prepara() -> void:
	if font_titoli == null:
		font_titoli = load("res://assets/font/Audiowide-Regular.ttf")
		var base: FontFile = load("res://assets/font/Exo2.ttf")
		var m := FontVariation.new(); m.base_font = base; m.variation_opentype = {"wght": 500}
		var b := FontVariation.new(); b.base_font = base; b.variation_opentype = {"wght": 750}
		font_testo = m; font_grassetto = b
		font_stretto = load("res://assets/font/SairaCondensed-SemiBold.ttf")

static func tema() -> Theme:
	prepara()
	var t := Theme.new()
	t.default_font = font_testo
	t.default_font_size = 22
	return t

static func img(percorso: String) -> Texture2D:
	if not cache.has(percorso):
		cache[percorso] = load(percorso) if ResourceLoader.exists(percorso) else null
	return cache[percorso]

static func carta(id: String) -> Texture2D:
	return img("res://assets/img/carte/%s.webp" % id)

static func riquadro(col: Color, bordo := Color(0, 0, 0, 0), spess := 0, raggio := 8, margine := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.border_color = bordo
	s.set_border_width_all(spess)
	s.set_corner_radius_all(raggio)
	s.set_content_margin_all(margine)
	s.anti_aliasing = true
	return s

## Pannello «da plancia di comando»: angoli smussati, bordo luminoso sottile.
static func stile_pannello(col := PANNELLO, bordo := BORDO, margine := 12) -> StyleBoxFlat:
	var s := riquadro(col, bordo, 2, 4, margine)
	s.corner_radius_top_left = 14
	s.corner_radius_bottom_right = 14
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 6
	return s

static func testo(t: String, px := 22, col := CHIARO, titolo := false) -> Label:
	prepara()
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", font_titoli if titolo else font_testo)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func grassetto(t: String, px := 22, col := CHIARO) -> Label:
	var l := testo(t, px, col)
	l.add_theme_font_override("font", font_grassetto)
	return l

## Testo che va a capo: ha sempre una larghezza minima, cosi' non si schiaccia in colonna.
static func paragrafo(t: String, larghezza: float, px := 20, col := CHIARO) -> Label:
	var l := testo(t, px, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = larghezza
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func bottone(t: String, azione: Callable, larg := 200.0, px := 22, col := BORDO) -> Button:
	prepara()
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(larg, px * 2.1)
	b.add_theme_font_override("font", font_grassetto)
	b.add_theme_font_size_override("font_size", px)
	var chiaro: bool = col.get_luminance() > 0.55
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, SCURO if chiaro else Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.52, 0.56))
	var n := riquadro(col.darkened(0.15), col.lightened(0.35), 2, 4, 8)
	n.corner_radius_top_left = 12; n.corner_radius_bottom_right = 12
	var h: StyleBoxFlat = n.duplicate(); h.bg_color = col.lightened(0.12)
	var p: StyleBoxFlat = n.duplicate(); p.bg_color = col.darkened(0.35)
	var d: StyleBoxFlat = n.duplicate(); d.bg_color = Color(0.16, 0.18, 0.22); d.border_color = Color(0.3, 0.32, 0.36)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("disabled", d)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if azione.is_valid():
		b.pressed.connect(azione)
	return b

static func pannello(col := PANNELLO, bordo := BORDO, margine := 12) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", stile_pannello(col, bordo, margine))
	return p

static func immagine(tex: Texture2D, dim: Vector2, azione := Callable()) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = tex
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.custom_minimum_size = dim
	b.focus_mode = Control.FOCUS_NONE
	if azione.is_valid():
		b.pressed.connect(azione)
	else:
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

static func riga(sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

static func colonna(sep := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

static func spazio(w := 0.0, h := 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if w == 0.0 and h == 0.0:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c

## Dischetto colorato (segnaposto del giocatore, cubi, ecc.) disegnato, senza caratteri speciali.
static func disco(col: Color, lato := 22.0, quadrato := false) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(lato, lato)
	var s := riquadro(col, col.lightened(0.5), 2, 3 if quadrato else int(lato / 2), 0)
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p

static func svuota(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()
