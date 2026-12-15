extends SceneTree
## Cada malla de un GLB de carro con un color distinto (para ver que pieza esta rota). Uso:
##  godot ... -s res://tools/parts_view.gd -- salida_prefijo id lo(0/1)
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	var id: String = a[1]
	var lo := a[2] == "1"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.62, 0.7)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.8, 0.8)
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	root.add_child(sun)
	var inst: Node3D = VehicleModels.instance(id, lo)
	root.add_child(inst)
	var k := 0
	var names := []
	for n in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var m := StandardMaterial3D.new()
		m.albedo_color = Color.from_hsv(float(k) / 14.0, 0.8, 0.95)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		names.append("%d: %s" % [k, mi.name])
		k += 1
	print("\n".join(names))
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	var views := [[0.6, 2.4], [2.4, 2.4], [4.0, 2.4], [0.0, 7.5], [3.14159, 2.0]]
	for i in views.size():
		var ang: float = views[i][0]
		cam.position = Vector3(sin(ang) * 6.5, views[i][1], cos(ang) * 6.5)
		cam.look_at_from_position(cam.position, Vector3(0, 0.6, 0))
		cam.fov = 40
		for f in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("%s_%d.png" % [out, i])
	quit()
