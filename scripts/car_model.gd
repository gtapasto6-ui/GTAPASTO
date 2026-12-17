class_name CarModel
extends RefCounted
## Modelo de carro de poligonos bajos (carroceria + 4 ruedas). Malla compartida por color.

static var head_mat: StandardMaterial3D
static var tail_mat: StandardMaterial3D
static var _glass: StandardMaterial3D
static var _black: StandardMaterial3D
static var _white: StandardMaterial3D
static var _contact_mat: StandardMaterial3D
static var _contact_mesh: PlaneMesh
static var _wheel_mesh: ArrayMesh
static var _cache: Dictionary = {}

static func _init_mats() -> void:
	if head_mat != null:
		return
	head_mat = Tex.flat(Color(1.0, 0.97, 0.85), 0.3)
	head_mat.emission_enabled = true
	head_mat.emission = Color(1.0, 0.95, 0.8)
	head_mat.emission_energy_multiplier = 0.3
	tail_mat = Tex.flat(Color(0.7, 0.05, 0.05), 0.4)
	tail_mat.emission_enabled = true
	tail_mat.emission = Color(1.0, 0.1, 0.05)
	tail_mat.emission_energy_multiplier = 0.4
	_glass = Tex.flat(Color(0.10, 0.14, 0.18, 0.8), 0.1, 0.3)
	_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	WeatherSystem.register(_glass, 0.9, 0.04)
	_black = Tex.flat(Color(0.05, 0.05, 0.06), 0.8)
	_white = Tex.flat(Color(0.92, 0.92, 0.9), 0.5)
	_contact_mat = StandardMaterial3D.new()
	_contact_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_contact_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_contact_mat.albedo_texture = Tex.radial_glow()
	_contact_mat.albedo_color = Color(0.02, 0.02, 0.03, 0.58)
	_contact_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_contact_mesh = PlaneMesh.new()
	_contact_mesh.size = Vector2(2.6, 5.2)
	_contact_mesh.material = _contact_mat

static func add_contact_shadow(parent: Node3D, scale_xz := Vector2.ONE) -> void:
	_init_mats()
	var cs := MeshInstance3D.new()
	cs.name = "ContactShadow"
	cs.mesh = _contact_mesh
	cs.position = Vector3(0.0, 0.06, 0.0)
	cs.scale = Vector3(scale_xz.x, 1.0, scale_xz.y)
	cs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cs.visibility_range_end = 90.0
	parent.add_child(cs)

static func _box(st: SurfaceTool, size: Vector3, pos: Vector3, rx := 0.0) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	st.append_from(bm, 0, Transform3D(Basis(Vector3.RIGHT, rx), pos))

static func _st(mat: Material) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	return st

static func _body_mesh(col: Color, taxi: bool, tail: Material) -> ArrayMesh:
	_init_mats()
	var paint := Tex.flat(col, 0.35, 0.35)
	var p := _st(paint)
	_box(p, Vector3(1.86, 0.52, 4.3), Vector3(0, 0.6, 0))
	_box(p, Vector3(1.8, 0.1, 1.25), Vector3(0, 0.89, -1.5))
	_box(p, Vector3(1.8, 0.1, 0.9), Vector3(0, 0.89, 1.7))
	_box(p, Vector3(1.7, 0.07, 1.75), Vector3(0, 1.55, 0.3))
	for x in [-0.83, 0.83]:
		for z in [-0.62, 1.15]:
			_box(p, Vector3(0.07, 0.62, 0.07), Vector3(x, 1.22, z))
		_box(p, Vector3(0.12, 0.08, 0.16), Vector3(x * 1.2, 1.05, -0.55))
	var g := _st(_glass)
	_box(g, Vector3(1.66, 0.56, 1.8), Vector3(0, 1.22, 0.3))
	var b := _st(_black)
	_box(b, Vector3(1.9, 0.2, 0.15), Vector3(0, 0.38, -2.18))
	_box(b, Vector3(1.9, 0.2, 0.15), Vector3(0, 0.38, 2.18))
	_box(b, Vector3(1.0, 0.16, 0.05), Vector3(0, 0.62, -2.16))
	_box(b, Vector3(1.7, 0.1, 4.0), Vector3(0, 0.3, 0))
	if taxi:
		_box(b, Vector3(1.88, 0.06, 3.9), Vector3(0, 0.74, 0))
	var h := _st(head_mat)
	for x in [-0.65, 0.65]:
		_box(h, Vector3(0.36, 0.14, 0.06), Vector3(x, 0.72, -2.17))
	if taxi:
		_box(h, Vector3(0.55, 0.16, 0.22), Vector3(0, 1.67, 0.25))
	var t := _st(tail)
	for x in [-0.7, 0.7]:
		_box(t, Vector3(0.4, 0.14, 0.06), Vector3(x, 0.72, 2.17))
	var w := _st(_white)
	_box(w, Vector3(0.5, 0.14, 0.03), Vector3(0, 0.5, 2.2))
	_box(w, Vector3(0.5, 0.14, 0.03), Vector3(0, 0.45, -2.2))
	var mesh := ArrayMesh.new()
	for st in [p, g, b, h, t, w]:
		(st as SurfaceTool).commit(mesh)
	return mesh

static func _get_wheel() -> ArrayMesh:
	if _wheel_mesh != null:
		return _wheel_mesh
	_init_mats()
	var tyre := CylinderMesh.new()
	tyre.top_radius = 0.34
	tyre.bottom_radius = 0.34
	tyre.height = 0.25
	tyre.radial_segments = 14
	var rim := CylinderMesh.new()
	rim.top_radius = 0.2
	rim.bottom_radius = 0.2
	rim.height = 0.27
	rim.radial_segments = 10
	var xf := Transform3D(Basis(Vector3(0, 0, 1), PI / 2.0), Vector3.ZERO)
	var a := _st(_black)
	a.append_from(tyre, 0, xf)
	var b := _st(Tex.flat(Color(0.7, 0.7, 0.72), 0.3, 0.8))
	b.append_from(rim, 0, xf)
	_wheel_mesh = ArrayMesh.new()
	a.commit(_wheel_mesh)
	b.commit(_wheel_mesh)
	return _wheel_mesh

## Construye el carro dentro de root. Devuelve {body, roll:[4], steer:[2], tail_mat}.
static func build(root: Node3D, col: Color, taxi := false, own_lights := false) -> Dictionary:
	_init_mats()
	var tail: StandardMaterial3D = tail_mat
	var mesh: ArrayMesh
	if own_lights:
		tail = tail_mat.duplicate()
		mesh = _body_mesh(col, taxi, tail)
	else:
		var key := "%s|%s" % [col, taxi]
		if not _cache.has(key):
			_cache[key] = _body_mesh(col, taxi, tail_mat)
		mesh = _cache[key]
	var body := MeshInstance3D.new()
	body.mesh = mesh
	root.add_child(body)
	if taxi:
		var lb := Label3D.new()
		lb.text = "TAXI"
		lb.font_size = 28
		lb.pixel_size = 0.004
		lb.modulate = Color(0.1, 0.1, 0.1)
		lb.position = Vector3(0, 1.67, 0.25 - 0.115)
		lb.rotation.y = PI
		lb.position = Vector3(0, 1.67, 0.25 + 0.115)
		body.add_child(lb)
		var lb2 := lb.duplicate() as Label3D
		lb2.position = Vector3(0, 1.67, 0.25 - 0.115)
		lb2.rotation.y = 0.0
		body.add_child(lb2)
	var rolls: Array = []
	var steers: Array = []
	for x in [-0.93, 0.93]:
		for z in [-1.35, 1.35]:
			var steer := Node3D.new()
			steer.position = Vector3(x, 0.34, z)
			root.add_child(steer)
			var roll := Node3D.new()
			steer.add_child(roll)
			var mi := MeshInstance3D.new()
			mi.mesh = _get_wheel()
			roll.add_child(mi)
			rolls.append(roll)
			if z < 0.0:
				steers.append(steer)
	return {"body": body, "roll": rolls, "steer": steers, "tail_mat": tail}


static func _bus_mesh(col: Color) -> ArrayMesh:
	_init_mats()
	var p := _st(Tex.flat(col, 0.4, 0.3))
	_box(p, Vector3(2.4, 1.0, 7.4), Vector3(0, 0.95, 0))
	_box(p, Vector3(2.4, 0.12, 7.4), Vector3(0, 2.45, 0))
	var w := _st(Tex.flat(Color(0.93, 0.93, 0.9), 0.5))
	_box(w, Vector3(2.42, 0.25, 7.42), Vector3(0, 1.58, 0))
	for z in [-3.6, -1.2, 1.2, 3.6]:
		for x in [-1.19, 1.19]:
			_box(w, Vector3(0.07, 0.8, 0.12), Vector3(x, 2.05, z))
	var g := _st(_glass)
	_box(g, Vector3(2.36, 0.78, 7.2), Vector3(0, 2.05, 0))
	var b := _st(_black)
	_box(b, Vector3(2.45, 0.22, 0.2), Vector3(0, 0.42, -3.7))
	_box(b, Vector3(2.45, 0.22, 0.2), Vector3(0, 0.42, 3.7))
	_box(b, Vector3(2.0, 0.1, 7.0), Vector3(0, 0.35, 0))
	var h := _st(head_mat)
	for x in [-0.8, 0.8]:
		_box(h, Vector3(0.4, 0.2, 0.06), Vector3(x, 0.9, -3.72))
	_box(h, Vector3(1.2, 0.18, 0.05), Vector3(0, 2.3, -3.71))
	var t := _st(tail_mat)
	for x in [-0.9, 0.9]:
		_box(t, Vector3(0.4, 0.2, 0.06), Vector3(x, 0.9, 3.72))
	var mesh := ArrayMesh.new()
	for st in [p, w, g, b, h, t]:
		(st as SurfaceTool).commit(mesh)
	return mesh

static func build_bus(root: Node3D, col: Color) -> Dictionary:
	_init_mats()
	var key := "bus|%s" % [col]
	if not _cache.has(key):
		_cache[key] = _bus_mesh(col)
	var body := MeshInstance3D.new()
	body.mesh = _cache[key]
	root.add_child(body)
	var rolls: Array = []
	var steers: Array = []
	for x in [-1.1, 1.1]:
		for z in [-2.4, 2.4]:
			var steer := Node3D.new()
			steer.position = Vector3(x, 0.44, z)
			steer.scale = Vector3(1.3, 1.3, 1.3)
			root.add_child(steer)
			var roll := Node3D.new()
			steer.add_child(roll)
			var mi := MeshInstance3D.new()
			mi.mesh = _get_wheel()
			roll.add_child(mi)
			rolls.append(roll)
			if z < 0.0:
				steers.append(steer)
	return {"body": body, "roll": rolls, "steer": steers, "tail_mat": tail_mat}


## Carro/moto real (GLB). Devuelve el mismo diccionario que build(); las ruedas del GLB no giran
## (vienen unidas a la carroceria), por eso "roll" y "steer" van vacios.
static func build_glb(root: Node3D, id: String, lo := false) -> Dictionary:
	var inst := VehicleModels.instance(id, lo)
	if inst == null:
		return {}
	_fix_glb(inst)
	_paint(inst, id, lo or root is not PlayerCar)
	var body: Node3D = inst
	if id == "moto":                    # el .glb viene al reves: se gira dentro de un nodo propio
		inst.rotation.y = PI
		body = Node3D.new()
		body.add_child(inst)
	root.add_child(body)
	return {"body": body, "roll": [], "steer": [], "tail_mat": StandardMaterial3D.new()}

## Pintura viva. Taxi amarillo; los particulares salen de varios colores.
const PAINTS := [Color(0.85, 0.04, 0.03), Color(0.02, 0.18, 0.75), Color(0.93, 0.93, 0.95),
	Color(0.03, 0.03, 0.04), Color(0.05, 0.5, 0.12), Color(0.95, 0.35, 0.0), Color(0.45, 0.48, 0.52)]
static var _paint_cache: Dictionary = {}

static func _paint(root: Node, id: String, random_color: bool) -> void:
	var col: Color
	if id == "taxi_spark":
		col = Color(1.0, 0.74, 0.0)
	elif id == "mazda_demio" or id == "toyota_prius":
		col = PAINTS[randi() % PAINTS.size()] if random_color else PAINTS[0 if id == "mazda_demio" else 1]
	else:
		return
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if m == null or not (m.resource_name in ["body", "CarPaint"]):
				continue
			var key := "%d|%s" % [m.get_instance_id(), col]
			if not _paint_cache.has(key):
				var c := m.duplicate() as StandardMaterial3D
				c.albedo_color = col
				c.metallic = 0.25
				c.roughness = 0.28
				c.clearcoat_enabled = true
				c.clearcoat = 0.6
				c.clearcoat_roughness = 0.12
				WeatherSystem.register(c, 0.9, 0.16)
				_paint_cache[key] = c
			mi.set_surface_override_material(i, _paint_cache[key])

static var _fixed: Dictionary = {}

## Arregla lo que hace que los GLB se vean mal en el juego: vidrios que parpadean al ordenarse,
## calcomanias pegadas a la lamina (z-fighting), sombras de los vidrios y metales que se ven negros.
static func _fix_glb(root: Node) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var all_blend := mi.mesh.get_surface_count() > 0
		var decal := false
		for sidx in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(sidx) as StandardMaterial3D
			if m == null:
				all_blend = false
				continue
			var blend := m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
			if not blend:
				all_blend = false
			elif m.albedo_color.a > 0.9:
				decal = true
			var id := m.get_instance_id()
			if _fixed.has(id):
				continue
			_fixed[id] = true
			if blend:
				if m.albedo_color.a > 0.9:
					m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
				else:
					m.cull_mode = BaseMaterial3D.CULL_BACK
					m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
					m.metallic = 0.0
					m.roughness = 0.12
					m.render_priority = 1
			else:
				m.metallic = minf(m.metallic, 0.35)
				m.roughness = clampf(m.roughness, 0.3, 1.0)
		if all_blend:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if decal:
			mi.scale *= 1.004                  # separa la calcomania de la lamina
