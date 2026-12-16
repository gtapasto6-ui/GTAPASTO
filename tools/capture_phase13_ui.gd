extends SceneTree
## GTA PASTO — Fase 13: Captura 8 vistas de UI (carga, HUD dia/noche, pausa, ajustes, mapa completo, mision, vehiculo).
## Uso: godot --path . --rendering-method gl_compatibility --resolution 1280x720 --script res://tools/capture_phase13_ui.gd -- <out_dir> <prefix>

func _initialize() -> void:
	call_deferred("_run")

func _save_shot(path: String) -> void:
	for _i in 6:
		await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(path)
	print("[cap_p13] Saved ", path)

func _run() -> void:
	var uargs := OS.get_cmdline_user_args()
	var out_dir := uargs[0] if uargs.size() > 0 else "/home/johanxinho/GTAPASTO/docs/evidence/phase13_before"
	var prefix := uargs[1] if uargs.size() > 1 else "before"
	DirAccess.make_dir_recursive_absolute(out_dir)

	var w: Node = load("res://main.tscn").instantiate()
	root.add_child(w)
	# 1) Captura pantalla de carga mientras el mundo aun carga
	for _f in 12:
		await process_frame
	await _save_shot("%s/%s_01_loading.png" % [out_dir, prefix])

	var guard := 0
	while not w.listo and guard < 3600:
		await process_frame
		guard += 1
	if not w.listo:
		push_error("Mundo no cargo a tiempo")
		quit(1)
		return

	GraphicsProfiles.apply(w, 1)
	w.daynight.day_minutes = 99999.0
	w.daynight.hour = 10.5
	w.weather.set_state(0, true)
	w.terrain.ensure_area_loaded(Vector2.ZERO, 2)
	w.city.ensure_area_loaded(Vector2.ZERO, 1)
	w.slices.ensure_slice_loaded("centro_historico")
	w.player.global_position = Vector3(5.0, Ground.h(5.0, 14.0) + 0.8, 14.0)
	w.car.global_position = Vector3(-6.0, Ground.h(-6.0, 14.0) + 0.6, 14.0)
	w.rig.yaw = 0.0
	w.rig.elevation = 0.18
	w.rig.snap_to_target(false)
	w.daynight._process(0.016)
	for _i in 20:
		await process_frame

	# 2) HUD en juego (dia, a pie, minimapa + dinero + reloj + vida)
	await _save_shot("%s/%s_02_hud_day.png" % [out_dir, prefix])

	# 3) HUD nocturno + notificacion + aviso contextual
	w.daynight.hour = 21.0
	w.daynight._process(0.016)
	w.slices.set_night_factor(w.daynight.night)
	w._show_toast("Nuevo barrio descubierto: CENTRO HISTÓRICO (2/451)")
	if w.hud != null and w.hud.lbl_prompt != null:
		w.hud.lbl_prompt.text = "[E] Entrar a Tienda Don Hernando"
		w.hud.lbl_prompt.visible = true
	await _save_shot("%s/%s_03_hud_night_toast.png" % [out_dir, prefix])

	# 4) Mision activa + GPS
	w.daynight.hour = 11.0
	w.daynight._process(0.016)
	w.slices.set_night_factor(w.daynight.night)
	w.gps.set_dest(Vector2(1268.2, -601.2), "Hospital Civil de Pasto")
	if w.missions != null:
		w.missions.toggle()
	await _save_shot("%s/%s_04_mission_gps.png" % [out_dir, prefix])

	# 5) Conduciendo vehiculo (velocimetro + HUD de carro)
	if w.in_car == false:
		w.player.global_position = w.car.global_position + Vector3(1.5, 0.2, 0.0)
		w._toggle_car()
		w.car.speed = 14.5
	for _i in 12:
		await process_frame
	await _save_shot("%s/%s_05_vehicle_hud.png" % [out_dir, prefix])

	# 6) Menu de pausa
	if w.pause_menu != null:
		w.pause_menu.open_menu()
	await _save_shot("%s/%s_06_pause_menu.png" % [out_dir, prefix])

	# 7) Pestana de Ajustes
	if w.pause_menu != null and w.pause_menu._tabs != null:
		w.pause_menu._tabs.current_tab = w.pause_menu._tabs.get_tab_count() - 1
	await _save_shot("%s/%s_07_settings.png" % [out_dir, prefix])
	if w.pause_menu != null:
		w.pause_menu.close_menu()

	# 8) Mapa completo
	if w.gps != null:
		w.gps._toggle_map()
	await _save_shot("%s/%s_08_full_map.png" % [out_dir, prefix])

	quit(0)
