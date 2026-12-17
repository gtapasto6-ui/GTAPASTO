extends SceneTree
## Benchmark de referencia: carga, draw calls, primitivas, tiempo de frame y capturas en 3 puntos.
## Uso: godot --path . --rendering-driver opengl3 -s res://tools/bench.gd -- /ruta/prefijo
func _initialize() -> void:
	var prefix: String = OS.get_cmdline_user_args()[0]
	var s = load("res://main.tscn").instantiate()
	root.add_child(s)
	var t0 := Time.get_ticks_msec()
	while not s.listo:
		await process_frame
	print("[bench] carga_ms=%d" % (Time.get_ticks_msec() - t0))
	s.daynight.day_minutes = 100000.0
	var ua := OS.get_cmdline_user_args()
	var hour := float(ua[1]) if ua.size() > 1 else 11.0
	var nspots := int(ua[2]) if ua.size() > 2 else 3
	var wstate := int(ua[3]) if ua.size() > 3 else -1
	var prof := int(ua[4]) if ua.size() > 4 else -1
	s.daynight.hour = hour
	s.daynight.overcast = 0.85
	if wstate >= 0 and "weather" in s and s.weather != null:
		s.weather.set_state(wstate, true)
	if prof >= 0:
		GraphicsProfiles.apply(s, prof)
		print("[bench] perfil=%s" % GraphicsProfiles.NAMES[prof])
	var spots := [Vector3(1024.9, -1298.3, -10.5), Vector3(1183.9, -2042.6, -4.3), Vector3(1026.5, -1389.3, 107.6)]
	var i := 0
	for p in spots.slice(0, nspots):
		var face := deg_to_rad(p.z)
		s.player.global_position = Vector3(p.x, Ground.h(p.x, p.y) + 1.0, p.y)
		s.rig.yaw = face
		s.player.velocity = Vector3.ZERO
		s.hud.lbl_help.visible = false
		if (hour > 19.0 or hour < 5.5) and s.daynight.lamps != null:
			var bl := Vector3.ZERO
			var bd := 1e9
			for lp in s.daynight.lamps._pos:
				var dd := Vector2(lp.x - p.x, lp.z - p.y).length()
				if dd < bd:
					bd = dd
					bl = lp
			s.player.global_position = Vector3(bl.x + 10.0, Ground.h(bl.x + 10.0, bl.z) + 1.0, bl.z)
			face = PI * 0.5
			print("[bench] lampara mas cercana a %.0f m" % bd)
		s.rig.elevation = 0.25
		for k in 4:
			s.rig.yaw = face
			await process_frame
		var ms := 0.0
		var min_fps := 9999.0
		var n := 30 if DisplayServer.get_name() == "headless" else 2
		for k in n:
			s.rig.yaw = face
			var a := Time.get_ticks_usec()
			await process_frame
			var dt_ms := (Time.get_ticks_usec() - a) / 1000.0
			ms += dt_ms
			if dt_ms > 0.01:
				min_fps = minf(min_fps, 1000.0 / dt_ms)
		var avg_ms := ms / float(n)
		var avg_fps := 1000.0 / maxf(avg_ms, 0.01)
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
		var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var pr := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var ob := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
		var tm := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)
		var mem_mb := OS.get_static_memory_usage() / 1048576.0
		print("[bench] punto %d: frame_ms=%.2f avg_fps=%.1f min_fps=%.1f ram_static_MB=%.1f draw_calls=%d objetos=%d primitivas=%d tex_mem_MB=%.0f" % [i, avg_ms, avg_fps, min_fps, mem_mb, dc, ob, pr, tm / 1048576.0])
		if DisplayServer.get_name() != "headless":
			root.get_viewport().get_texture().get_image().save_png("%s_p%d.png" % [prefix, i])
		i += 1
	if s.daynight.lamps != null:
		var vis := 0
		for l in s.daynight.lamps._lights:
			if l.visible:
				vis += 1
		print("[bench] farolas=%d visibles=%d night=%.2f" % [s.daynight.lamps._pos.size(), vis, s.daynight.lamps.night])
	print("[bench] luces_omni=%d luces_spot=%d" % [get_nodes_in_group("x").size() + _count("OmniLight3D"), _count("SpotLight3D")])
	print("[bench] meshinstances=%d multimesh=%d cpu_particles=%d" % [_count("MeshInstance3D"), _count("MultiMeshInstance3D"), _count("CPUParticles3D")])
	quit()

func _count(cls: String) -> int:
	var n := 0
	var st := [root]
	while st.size() > 0:
		var x: Node = st.pop_back()
		if x.is_class(cls):
			n += 1
		for c in x.get_children():
			st.append(c)
	return n
