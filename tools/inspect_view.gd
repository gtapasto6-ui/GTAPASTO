extends SceneTree
## Vista de inspeccion: modelos (policia, carros) desde varios angulos. Uso:
##  godot --path . --rendering-driver opengl3 -s res://tools/inspect_view.gd -- salida_prefijo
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
	# --- policia / transito: 4 angulos, caminando
	var row := Node3D.new()
	root.add_child(row)
	var ids := ["ped_policia", "ped_transito"]
	for i in ids.size():
		var ps: PackedScene = load("res://models/peatones/%s.glb" % ids[i])
		var n: Node3D = ps.instantiate()
		n.position = Vector3(-0.7 + i * 1.4, 0, 0)
		row.add_child(n)
		PedMaterials.solidify(n)
		var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
		ap.play("walk")
		ap.seek(0.5, true)
		ap.pause()
	for k in 4:
		var a := k * PI / 2.0
		cam.position = Vector3(sin(a) * 3.2, 1.2, cos(a) * 3.2)
		cam.look_at(Vector3(0, 0.95, 0))
		cam.fov = 35
		for f in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("%s_ped_%d.png" % [out, k])
	row.queue_free()
	await process_frame
	# --- carros
	for id in ["kia_picanto", "mazda_demio"]:
		for lo in [false, true]:
			var inst: Node3D = VehicleModels.instance(id, lo)
			if inst == null:
				continue
			root.add_child(inst)
			for k in 3:
				var a2: float = [0.6, 2.4, 4.0][k]
				cam.position = Vector3(sin(a2) * 6.5, 2.4, cos(a2) * 6.5)
				cam.look_at(Vector3(0, 0.6, 0))
				cam.fov = 40
				for f in 4:
					await process_frame
				await RenderingServer.frame_post_draw
				root.get_viewport().get_texture().get_image().save_png("%s_%s%s_%d.png" % [out, id, "_lo" if lo else "", k])
			inst.queue_free()
			await process_frame
	quit()
