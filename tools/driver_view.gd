extends SceneTree
## Conductores de adorno en carro y moto (como los del trafico). Uso: -- prefijo
func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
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
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	await process_frame
	var ids := ["mazda_demio", "moto", "taxi_spark"]
	for i in ids.size():
		var car := Node3D.new()
		car.position = Vector3(i * 4.5, 0, 0)
		root.add_child(car)
		CarModel.build_glb(car, ids[i], true)
		var r := Rider.new()
		r.model_path = "res://models/peatones/ped_p%d.glb" % (5 + i)
		car.add_child(r)
		await process_frame
		r.sit_static(ids[i])
	for k in 2:
		var ang: float = [0.9, 2.3][k]
		cam.position = Vector3(4.5 + sin(ang) * 9.0, 3.0, cos(ang) * 9.0)
		cam.look_at(Vector3(4.5, 0.9, 0))
		cam.fov = 45
		for f in 5:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("%s_%d.png" % [out, k])
	quit()
