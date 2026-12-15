extends SceneTree
## Vista previa de las poses de pandilla. Uso:
##  godot --path . --rendering-driver opengl3 -s res://tools/gang_view.gd -- salida.png [modelo] [tiempo_pose]
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var mid := "ped_p7" if args.size() < 2 else args[1]
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.45, 0.55, 0.65)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.85, 0.85)
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 25, 0)
	root.add_child(sun)
	var names := ["gang/g_idle", "gang/g_talk", "gang/g_talk", "gang/g_talk", "gang/g_talk", "gang/g_look", "gang/g_look"]
	var times := [1.0, 0.25, 0.75, 1.25, 1.75, 1.0, 3.0]
	for i in names.size():
		var n: Node3D = (load("res://models/peatones/%s.glb" % mid) as PackedScene).instantiate()
		n.rotation.y = 0.0
		n.position = Vector3(-4.5 + i * 1.5, 0, 0)
		root.add_child(n)
		PedMaterials.solidify(n)
		var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
		var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
		print("attach ", GangAnims.attach(ap, sk))
		ap.play(names[i])
		ap.seek(times[i], true)
		ap.pause()
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.0, 7.5)
	cam.fov = 38
	root.add_child(cam)
	cam.current = true
	for k in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out)
	quit()
