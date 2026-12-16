extends SceneTree
## GTA PASTO — Fase 12: Capturas deterministicas 8 zonas/horas antes y despues (GPU real, 1280x720, MEDIO).
## Uso:
##   godot --path . --rendering-method gl_compatibility --resolution 1280x720 \
##     --script res://tools/capture_phase12_qa.gd -- <out_dir> <prefix> [profile=1]

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var uargs := OS.get_cmdline_user_args()
	var out_dir := uargs[0] if uargs.size() > 0 else "/home/johanxinho/GTAPASTO/docs/evidence/phase12_before"
	var prefix := uargs[1] if uargs.size() > 1 else "before"
	var prof := int(uargs[2]) if uargs.size() > 2 else 1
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

	GraphicsProfiles.apply(w, prof)
	w.daynight.day_minutes = 99999.0
	w.hud.visible = false
	w.player.visible = false

	var cam := Camera3D.new()
	cam.fov = 64.0
	cam.near = 0.2
	cam.far = 26000.0
	w.add_child(cam)
	cam.current = true
	w.daynight.rig = cam

	var shots := [
		{"file": "%s_plaza_day.png" % prefix, "pos": Vector2(0.0, 0.0), "cam_off": Vector3(6.5, 4.8, 20.5), "look_off": Vector3(-2.0, 3.6, -6.0), "hour": 10.5, "weather": 0, "slice": "centro_historico"},
		{"file": "%s_plaza_sunset.png" % prefix, "pos": Vector2(0.0, 0.0), "cam_off": Vector3(5.0, 4.5, 19.5), "look_off": Vector3(-8.0, 6.2, -10.0), "hour": 17.4, "weather": 0, "slice": "centro_historico"},
		{"file": "%s_plaza_night.png" % prefix, "pos": Vector2(0.0, 0.0), "cam_off": Vector3(3.5, 4.2, 18.0), "look_off": Vector3(0.0, 3.0, -2.0), "hour": 21.0, "weather": 0, "slice": "centro_historico"},
		{"file": "%s_plaza_rain.png" % prefix, "pos": Vector2(0.0, 0.0), "cam_off": Vector3(-5.5, 4.2, 18.5), "look_off": Vector3(1.5, 2.8, -4.0), "hour": 14.5, "weather": 3, "slice": "centro_historico"},
		{"file": "%s_terminal_pasto.png" % prefix, "pos": Vector2(1318.1, 1682.0), "cam_off": Vector3(-16.0, 5.5, 26.0), "look_off": Vector3(0.0, 3.5, 0.0), "hour": 11.2, "weather": 0, "slice": "terminal_pasto"},
		{"file": "%s_udenar_torobajo.png" % prefix, "pos": Vector2(-1268.6, -2085.5), "cam_off": Vector3(2.0, 3.2, 11.5), "look_off": Vector3(-1.0, 2.8, -4.0), "hour": 10.2, "weather": 0, "slice": "udenar_torobajo"},
		{"file": "%s_hospital_civil.png" % prefix, "pos": Vector2(1268.2, -601.2), "cam_off": Vector3(-22.0, 5.5, 16.0), "look_off": Vector3(0.0, 4.5, 0.0), "hour": 16.6, "weather": 0, "slice": "hospital_civil"},
		{"file": "%s_pandiaco_galeras.png" % prefix, "pos": Vector2(-429.0, -1085.0), "cam_off": Vector3(26.0, 14.0, 24.0), "look_off": Vector3(-160.0, 18.0, -20.0), "hour": 6.8, "weather": 1, "slice": ""},
	]

	for s in shots:
		var p: Vector2 = s["pos"]
		w.weather.set_state(int(s["weather"]), true)
		w.daynight.hour = float(s["hour"])
		w.player.global_position = Vector3(p.x, Ground.h(p.x, p.y) + 0.5, p.y)
		w.terrain.ensure_area_loaded(p, 2)
		w.city.ensure_area_loaded(p, 1)
		if String(s["slice"]) != "":
			w.slices.ensure_slice_loaded(String(s["slice"]))
		var y := Ground.h(p.x, p.y)
		var c_off: Vector3 = s["cam_off"]
		var l_off: Vector3 = s["look_off"]
		cam.global_position = Vector3(p.x + c_off.x, Ground.h(p.x + c_off.x, p.y + c_off.z) + c_off.y, p.y + c_off.z)
		cam.look_at(Vector3(p.x + l_off.x, y + l_off.y, p.y + l_off.z), Vector3.UP)
		w.daynight._process(0.016)
		w.slices.set_night_factor(w.daynight.night)
		for _f in 22:
			if w.toast != null:
				w.toast.visible = false
			await process_frame
		var img := root.get_viewport().get_texture().get_image()
		var dst := out_dir + "/" + String(s["file"])
		img.save_png(dst)
		print("[capture_p12] Saved ", dst)

	quit(0)
