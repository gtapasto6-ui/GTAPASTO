extends SceneTree
## GTA PASTO — Fase 7.2: Benchmark Grafico Real en GPU + QA Visual Automatizado.
## Uso (en sesion grafica X11/Wayland con GPU real, 1280x720):
##   ~/Applications/Godot/Godot_v4.7.2-stable_linux.x86_64 --path . --rendering-method gl_compatibility --resolution 1280x720 --script res://tools/gpu_bench_visual.gd -- /tmp/pasto_gpu_qa 0 25
## Args de usuario:
##   arg0: directorio de salida para capturas PNG y reporte JSON (default /tmp/pasto_gpu_qa)
##   arg1: perfil grafico (0=BAJO, 1=MEDIO, 2=ALTO, 3=ULTRA; default 0)
##   arg2: frames medidos por punto de interes (default 30)

func _initialize() -> void:
	var ua := OS.get_cmdline_user_args()
	var out_dir: String = ua[0] if ua.size() > 0 else "/tmp/pasto_gpu_qa"
	var prof: int = int(ua[1]) if ua.size() > 1 else 0
	var frames_per_spot: int = int(ua[2]) if ua.size() > 2 else 30
	DirAccess.make_dir_recursive_absolute(out_dir)

	var is_headless := DisplayServer.get_name() == "headless"
	var gpu_name := RenderingServer.get_video_adapter_name()
	var gpu_vendor := RenderingServer.get_video_adapter_vendor()
	var win_sz := root.size
	print("[gpu_qa] display=%s | gpu=%s (%s) | window=%s | perfil=%s" % [
		DisplayServer.get_name(), gpu_name, gpu_vendor, str(win_sz), GraphicsProfiles.NAMES[prof]
	])

	var t0 := Time.get_ticks_msec()
	var w = load("res://main.tscn").instantiate()
	root.add_child(w)
	while not w.listo:
		await process_frame
	var boot_ms := Time.get_ticks_msec() - t0
	GraphicsProfiles.apply(w, prof)
	w.daynight.day_minutes = 100000.0
	w.daynight.hour = 10.5
	w.weather.set_state(WeatherSystem.State.PARTLY_CLEAR, true)
	w.hud.lbl_help.visible = false
	print("[gpu_qa] carga_ms=%d | perfil=%s" % [boot_ms, GraphicsProfiles.NAMES[prof]])

	var landmarks := [
		["01_plaza_narino", "Plaza de Nariño / Centro Histórico", Vector2(0.0, 12.5), 0.0],
		["02_teatro_imperial", "Teatro Imperial (Centro Histórico)", Vector2(-100.3, 35.0), PI],
		["03_udenar", "Universidad de Nariño — Torobajo", Vector2(-1266.0, -2078.0), 0.0],
		["04_hospital_civil", "Hospital Civil de Pasto", Vector2(1232.0, -601.5), -PI * 0.5],
		["05_terminal", "Terminal de Transportes de Pasto", Vector2(1318.1, 1703.0), 0.0],
		["06_pandiaco", "Pandiaco", Vector2(-1156.0, -1204.0), 1.1],
		["07_nueva_aranda", "Nueva Aranda", Vector2(1025.0, -1350.0), 0.5],
	]

	var results: Array = []
	var all_fps: Array[float] = []
	var all_frame_ms: Array[float] = []
	var global_min_fps := 9999.0

	for lm in landmarks:
		var slug: String = lm[0]
		var label: String = lm[1]
		var pos2: Vector2 = lm[2]
		var yaw: float = lm[3]
		if w.city.point_in_building(pos2, 0.8) and w.net_walk != null:
			var best_p := pos2
			var best_d := 1e12
			for k in w.net_walk.nodes.keys():
				var pv: Vector2 = w.net_walk.pos(k)
				var dd := pv.distance_squared_to(pos2)
				if dd < best_d and not w.city.point_in_building(pv, 0.5):
					best_d = dd
					best_p = pv
			pos2 = best_p
		w.terrain.ensure_area_loaded(pos2, 2)
		w.city.ensure_area_loaded(pos2, 1)
		if "slices" in w and w.slices != null:
			w.slices.update_for_pos(pos2)
		var y := Ground.h(pos2.x, pos2.y)
		w.player.global_position = Vector3(pos2.x, y + 1.0, pos2.y)
		w.player.velocity = Vector3.ZERO
		w.rig.yaw = yaw
		w.rig.elevation = 0.22
		w.rig.snap_to_target(false)
		w.sectors._check_t = 0.0
		# Estabilizar streaming y warm-up GPU (8 frames)
		for _w in range(8):
			await process_frame

		var total_ms := 0.0
		var min_fps := 9999.0
		var spot_ms: Array[float] = []
		for _f in range(frames_per_spot):
			var fa := Time.get_ticks_usec()
			await process_frame
			var dt_ms := (Time.get_ticks_usec() - fa) / 1000.0
			total_ms += dt_ms
			spot_ms.append(dt_ms)
			all_frame_ms.append(dt_ms)
			var fps_f := 1000.0 / maxf(dt_ms, 0.05)
			min_fps = minf(min_fps, fps_f)
			global_min_fps = minf(global_min_fps, fps_f)
		spot_ms.sort()
		var p99_ms: float = spot_ms[mini(spot_ms.size() - 1, int(floor(spot_ms.size() * 0.99)))]
		var p1_low_fps := 1000.0 / maxf(p99_ms, 0.05)
		var avg_ms := total_ms / float(frames_per_spot)
		var avg_fps := 1000.0 / maxf(avg_ms, 0.05)
		all_fps.append(avg_fps)

		if not is_headless:
			await RenderingServer.frame_post_draw
		var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var pr := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var ob := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
		var tm := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0
		var ram := OS.get_static_memory_usage() / 1048576.0
		if not is_headless:
			root.get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out_dir, GraphicsProfiles.NAMES[prof].to_lower(), slug])

		var rec := {
			"zone": label,
			"slug": slug,
			"avg_fps": snappedf(avg_fps, 0.1),
			"p1_low_fps": snappedf(p1_low_fps, 0.1),
			"min_fps": snappedf(min_fps, 0.1),
			"frame_ms": snappedf(avg_ms, 0.01),
			"draw_calls": dc,
			"primitives": pr,
			"objects": ob,
			"vram_tex_MB": snappedf(tm, 0.1),
			"ram_static_MB": snappedf(ram, 0.1),
			"loaded_sectors": w.city.loaded_sectors.size(),
			"terrain_chunks": w.terrain.loaded_chunks.size(),
			"active_buildings": w.city.active_building_count,
			"active_peds": Pedestrian.active.size(),
		}
		results.append(rec)
		print("[gpu_qa] %-34s | avg=%.1f FPS | 1%%low=%.1f | min=%.1f | %.2f ms | dc=%d | prim=%d | vram=%.1f MB | ram=%.1f MB | sec=%d" % [
			label, avg_fps, p1_low_fps, min_fps, avg_ms, dc, pr, tm, ram, w.city.loaded_sectors.size()
		])

	# Capturas de jugabilidad visual (solo si hay ventana grafica y en perfil BAJO)
	if not is_headless and prof == 0:
		# Lluvia intensa en Plaza de Narino
		w.player.global_position = Vector3(0.0, Ground.h(0.0, 12.5) + 1.0, 12.5)
		w.rig.yaw = 0.0
		w.rig.snap_to_target(false)
		w.weather.set_state(WeatherSystem.State.HEAVY_RAIN, true)
		for _k in range(10):
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("%s/bajo_08_lluvia.png" % out_dir)

		# Atardecer con faroles republicanos en Plaza de Narino
		w.weather.set_state(WeatherSystem.State.PARTLY_CLEAR, true)
		w.daynight.hour = 18.25
		for _k in range(10):
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("%s/bajo_12_atardecer_plaza.png" % out_dir)
		# Noche con iluminacion de Teatro Imperial y Plaza de Narino
		w.daynight.hour = 21.0
		w.player.global_position = Vector3(-100.3, Ground.h(-100.3, 35.0) + 1.0, 35.0)
		w.rig.yaw = PI
		w.rig.snap_to_target(false)
		if "slices" in w and w.slices != null:
			w.slices.update_for_pos(Vector2(-100.3, 35.0))
		for _k in range(10):
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("%s/bajo_13_noche_teatro.png" % out_dir)
		w.daynight.hour = 10.5

		# Niebla
		w.weather.set_state(WeatherSystem.State.FOG, true)
		for _k in range(10):
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("%s/bajo_09_niebla.png" % out_dir)

		# Interior (Tienda Don Hernando)
		w.weather.set_state(WeatherSystem.State.PARTLY_CLEAR, true)
		w.interiors.enter_interior({"id": "qa_tienda", "name": "Tienda Don Hernando", "kind": "tienda", "barrio": "Centro", "pos": Vector2.ZERO})
		for _k in range(6):
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("%s/bajo_10_interior_tienda.png" % out_dir)
		w.interiors.exit_interior(true)
		for _k in range(4):
			await process_frame

		# Menu de pausa
		w.pause_menu.open_menu()
		for _k in range(4):
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("%s/bajo_11_pausa.png" % out_dir)
		w.pause_menu.close_menu()

	var mean_fps := 0.0
	for v in all_fps:
		mean_fps += v
	mean_fps /= maxf(float(all_fps.size()), 1.0)
	all_frame_ms.sort()
	var g_p99_ms: float = all_frame_ms[mini(all_frame_ms.size() - 1, int(floor(all_frame_ms.size() * 0.99)))] if not all_frame_ms.is_empty() else 16.6
	var g_p1_low := 1000.0 / maxf(g_p99_ms, 0.05)
	var summary := {
		"profile": GraphicsProfiles.NAMES[prof],
		"display": DisplayServer.get_name(),
		"gpu": gpu_name,
		"vendor": gpu_vendor,
		"resolution": "%dx%d" % [win_sz.x, win_sz.y],
		"boot_ms": boot_ms,
		"overall_avg_fps": snappedf(mean_fps, 0.1),
		"overall_1pct_low_fps": snappedf(g_p1_low, 0.1),
		"overall_min_fps": snappedf(global_min_fps, 0.1),
		"spots": results,
	}
	var jf := FileAccess.open("%s/report_%s.json" % [out_dir, GraphicsProfiles.NAMES[prof].to_lower()], FileAccess.WRITE)
	if jf != null:
		jf.store_string(JSON.stringify(summary, "\t"))
		jf.close()
	print("[gpu_qa] RESUMEN %s: avg_fps=%.1f | 1pct_low=%.1f | min_fps=%.1f | boot=%d ms" % [
		GraphicsProfiles.NAMES[prof], mean_fps, g_p1_low, global_min_fps, boot_ms
	])
	quit(0)
