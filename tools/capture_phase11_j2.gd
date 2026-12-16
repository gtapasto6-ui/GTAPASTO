extends SceneTree
## Capturas antes/despues Bloque J2 (GPU real AMD Radeon Vega, 1280x720, perfil MEDIO):
## Uso: godot --path . --rendering-method gl_compatibility --resolution 1280x720 --script res://tools/capture_phase11_j2.gd -- <out_dir> <prefix>

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var uargs := OS.get_cmdline_user_args()
	var out_dir := uargs[0] if uargs.size() > 0 else "/home/johanxinho/GTAPASTO/docs/evidence/phase11_j2"
	var prefix := uargs[1] if uargs.size() > 1 else "before"
	DirAccess.make_dir_recursive_absolute(out_dir)

	var scene: PackedScene = load("res://main.tscn")
	var w: Node = scene.instantiate()
	root.add_child(w)
	var guard := 0
	while not w.listo and guard < 3600:
		await process_frame
		guard += 1
	if not w.listo:
		push_error("Mundo no cargo a tiempo")
		quit(1)
		return

	GraphicsProfiles.apply(w, 1) # MEDIO
	w.daynight.day_minutes = 99999.0
	w.weather.set_state(0, true)
	w.hud.visible = false
	w.player.visible = false

	var cam := Camera3D.new()
	cam.fov = 62.0
	cam.near = 0.2
	cam.far = 2500.0
	w.add_child(cam)
	cam.current = true

	var tl_pos: Vector2 = w.traffic_lights.intersections[0]["pos"] if w.traffic_lights.intersections.size() > 0 else Vector2(-30.0, -20.0)
	var shots := [
		{"file": "%s_01_plaza_day.png" % prefix, "pos": Vector2(0.0, 0.0), "cam_off": Vector3(2.8, 3.8, 15.8), "look_off": Vector3(0.0, 2.8, 0.0), "hour": 10.5, "slice": "centro_historico"},
		{"file": "%s_02_plaza_night.png" % prefix, "pos": Vector2(0.0, 0.0), "cam_off": Vector3(2.8, 3.8, 15.8), "look_off": Vector3(0.0, 2.8, 0.0), "hour": 20.5, "slice": "centro_historico"},
		{"file": "%s_03_udenar_day.png" % prefix, "pos": Vector2(-1268.6, -2085.5), "cam_off": Vector3(0.0, 2.6, 8.2), "look_off": Vector3(0.0, 2.0, 0.0), "hour": 10.5, "slice": "udenar_torobajo"},
		{"file": "%s_04_semaforo_day.png" % prefix, "pos": tl_pos, "cam_off": Vector3(1.5, 3.2, 13.5), "look_off": Vector3(3.8, 3.6, 5.2), "hour": 10.5, "slice": ""},
	]

	for s in shots:
		var p: Vector2 = s["pos"]
		w.daynight.hour = float(s["hour"])
		w.daynight._process(0.016)
		w.player.global_position = Vector3(p.x, Ground.h(p.x, p.y) + 0.5, p.y)
		w.terrain.ensure_area_loaded(p, 2)
		w.city.ensure_area_loaded(p, 1)
		if String(s["slice"]) != "":
			w.slices.ensure_slice_loaded(String(s["slice"]))
		w.slices.set_night_factor(w.daynight.night)
		var y := Ground.h(p.x, p.y)
		var c_off: Vector3 = s["cam_off"]
		var l_off: Vector3 = s["look_off"]
		cam.global_position = Vector3(p.x + c_off.x, Ground.h(p.x + c_off.x, p.y + c_off.z) + c_off.y, p.y + c_off.z)
		cam.look_at(Vector3(p.x + l_off.x, y + l_off.y, p.y + l_off.z), Vector3.UP)
		for _f in 20:
			await process_frame
		var img := root.get_viewport().get_texture().get_image()
		var dst := out_dir + "/" + String(s["file"])
		img.save_png(dst)
		print("[capture_j2] Saved ", dst)

	quit(0)
