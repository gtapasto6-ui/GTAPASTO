extends SceneTree
## GTA PASTO — Fase 13 (Bloque P2.3): Captura 12 fotos reales 1920x1080 del mundo de Pasto
## para el pool de pantallas de carga estilo GTA V y el fondo del menu principal.

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var uargs := OS.get_cmdline_user_args()
	var out_dir := uargs[0] if uargs.size() > 0 else "/tmp/pasto_loading_pool"
	DirAccess.make_dir_recursive_absolute(out_dir)

	var w: Node = load("res://main.tscn").instantiate()
	root.add_child(w)
	var guard := 0
	while not w.listo and guard < 3600:
		await process_frame
		guard += 1
	if not w.listo:
		quit(1)
		return

	GraphicsProfiles.apply(w, 1) # MEDIO (calidad completa Fase 12)
	w.daynight.day_minutes = 99999.0
	w.hud.visible = false
	w.player.visible = false

	var cam := Camera3D.new()
	cam.fov = 62.0
	cam.near = 0.2
	cam.far = 26000.0
	w.add_child(cam)
	cam.current = true
	w.daynight.rig = cam

	var shots := [
		{"name": "loading_01_plaza_day", "pos": Vector2(0.0, 0.0), "cam": Vector3(6.5, 4.8, 20.5), "look": Vector3(-2.0, 3.6, -6.0), "h": 10.5, "w": 0, "sl": "centro_historico"},
		{"name": "loading_02_plaza_sunset", "pos": Vector2(0.0, 0.0), "cam": Vector3(5.0, 4.5, 19.5), "look": Vector3(-8.0, 6.2, -10.0), "h": 17.4, "w": 0, "sl": "centro_historico"},
		{"name": "loading_03_plaza_night", "pos": Vector2(0.0, 0.0), "cam": Vector3(3.5, 4.2, 18.0), "look": Vector3(0.0, 3.0, -2.0), "h": 21.0, "w": 0, "sl": "centro_historico"},
		{"name": "loading_04_plaza_rain", "pos": Vector2(0.0, 0.0), "cam": Vector3(-5.5, 4.2, 18.5), "look": Vector3(1.5, 2.8, -4.0), "h": 14.5, "w": 3, "sl": "centro_historico"},
		{"name": "loading_05_terminal_pasto", "pos": Vector2(1318.1, 1682.0), "cam": Vector3(-16.0, 5.5, 26.0), "look": Vector3(0.0, 3.5, 0.0), "h": 11.2, "w": 0, "sl": "terminal_pasto"},
		{"name": "loading_06_udenar_torobajo", "pos": Vector2(-1268.6, -2085.5), "cam": Vector3(2.0, 3.2, 11.5), "look": Vector3(-1.0, 2.8, -4.0), "h": 10.2, "w": 0, "sl": "udenar_torobajo"},
		{"name": "loading_07_hospital_civil", "pos": Vector2(1268.2, -601.2), "cam": Vector3(-22.0, 5.5, 16.0), "look": Vector3(0.0, 4.5, 0.0), "h": 16.6, "w": 0, "sl": "hospital_civil"},
		{"name": "loading_08_pandiaco_galeras", "pos": Vector2(-429.0, -1085.0), "cam": Vector3(26.0, 14.0, 24.0), "look": Vector3(-160.0, 18.0, -20.0), "h": 6.8, "w": 1, "sl": ""},
		{"name": "loading_09_centro_calle", "pos": Vector2(-42.0, 24.0), "cam": Vector3(0.0, 5.2, 18.0), "look": Vector3(-18.0, 4.5, -24.0), "h": 15.8, "w": 0, "sl": "centro_historico"},
		{"name": "loading_10_galeras_dusk", "pos": Vector2(-240.0, -320.0), "cam": Vector3(30.0, 24.0, 30.0), "look": Vector3(-320.0, 28.0, -120.0), "h": 17.7, "w": 0, "sl": ""},
		{"name": "loading_11_nueva_aranda", "pos": Vector2(922.0, -1550.0), "cam": Vector3(22.0, 12.0, 26.0), "look": Vector3(-80.0, 8.0, -100.0), "h": 9.2, "w": 0, "sl": ""},
		{"name": "loading_12_valle_atriz_night", "pos": Vector2(140.0, 120.0), "cam": Vector3(18.0, 18.0, 22.0), "look": Vector3(-140.0, 4.0, -120.0), "h": 20.6, "w": 0, "sl": "centro_historico"},
	]

	for s in shots:
		var p: Vector2 = s["pos"]
		w.weather.set_state(int(s["w"]), true)
		w.daynight.hour = float(s["h"])
		w.player.global_position = Vector3(p.x, Ground.h(p.x, p.y) + 0.5, p.y)
		w.terrain.ensure_area_loaded(p, 2)
		w.city.ensure_area_loaded(p, 1)
		if String(s["sl"]) != "":
			w.slices.ensure_slice_loaded(String(s["sl"]))
		var y := Ground.h(p.x, p.y)
		var c: Vector3 = s["cam"]
		var l: Vector3 = s["look"]
		cam.global_position = Vector3(p.x + c.x, Ground.h(p.x + c.x, p.y + c.z) + c.y, p.y + c.z)
		cam.look_at(Vector3(p.x + l.x, y + l.y, p.y + l.z), Vector3.UP)
		w.daynight._process(0.016)
		w.slices.set_night_factor(w.daynight.night)
		for _f in 18:
			if w.toast != null:
				w.toast.visible = false
			await process_frame
		var img := root.get_viewport().get_texture().get_image()
		var dst := out_dir + "/" + String(s["name"]) + ".png"
		img.save_png(dst)
		print("[pool] Saved ", dst)

	quit(0)
