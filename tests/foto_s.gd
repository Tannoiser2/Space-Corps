extends SceneTree
## Fotografie del solitario: menu, partita contro la Competizione, fine.
var main
var cart := "/tmp/foto_s"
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
	main.opz.n = 1; main.opz.tipi = ["locale", "ia", "ia", "ia"]
	main._menu()
	await scatta("01_menu", 20)
	seed(3)
	main._nuova()
	await scatta("02_inizio", 20)
	await _gioca_fino(func(): return main.S.era == 2 and main.S.turni > 70 and main.S.attesa.tipo == "azione")
	main._dopo()
	await scatta("03_cercatori", 20)
	await _gioca_fino(func(): return main.S.era == 3 and main.S.colonie.size() >= 2 and main.S.attesa.tipo == "azione")
	main._dopo()
	await scatta("04_viaggiatori", 20)
	await _gioca_fino(func(): return false)
	main._dopo()
	main._punteggi()
	await scatta("05_fine", 20)
	quit()
