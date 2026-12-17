extends SceneTree
## GTA PASTO — Fase 13 (Bloque P2): Captura 3 pantallas de carga distintas estilo GTA V
## + 1 captura de transicion directa al mundo vivo.

func _initialize() -> void:
	call_deferred("_run")

func _save_shot(path: String) -> void:
	for _i in 6:
		await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(path)
	print("[cap_p2] Saved ", path)

func _run() -> void:
	var uargs := OS.get_cmdline_user_args()
	var out_dir := uargs[0] if uargs.size() > 0 else "/home/johanxinho/GTAPASTO/docs/evidence/phase13_p2"
	DirAccess.make_dir_recursive_absolute(out_dir)

	var ls := LoadingScreen.new()
	root.add_child(ls)
	ls.show_slide_for_capture(0, 0, 0.18, "Levantando el terreno de Pasto... 18%")
	await _save_shot("%s/p2_01_loading_plaza_day.png" % out_dir)

	ls.show_slide_for_capture(5, 2, 0.54, "Construyendo sectores del Valle de Atriz... 54%")
	await _save_shot("%s/p2_02_loading_udenar_torobajo.png" % out_dir)

	ls.show_slide_for_capture(9, 5, 0.88, "Sincronizando semáforos, tráfico y buses urbanos... 88%")
	await _save_shot("%s/p2_03_loading_galeras_dusk.png" % out_dir)
	ls.queue_free()

	# Ahora carga real del mundo con transicion fade-out al mundo 3D
	var w: Node = load("res://main.tscn").instantiate()
	root.add_child(w)
	var guard := 0
	while not w.listo and guard < 3600:
		await process_frame
		guard += 1
	# Espera a que termine el fade-out de 0.72 s del LoadingScreen
	for _f in 55:
		await process_frame
	await _save_shot("%s/p2_04_loading_to_world.png" % out_dir)
	quit(0)
