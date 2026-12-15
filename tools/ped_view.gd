extends SceneTree
## Prueba de transparencia de peatones: los pone en fila frente a un fondo rojo con barras blancas
## (si un cuerpo es transparente se ve el fondo a traves). Uso:
##  godot --path . --rendering-driver opengl3 -s res://tools/ped_view.gd -- salida.png [solid]
const IDS := ["ped_p4", "ped_p5", "ped_p6", "ped_p7", "ped_p8", "ped_p9", "ped_p10", "ped_p11"]
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var solid := args.size() > 1 and args[1] == "solid"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.5, 0.6, 0.7)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.8, 0.8)
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	root.add_child(sun)
	# fondo rojo con barras blancas
	var wall := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(22, 4)
	wall.mesh = q
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.85, 0.1, 0.1)
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wall.material_override = wm
	wall.position = Vector3(0, 1.5, -1.2)
	root.add_child(wall)
	for i in 12:
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.08, 4, 0.05)
		b.mesh = bm
		var m2 := StandardMaterial3D.new()
		m2.albedo_color = Color.WHITE
		m2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		b.material_override = m2
		b.position = Vector3(-10 + i * 1.8, 1.5, -1.1)
		root.add_child(b)
	for i in IDS.size():
		var ps: PackedScene = load("res://models/peatones/%s.glb" % IDS[i])
		var n: Node3D = ps.instantiate()
		n.position = Vector3(-6.3 + i * 1.8, 0, 0)
		root.add_child(n)
		if solid:
			PedMaterials.solidify(n)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.1, 8.5)
	cam.fov = 38
	root.add_child(cam)
	cam.current = true
	for k in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out)
	quit()
