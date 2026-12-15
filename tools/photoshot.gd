extends SceneTree
## Captura desde la altura de ojos (como Street View). Uso:
##  godot --path . --rendering-driver opengl3 -s res://tools/photoshot.gd -- views.json out_prefix
## views.json: [{"x":..,"z":..,"yaw_deg":..,"pitch_deg":..,"hour":..,"h":2.4}]
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var views = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var prefix: String = args[1]
	var s = load("res://main.tscn").instantiate()
	root.add_child(s)
	while not s.listo:
		await process_frame
	await create_timer(1.0).timeout
	if s.get("hud") != null and s.hud is CanvasLayer:
		s.hud.visible = false
	var cam := Camera3D.new()
	cam.fov = 62.0
	cam.near = 0.1
	cam.far = 4000.0
	root.add_child(cam)
	cam.current = true
	var i := 0
	for v in views:
		if s.get("daynight") != null:
			s.daynight.hour = v.get("hour", 10.5)
			s.daynight.day_minutes = 100000.0
		var gy: float = Ground.h(v["x"], v["z"]) + float(v.get("dy", 0.0))
		cam.global_position = Vector3(v["x"], gy + v.get("h", 2.4), v["z"])
		cam.rotation = Vector3(deg_to_rad(v.get("pitch_deg", -4.0)), deg_to_rad(v["yaw_deg"]), 0.0)
		if s.get("player") != null:
			s.player.global_position = cam.global_position + Vector3(0, -50, 0)
		await create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("%s_%d.png" % [prefix, i])
		i += 1
	quit()
