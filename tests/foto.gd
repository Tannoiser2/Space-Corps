extends SceneTree
## Fotografie dell'interfaccia: menu, partita in varie fasi, 3D e 2D.
## Uso: xvfb-run godot --path . -s tests/foto.gd -- LARGxALT cartella
var main
var cart := "/tmp/foto"
var pref := ""

func _init() -> void:
	var arg := OS.get_cmdline_user_args()
	var dim := Vector2i(1920, 1080)
	if arg.size() > 0:
		var p := arg[0].split("x"); dim = Vector2i(int(p[0]), int(p[1]))
	if arg.size() > 1: cart = arg[1]
	pref = "%dx%d" % [dim.x, dim.y]
	DirAccess.make_dir_recursive_absolute(cart)
	root.size = dim
	DisplayServer.window_set_size(dim)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_giro()

func scatta(nome: String, attesa := 10) -> void:
	for i in attesa: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [cart, pref, nome])
	print("foto ", nome)

func _gioca_fino(cond: Callable, mx := 6000) -> void:
	var k := 0
	while not main.S.finita and k < mx and not cond.call():
		k += 1
		var ms := Motore.mosse(main.S)
		Motore.applica(main.S, IA.scegli(main.S, ms))

func _giro() -> void:
	await scatta("01_menu", 20)
	seed(11)
	main.opz.n = 4; main.opz.tipi = ["locale", "ia", "ia", "ia"]
	main._nuova()
	await scatta("02_inizio", 20)
	var S: Dictionary = main.S
	main.sel = [S.giocatori[0].mano[0]]
	main._aggiorna()
	await scatta("03_carta_scelta")
	main.sel = []
	main._sito_toccato("terra")
	await scatta("04_team_scelto")
	# avanti fino a meta' era 1, poi una scelta del giocatore
	await _gioca_fino(func(): return main.S.turni >= 40 and main.S.attesa.tipo == "azione" and int(main.S.attesa.g) == 0)
	main._dopo()
	await scatta("05_meta_marinai", 20)
	main.tavolo.imposta_2d(true); main.due_d = true; main._costruisci_gioco(); main._aggiorna()
	await scatta("06_due_d", 20)
	main.tavolo.imposta_2d(false); main.due_d = false
	main.carte_a_lato = true; main._costruisci_gioco(); main._aggiorna()
	await scatta("07_carte_a_lato", 20)
	main.carte_a_lato = false; main._costruisci_gioco()
	await _gioca_fino(func(): return main.S.attesa.tipo in ["ricerca", "tipo_base"] and int(main.S.attesa.g) == 0)
	main._dopo()
	await scatta("08_scelta", 20)
	await _gioca_fino(func(): return main.S.era == 2 and main.S.fatti_era >= 2 and main.S.attesa.tipo == "azione" and int(main.S.attesa.g) == 0)
	main._dopo()
	await scatta("09_cercatori", 20)
	main._plancia(0)
	await scatta("10_plancia", 10)
	main._chiudi_finestra()
	await _gioca_fino(func(): return main.S.era == 3 and main.S.colonie.size() >= 1 and main.S.attesa.tipo == "azione" and int(main.S.attesa.g) == 0)
	main._dopo()
	await scatta("11_viaggiatori", 20)
	main.tavolo.dist = 9.0; main.tavolo.bersaglio = main.tavolo.pos_sito(main.S.colonie.keys()[0]); main.tavolo.incl = 0.7; main.tavolo._metti_camera()
	await scatta("12_vicino", 10)
	main._mostra_diario()
	await scatta("13_diario", 10)
	main._chiudi_finestra()
	await _gioca_fino(func(): return false)
	main._dopo()
	await scatta("14_fine", 20)
	quit()
