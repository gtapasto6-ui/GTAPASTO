extends SceneTree
## Verificacion del juego completo (pandillas, peatones solidos, HUD de dinero). Uso:
##  godot --path . --rendering-driver opengl3 -s res://tools/verify.gd -- /ruta/prefijo
func _initialize() -> void:
	var prefix: String = OS.get_cmdline_user_args()[0]
	var s = load("res://main.tscn").instantiate()
	root.add_child(s)
	var t0 := Time.get_ticks_msec()
	while not s.listo:
		await process_frame
	print("[verify] carga: %d ms" % (Time.get_ticks_msec() - t0))
	var gm: GangManager = s.gangs
	var per := {}
	for g in gm.gangs:
		per[g.barrio] = per.get(g.barrio, 0) + 1
	var barrios: Array = s.data["barrios"]
	var missing := []
	for b in barrios:
		if not per.has(b["name"]):
			missing.append(b["name"])
	print("[verify] pandillas=%d barrios=%d sin_pandilla=%s" % [gm.gangs.size(), barrios.size(), missing])
	for g in gm.gangs.slice(0, 5):
		print("  ", g.gang_name, " | ", g.barrio, " | ", g.kind, " | ", g.members.size(), " | ", g.members.map(func(m): return m.role + ":" + m._model_id))
	s.daynight.hour = 11.0
	s.daynight.day_minutes = 100000.0
	s.daynight.overcast = 0.3
	var picks := [gm.gangs.size() / 3, gm.gangs.size() * 2 / 3]
	var shot := 0
	for gi in picks:
		var g: Gang = gm.gangs[gi]
		var c := g.center2
		var from := c - g.road_dir * 7.0 if false else c + g.road_dir * 7.0
		var face := atan2(-(c.x - from.x), -(c.y - from.y))
		s.player.global_position = Vector3(from.x, Ground.h(from.x, from.y) + 1.0, from.y)
		s.player.velocity = Vector3.ZERO
		s.rig.yaw = face
		s.rig.elevation = 0.15
		s.rig._idle = 0.0
		for k in 14:
			s.rig.yaw = face
			await process_frame
			if k % 5 == 0: print('[verify] frame ', k, ' ', Time.get_ticks_msec() - t0)
		if shot == 0:
			s.wallet.add_cash(-300000)
			for k in 6: await process_frame
			s.hud.lbl_help.visible = false
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_viewport().get_texture().get_image().save_png("%s_g%d.png" % [prefix, shot])
		print("[verify] captura %d: %s (%s) activos=%d/%d" % [shot, g.gang_name, g.barrio, Pedestrian._active_gang, Pedestrian._active])
		shot += 1
	quit()
