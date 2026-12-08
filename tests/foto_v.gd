extends SceneTree
## Fotografie di Ventures: menu, regole di un HQ, plancia, scelte e punteggio finale.
var main
var cart := "/tmp/foto_v"
var pref := ""

func _init() -> void:
	var arg := OS.get_cmdline_user_args()
	var dim := Vector2i(1920, 1080)
	if arg.size() > 0:
		var p := arg[0].split("x"); dim = Vector2i(int(p[0]), int(p[1]))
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

func _gioca_fino(cond: Callable, mx := 8000) -> void:
	var k := 0
	while not main.S.finita and k < mx and not cond.call():
		k += 1
		Motore.applica(main.S, IA.scegli(main.S, Motore.mosse(main.S)))

func _giro() -> void:
	for i in 10: await process_frame
	main.opz.n = 4; main.opz.ventures = true; main.opz.hq = [10, 13, 0, 0]
	main.opz.tipi = ["locale", "ia", "ia", "ia"]
	main._menu()
	await scatta("01_menu", 20)
	main._mostra_hq(13)
	await scatta("02_regole", 10)
	main._chiudi_finestra()
	seed(7)
	main._nuova()
	await scatta("03_inizio", 20)
	await _gioca_fino(func(): return main.S.attesa != null and main.S.attesa.tipo == "scelta" and int(main.S.attesa.g) == 0)
	main._dopo()
	await scatta("04_scelta", 20)
	await _gioca_fino(func(): return main.S.era == 2 and main.S.turni > 90 and main.S.attesa.tipo == "azione" and int(main.S.attesa.g) == 0)
	main._dopo()
	await scatta("05_cercatori", 20)
	main._plancia(0)
	await scatta("06_plancia", 10)
	main._chiudi_finestra()
	await _gioca_fino(func(): return main.S.attesa != null and main.S.attesa.tipo == "scelta" and main.S.attesa.scopo == "punteggio" and int(main.S.attesa.g) == 0)
	main._dopo()
	await scatta("07_punteggio_scelta", 20)
	await _gioca_fino(func(): return false)
	main._dopo()
	main._punteggi()
	await scatta("08_fine", 20)
	quit()
