extends SceneTree
## GTA PASTO — Fase 13 (Bloque P4): Captura minimapa circular + mapa Rockstar completo
## (3 niveles de zoom, POIs categorizados, busqueda, filtros, rutas alternativas, marcador y preview fotografico).

func _initialize() -> void:
	call_deferred("_run")

func _save_shot(path: String) -> void:
	for _i in 8:
		await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(path)
	print("[cap_p4] Saved ", path)

func _run() -> void:
	var uargs := OS.get_cmdline_user_args()
	var out_dir := uargs[0] if uargs.size() > 0 else "/home/johanxinho/GTAPASTO/docs/evidence/phase13_p4"
	var demo_mode := (uargs.size() > 1 and uargs[1] == "video")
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

	GraphicsProfiles.apply(w, 1)
	w.daynight.day_minutes = 99999.0
	w.daynight.hour = 10.5
	w.daynight._process(0.016)
	w.slices.set_night_factor(0.0)
	w.player.global_position = Vector3(0.0, Ground.h(0.0, 12.5) + 0.5, 12.5)
	w.rig.snap_to_target(false)

	# Traza ruta a Hospital Civil de Pasto (genera ruta principal + alternativas)
	w.gps.set_dest(Vector2(1232.0, -601.5), "Hospital Civil de Pasto")
	w.gps.add_custom_marker(Vector2(-1266.0, -2078.0), "Campus Torobajo")
	for _f in 12:
		await process_frame

	if demo_mode:
		# Secuencia animada para grabar map_navigation.mp4
		for _a in 25:
			await process_frame
		w.gps.toggle_map()
		for _b in 25:
			await process_frame
		w.gps._full.target_zoom = 0.34
		for _c in 45:
			await process_frame
		w.gps._full.target_zoom = 1.45
		w.gps._full.center = Vector2(300.0, -200.0)
		if w.gps.routes_alt.size() > 1:
			w.gps.select_route(1)
			w.gps._refresh_route_panel()
		for _d in 55:
			await process_frame
		w.gps.show_poi_preview(w.gps.pois[0])
		for _e in 45:
			await process_frame
		w.gps.toggle_map()
		for _g in 25:
			await process_frame
		quit(0)
		return

	# 1) Minimapa circular dia con ruta activa
	await _save_shot("%s/p4_01_minimap_day_route.png" % out_dir)

	# 2) Minimapa circular noche
	w.daynight.hour = 21.5
	w.daynight._process(0.016)
	w.slices.set_night_factor(w.daynight.night)
	await _save_shot("%s/p4_02_minimap_night.png" % out_dir)

	# 3) Mapa completo Rockstar — vista general (zoom 0.30x)
	w.daynight.hour = 11.0
	w.daynight._process(0.016)
	w.gps.toggle_map()
	for _f in 15:
		await process_frame
	w.gps._full.zoom = 0.30
	w.gps._full.target_zoom = 0.30
	w.gps._full.center = Vector2(200.0, -150.0)
	w.gps._full.queue_redraw()
	await _save_shot("%s/p4_03_fullmap_overview.png" % out_dir)

	# 4) Mapa completo — zoom medio (0.85x) + rutas alternativas + preview Hospital Civil
	w.gps._full.zoom = 0.85
	w.gps._full.target_zoom = 0.85
	w.gps._full.center = Vector2(580.0, -280.0)
	w.gps.show_poi_preview(w.gps.pois[2]) # Hospital Civil de Pasto
	w.gps._full.queue_redraw()
	await _save_shot("%s/p4_04_fullmap_mid_routes.png" % out_dir)

	# 5) Mapa completo — zoom alto calles OSM (1.85x) + Plaza de Narino preview
	w.gps._full.zoom = 1.85
	w.gps._full.target_zoom = 1.85
	w.gps._full.center = Vector2(0.0, 12.5)
	w.gps.show_poi_preview(w.gps.pois[0]) # Plaza de Narino
	w.gps._full.queue_redraw()
	await _save_shot("%s/p4_05_fullmap_zoom_streets.png" % out_dir)

	# 6) Busqueda "Terminal" + filtro + preview Terminal de Transportes
	w.gps._search_edit.text = "Terminal"
	w.gps._on_search_changed("Terminal")
	w.gps._full.zoom = 1.05
	w.gps._full.target_zoom = 1.05
	w.gps._full.center = Vector2(1318.1, 1703.0)
	w.gps.show_poi_preview(w.gps.pois[3]) # Terminal de Transportes
	w.gps._full.queue_redraw()
	await _save_shot("%s/p4_06_fullmap_search_filter.png" % out_dir)

	print("[cap_p4] routes_alt=%d custom_markers=%d pois=%d streets=%d" % [
		w.gps.routes_alt.size(), w.gps.custom_markers.size(), w.gps.pois.size(), w.gps.streets.size()
	])
	quit(0)
