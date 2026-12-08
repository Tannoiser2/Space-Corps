extends SceneTree
## Prova a caso l'interfaccia come farebbe un giocatore: tocca carte, siti e pulsanti finche' la partita finisce.
## Uso: xvfb-run godot --path . -s tests/umano.gd -- LARGxALT [foto]
var main
var passi := 0

func _init() -> void:
	var arg := OS.get_cmdline_user_args()
	var dim := Vector2i(1920, 1080)
	if arg.size() > 0:
		var p := arg[0].split("x"); dim = Vector2i(int(p[0]), int(p[1]))
	root.size = dim
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	seed(5)
	_giro(arg[1] if arg.size() > 1 else "")

func _bottoni(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c is BaseButton and c.visible and not c.disabled: out.append(c)
		_bottoni(c, out)

func _giro(foto: String) -> void:
	for i in 10: await process_frame
	main.opz.n = 3; main.opz.tipi = ["locale", "ia", "ia", "ia"]; main.opz.era_finale = 3
	if OS.get_environment("SOLO") != "": main.opz.n = 1
	var hq_env := OS.get_environment("HQ")
	if hq_env != "":
		main.opz.ventures = true
		main.opz.hq = [int(hq_env), 0, 0, 0]
	main._nuova()
	var fermo := 0
	var ultimo_turno := -1
	var scattate := 0
	while not main.S.finita and passi < 30000:
		passi += 1
		await process_frame
		if main.S.attesa == null: continue
		if not main.mio_turno():
			main.ia_timer = 0.0
			continue
		var a: Dictionary = main.S.attesa
		if a.tipo != "azione":
			var bb: Array = []
			var sc = main.sopra.get_node_or_null("scelta")
			if sc != null: _bottoni(sc, bb)
			if bb.is_empty():
				fermo += 1
				if fermo > 300:
					print("BLOCCATO su scelta ", a.tipo); break
				continue
			fermo = 0
			bb[randi() % bb.size()].pressed.emit()
			continue
		var fin = main.sopra.get_node_or_null("finestra")
		if fin != null:
			var fb: Array = []
			_bottoni(fin, fb)
			fb[randi() % fb.size()].pressed.emit()
			continue
		var caso := randf()
		var mano: Array = main.S.giocatori[main.vista_g].mano
		if foto != "" and scattate < 6 and (not main.in_attesa.is_empty() or main.team_sel >= 0) and randf() < 0.2:
			for i in 6: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/umano_%d.png" % [foto, scattate]); scattate += 1
		if caso < 0.22 and not mano.is_empty():
			main._tocca_carta(mano[randi() % mano.size()])
		elif caso < 0.6:
			var siti: Array = Dati.tab(int(main.S.era)).siti
			var ev: Array = main.tavolo._evidenziati.keys()
			if not ev.is_empty() and randf() < 0.85: main._sito_toccato(ev[randi() % ev.size()])
			else: main._sito_toccato(siti[randi() % siti.size()].id)
		else:
			var bb2: Array = []
			_bottoni(main._azioni, bb2)
			if not bb2.is_empty():
				var b = bb2[randi() % bb2.size()]
				if b.text.begins_with("Passa") and randf() < 0.9: continue
				b.pressed.emit()
		if int(main.S.turni) != ultimo_turno:
			ultimo_turno = int(main.S.turni); fermo = 0
		else:
			fermo += 1
			if fermo > 4000:
				print("BLOCCATO: nessun progresso. sel=", main.sel, " team=", main.team_sel); break
	var pt: Array = []
	for p in main.S.giocatori: pt.append(p.profitto)
	print("fine: ", main.S.finita, " era ", main.S.era, " turni ", main.S.turni, " passi ", passi, " profitti ", pt)
	quit()
