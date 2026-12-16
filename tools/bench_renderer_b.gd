extends SceneTree
## GTA PASTO — Bloque B: Benchmark comparativo de Renderer (gl_compatibility vs mobile Vulkan)
## Misma escena (Plaza de Narino), misma hora (10:30 y 17:45 atardecer), mismo perfil MEDIO, 1280x720.

func _initialize() -> void:
	var ua := OS.get_cmdline_user_args()
	var tag: String = ua[0] if ua.size() > 0 else "compat"
	var out_dir: String = ua[1] if ua.size() > 1 else "/tmp/pasto_renderer_b"
	DirAccess.make_dir_recursive_absolute(out_dir)

	var rmethod := RenderingServer.get_current_rendering_method()
	var gpu := RenderingServer.get_video_adapter_name()
	print("[rend_b] START tag=%s method=%s gpu=%s" % [tag, rmethod, gpu])

	var t0 := Time.get_ticks_msec()
	var w = load("res://main.tscn").instantiate()
	root.add_child(w)
	var ticks := 0
	while not w.listo:
		await process_frame
		ticks += 1
		if ticks % 120 == 0:
			print("[rend_b] waiting listo ticks=%d elapsed=%dms" % [ticks, Time.get_ticks_msec() - t0])
	var boot_ms := Time.get_ticks_msec() - t0
	print("[rend_b] listo in %d ms" % boot_ms)

	GraphicsProfiles.apply(w, 1)  # MEDIO
	w.daynight.day_minutes = 100000.0
	w.daynight.hour = 10.5
	w.weather.set_state(WeatherSystem.State.PARTLY_CLEAR, true)
	w.hud.lbl_help.visible = false

	var pos2 := Vector2(0.0, 12.5)
	w.terrain.ensure_area_loaded(pos2, 2)
	w.city.ensure_area_loaded(pos2, 1)
	if "slices" in w and w.slices != null:
		w.slices.update_for_pos(pos2)
	w.player.global_position = Vector3(pos2.x, Ground.h(pos2.x, pos2.y) + 1.0, pos2.y)
	w.player.velocity = Vector3.ZERO
	w.rig.yaw = 0.0
	w.rig.elevation = 0.22
	w.rig.snap_to_target(false)
	for _k in range(25):
		await process_frame

	var ms_list: Array[float] = []
	for _f in range(120):
		var fa := Time.get_ticks_usec()
		await process_frame
		ms_list.append((Time.get_ticks_usec() - fa) / 1000.0)

	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s_plaza_day.png" % [out_dir, tag])

	# Captura de atardecer (iluminacion rasante + faroles republicanos)
	w.daynight.hour = 17.85
	for _k in range(15):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s_plaza_dusk.png" % [out_dir, tag])

	ms_list.sort()
	var n := ms_list.size()
	var s := 0.0
	for v in ms_list:
		s += v
	var avg_ms := s / float(n)
	var p95_ms: float = ms_list[mini(n - 1, int(n * 0.95))]
	var top1_n := maxi(1, int(ceil(float(n) * 0.01)))
	var top1_s := 0.0
	for k in range(n - top1_n, n):
		top1_s += ms_list[k]
	var low1_fps := 1000.0 / maxf(top1_s / float(top1_n), 0.05)
	var vram := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0
	var ram := OS.get_static_memory_usage() / 1048576.0
	var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var pr := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)

	var rep := {
		"tag": tag, "method": rmethod, "gpu": gpu, "boot_ms": boot_ms,
		"avg_fps": snappedf(1000.0 / avg_ms, 0.1), "low_1pct_fps": snappedf(low1_fps, 0.1),
		"p95_ms": snappedf(p95_ms, 0.01), "vram_MB": snappedf(vram, 0.1),
		"ram_MB": snappedf(ram, 0.1), "dc": dc, "prim": pr,
	}
	var f := FileAccess.open("%s/%s.json" % [out_dir, tag], FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(rep, "\t"))
		f.close()
	print("[rend_b] RESULT %s (%s): avg=%.1f FPS | 1%%low=%.1f FPS | p95=%.2f ms | dc=%d | prim=%d | VRAM=%.1f MB | RAM=%.1f MB | boot=%d ms" % [
		tag, rmethod, 1000.0 / avg_ms, low1_fps, p95_ms, dc, pr, vram, ram, boot_ms
	])
	quit(0)
