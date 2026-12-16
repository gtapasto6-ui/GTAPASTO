extends SceneTree
## GTA PASTO — Bloque A / Bloque G: Benchmark de Recorrido Continuo en GPU Real.
## Recorre continuamente la ruta real de Pasto sin teletransportes bruscos:
##   Plaza de Narino (Centro) -> Torobajo (Udenar) -> Hospital Civil -> Terminal -> Pandiaco -> Nueva Aranda
## Mide TODOS los frametimes (p50, p95, p99, avg FPS, 1% low, min FPS), RAM, VRAM, sectores y draw calls.
##
## Uso:
##   godot --path . --rendering-method gl_compatibility --resolution 1280x720 --script res://tools/bench_cruise_a.gd -- <out_json> <profile 0|1> <duration_sec> <rain 0|1>

const ROUTE := [
	Vector2(0.0, 12.5),        # Plaza de Narino / Centro Historico
	Vector2(-650.0, -980.0),   # Corredor norte hacia Torobajo
	Vector2(-1266.0, -2078.0), # Universidad de Narino - Torobajo
	Vector2(0.0, -1250.0),     # Transversal norte
	Vector2(1232.0, -601.5),   # Hospital Civil de Pasto
	Vector2(1280.0, 520.0),    # Corredor oriental hacia Terminal
	Vector2(1318.1, 1703.0),   # Terminal de Transportes
	Vector2(120.0, 320.0),     # Regreso hacia el centro-occidente
	Vector2(-1156.0, -1204.0), # Pandiaco
	Vector2(1025.0, -1350.0),  # Nueva Aranda
]

func _initialize() -> void:
	var ua := OS.get_cmdline_user_args()
	var out_json: String = ua[0] if ua.size() > 0 else "/tmp/pasto_cruise_report.json"
	var prof: int = int(ua[1]) if ua.size() > 1 else 0
	var duration_s: float = float(ua[2]) if ua.size() > 2 else 60.0
	var with_rain: bool = (int(ua[3]) == 1) if ua.size() > 3 else false

	var gpu_name := RenderingServer.get_video_adapter_name()
	var disp := DisplayServer.get_name()
	var t_boot0 := Time.get_ticks_msec()
	var w = load("res://main.tscn").instantiate()
	root.add_child(w)
	while not w.listo:
		await process_frame
	var boot_ms := Time.get_ticks_msec() - t_boot0

	GraphicsProfiles.apply(w, prof)
	w.daynight.day_minutes = 100000.0
	w.daynight.hour = 10.5
	w.weather.set_state(WeatherSystem.State.HEAVY_RAIN if with_rain else WeatherSystem.State.PARTLY_CLEAR, true)
	w.hud.lbl_help.visible = false

	# Posicionar en inicio de ruta (Plaza de Narino) y estabilizar 20 frames
	var pos2: Vector2 = ROUTE[0]
	w.terrain.ensure_area_loaded(pos2, 2)
	w.city.ensure_area_loaded(pos2, 1)
	if "slices" in w and w.slices != null:
		w.slices.update_for_pos(pos2)
	w.player.global_position = Vector3(pos2.x, Ground.h(pos2.x, pos2.y) + 1.5, pos2.y)
	w.player.velocity = Vector3.ZERO
	w.rig.elevation = 0.22
	for k_w in 4:
		w.rig.yaw = float(k_w) * (PI * 0.5)
		w.rig.snap_to_target(false)
		for _f in range(6):
			await process_frame
	w.rig.yaw = atan2(-(ROUTE[1].x - ROUTE[0].x), -(ROUTE[1].y - ROUTE[0].y))
	w.rig.snap_to_target(false)
	for _k in range(25):
		await process_frame

	# Calcular longitud total de la ruta para ajustar velocidad continua (~16-24 m/s segun duracion)
	var total_len := 0.0
	for i in range(ROUTE.size() - 1):
		total_len += ROUTE[i].distance_to(ROUTE[i + 1])
	var speed_mps := clampf(total_len / maxf(duration_s, 10.0), 14.0, 28.0)

	print("[cruise] inicio | perfil=%s | rain=%s | dur=%.0fs | speed=%.1f m/s | gpu=%s | boot=%d ms" % [
		GraphicsProfiles.NAMES[prof], str(with_rain), duration_s, speed_mps, gpu_name, boot_ms
	])

	var frames_ms: Array[float] = []
	var ram_samples: Array[float] = []
	var vram_samples: Array[float] = []
	var dc_samples: Array[int] = []
	var max_sectors := 0
	var seg_idx := 0
	var seg_dist := 0.0
	var elapsed := 0.0
	var next_log := 15.0
	var spike_logs := 0
	var t_prev := Time.get_ticks_usec()

	while elapsed < duration_s:
		await process_frame
		var t_now := Time.get_ticks_usec()
		var dt_ms := (t_now - t_prev) / 1000.0
		t_prev = t_now
		var dt_s := dt_ms / 1000.0
		elapsed += dt_s
		frames_ms.append(dt_ms)
		if dt_ms > 45.0 and spike_logs < 12:
			spike_logs += 1
			var p_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			var ph_ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
			var gpu_wait := dt_ms - p_ms - ph_ms
			var dc_s := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			var pr_s := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
			print("[spike] t=%.1fs dt=%.1fms (proc=%.1f phys=%.1f gpu/drv=%.1f) | dc=%d prim=%d | q=%d nearQ=%d colQ=%d peds=%d" % [
				elapsed, dt_ms, p_ms, ph_ms, gpu_wait, dc_s, pr_s,
				w.city._load_queue.size(), w.city._pending_near_meshes.size(), w.city._pending_collisions.size(), Pedestrian.active.size()
			])

		# Avanzar suavemente a lo largo de la ruta (simulando conduccion continua en Pasto)
		var a: Vector2 = ROUTE[seg_idx]
		var b: Vector2 = ROUTE[(seg_idx + 1) % ROUTE.size()]
		var slen := maxf(a.distance_to(b), 1.0)
		seg_dist += speed_mps * minf(dt_s, 0.1)
		while seg_dist >= slen:
			seg_dist -= slen
			seg_idx = (seg_idx + 1) % ROUTE.size()
			a = ROUTE[seg_idx]
			b = ROUTE[(seg_idx + 1) % ROUTE.size()]
			slen = maxf(a.distance_to(b), 1.0)
		var t := seg_dist / slen
		var cur := a.lerp(b, t)
		var dir := (b - a).normalized()
		var y := Ground.h(cur.x, cur.y) + 1.5
		w.player.global_position = Vector3(cur.x, y, cur.y)
		w.player.velocity = Vector3(dir.x * speed_mps, 0.0, dir.y * speed_mps)
		w.rig.yaw = atan2(-dir.x, -dir.y)

		if frames_ms.size() % 30 == 0:
			var ram := OS.get_static_memory_usage() / 1048576.0
			var vram := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0
			var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			ram_samples.append(ram)
			vram_samples.append(vram)
			dc_samples.append(dc)
			max_sectors = maxi(max_sectors, w.city.loaded_sectors.size())

		if elapsed >= next_log:
			var recent_n := mini(frames_ms.size(), 120)
			var rsum := 0.0
			var rmax := 0.0
			for k in range(frames_ms.size() - recent_n, frames_ms.size()):
				rsum += frames_ms[k]
				rmax = maxf(rmax, frames_ms[k])
			print("[cruise] t=%.0fs | recent_avg=%.1f FPS | worst_frame=%.1f ms | sec=%d | chunks=%d | barrio=%s" % [
				elapsed, 1000.0 / maxf(rsum / float(recent_n), 0.1), rmax,
				w.city.loaded_sectors.size(), w.terrain.loaded_chunks.size(), w.sectors.current_barrio
			])
			next_log += 15.0

	var sorted_ms := frames_ms.duplicate()
	sorted_ms.sort()
	var n := sorted_ms.size()
	var sum_ms := 0.0
	for v in sorted_ms:
		sum_ms += v
	var avg_ms := sum_ms / maxf(float(n), 1.0)
	var p50_ms: float = sorted_ms[int(n * 0.50)]
	var p95_ms: float = sorted_ms[mini(n - 1, int(n * 0.95))]
	var p99_ms: float = sorted_ms[mini(n - 1, int(n * 0.99))]
	var max_ms: float = sorted_ms[n - 1]
	# 1% low = promedio del 1% de frames mas lentos (estandar de industria)
	var top1_count := maxi(1, int(ceil(float(n) * 0.01)))
	var top1_sum := 0.0
	for k in range(n - top1_count, n):
		top1_sum += sorted_ms[k]
	var low1_ms := top1_sum / float(top1_count)
	var avg_fps := 1000.0 / maxf(avg_ms, 0.05)
	var low1_fps := 1000.0 / maxf(low1_ms, 0.05)
	var min_fps := 1000.0 / maxf(max_ms, 0.05)

	var ram_max := 0.0
	for r in ram_samples:
		ram_max = maxf(ram_max, r)
	var vram_max := 0.0
	for v in vram_samples:
		vram_max = maxf(vram_max, v)
	var dc_avg := 0
	if not dc_samples.is_empty():
		for d in dc_samples:
			dc_avg += d
		dc_avg /= dc_samples.size()

	var report := {
		"profile": GraphicsProfiles.NAMES[prof],
		"rain": with_rain,
		"duration_s": snappedf(elapsed, 0.1),
		"frames": n,
		"display": disp,
		"gpu": gpu_name,
		"boot_ms": boot_ms,
		"avg_fps": snappedf(avg_fps, 0.1),
		"low_1pct_fps": snappedf(low1_fps, 0.1),
		"min_fps": snappedf(min_fps, 0.1),
		"p50_ms": snappedf(p50_ms, 0.01),
		"p95_ms": snappedf(p95_ms, 0.01),
		"p99_ms": snappedf(p99_ms, 0.01),
		"max_ms": snappedf(max_ms, 0.01),
		"ram_max_MB": snappedf(ram_max, 0.1),
		"vram_max_MB": snappedf(vram_max, 0.1),
		"dc_avg": dc_avg,
		"max_loaded_sectors": max_sectors,
		"unloaded_sectors": w.city.unloaded_sector_count,
		"cache_hits": w.city.cache.hits,
		"cache_misses": w.city.cache.misses,
	}
	var f := FileAccess.open(out_json, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "\t"))
		f.close()
	print("[cruise] RESULTADO %s (rain=%s): frames=%d | avg=%.1f FPS | 1%%low=%.1f FPS | min=%.1f FPS | p50=%.2f p95=%.2f p99=%.2f max=%.2f ms | RAM=%.1f MB | VRAM=%.1f MB" % [
		GraphicsProfiles.NAMES[prof], str(with_rain), n, avg_fps, low1_fps, min_fps, p50_ms, p95_ms, p99_ms, max_ms, ram_max, vram_max
	])
	quit(0)
