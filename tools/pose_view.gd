extends SceneTree
## Un personaje en varios instantes de una animacion, en fila. Uso:
##  godot ... -s res://tools/pose_view.gd -- salida.png modelo animacion angulo_grados t1,t2,t3...
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	var mid: String = a[1]
	var anim_name: String = a[2]
	var ang := deg_to_rad(float(a[3]))
	var times := String(a[4]).split(",")
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.62, 0.7)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.75, 0.75)
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	root.add_child(sun)
	var n_t := times.size()
	for i in n_t:
		var ps: PackedScene = load("res://models/peatones/%s.glb" % mid)
		var n: Node3D = ps.instantiate()
		n.position = Vector3((i - (n_t - 1) * 0.5) * 1.5, 0, 0)
		n.rotation.y = ang
		root.add_child(n)
		PedMaterials.solidify(n)
		var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
		var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
		FightAnims.attach(ap, sk, "walk")
		ap.play(anim_name)
		ap.seek(float(times[i]), true)
		ap.pause()
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.0, 2.0 + n_t * 1.5)
	cam.fov = 30
	root.add_child(cam)
	cam.current = true
	for f in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out)
	quit()
