extends SceneTree
## Vista previa de la avioneta (4 angulos). Uso: godot --rendering-driver opengl3 -s res://tools/plane_view.gd -- prefijo
func _initialize() -> void:
	var prefix: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp/plane"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.7, 0.9)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.9, 0.9, 0.9)
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 30, 0); root.add_child(sun)
	var p: Node3D = load("res://models/avioneta.glb").instantiate()
	root.add_child(p)
	var cam := Camera3D.new(); cam.fov = 50; root.add_child(cam); cam.current = true
	await process_frame
	var views := [[Vector3(14, 3, 0), "side"], [Vector3(0, 14, 0.01), "top"], [Vector3(0, 2, 14), "front_pos_z"], [Vector3(9, 5, -9), "back34"]]
	for v in views:
		cam.look_at_from_position(v[0], Vector3(0, 0, 0), Vector3.UP if v[1] != "top" else Vector3(0, 0, -1))
		await create_timer(0.4).timeout
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, v[1]])
	quit()
