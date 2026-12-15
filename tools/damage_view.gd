extends SceneTree
## Prueba de abolladuras: un carro, varios golpes, humo, fuego, explosion. Uso: -- prefijo id
func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var id: String = OS.get_cmdline_user_args()[1]
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.62, 0.7)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.7, 0.7)
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	root.add_child(sun)
	var car := Node3D.new()
	root.add_child(car)
	var parts := CarModel.build_glb(car, id, true)
	var dm := CarDamage.new()
	car.add_child(dm)
	dm.setup(car, parts["body"], VehicleModels.dims(id).z)
	dm.prewarm()
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	cam.fov = 40
	for k in 3:
		await process_frame
	await _shot(cam, out + "_0.png", 0.6)
	dm.crash(Vector3(0.8, 0.7, -1.6), Vector3(0.5, 0, -0.85), 15.0)
	dm.crash(Vector3(-0.9, 0.6, 0.3), Vector3(-1, 0, 0), 13.0)
	await _shot(cam, out + "_1.png", 0.6)
	await _shot(cam, out + "_2.png", 2.5)
	dm.damage(60.0)
	await create_timer(1.5).timeout
	await _shot(cam, out + "_3.png", 0.6)
	dm.damage(30.0)
	await create_timer(2.5).timeout
	await _shot(cam, out + "_4.png", 0.6)
	await create_timer(2.0).timeout
	await _shot(cam, out + "_5.png", 0.6)
	print("health ", dm.health, " wrecked ", dm.wrecked)
	quit()

func _shot(cam: Camera3D, path: String, ang: float) -> void:
	cam.position = Vector3(sin(ang) * 6.0, 2.4, cos(ang) * 6.0)
	cam.look_at(Vector3(0, 0.7, 0))
	for f in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(path)
