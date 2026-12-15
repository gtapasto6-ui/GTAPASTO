extends Node
## Vida en la ciudad: carreras de taxi (ganas pesos), perros callejeros y bandadas de aves.

var w: Node
var rng := RandomNumberGenerator.new()
var money := 0
var rides := 0
var state := 0            # 0 buscando pasajero, 1 llevandolo
var spot := Vector2.ZERO
var fare := 0
var marker: Node3D
var rider: Node3D
var label: Label
var dogs: Array = []
var fill: OmniLight3D     # luz suave para ver al personaje y la calle de noche
var flocks: Array = []
var _msg := ""
var _msg_t := 0.0
var _t := 0.0

func setup(world: Node) -> void:
	w = world
	rng.randomize()
	var layer := CanvasLayer.new()
	add_child(layer)
	label = Label.new()
	label.position = Vector2(20, 120)
	label.visible = false
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	label.add_theme_constant_override("outline_size", 7)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(label)
	marker = Node3D.new()
	add_child(marker)
	var beam := CylinderMesh.new()
	beam.top_radius = 1.2
	beam.bottom_radius = 1.2
	beam.height = 30.0
	beam.cap_top = false
	beam.cap_bottom = false
	var bm := _mat(Color(1.0, 0.8, 0.1, 0.3))
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_part(marker, beam, bm, Vector3(0, 15, 0))
	var ps := load("res://models/peatones/ped_p4.glb") as PackedScene
	rider = ps.instantiate() as Node3D
	marker.add_child(rider)
	PedMaterials.solidify(rider)
	var cfg := ConfigFile.new()        # partida guardada
	if cfg.load("user://partida.cfg") == OK:
		money = cfg.get_value("taxi", "plata", 0)
		rides = cfg.get_value("taxi", "carreras", 0)
	marker.visible = false
	fill = OmniLight3D.new()
	fill.light_color = Color(1.0, 0.86, 0.65)
	fill.omni_range = 14.0
	add_child(fill)
	for mi in w.player.find_children("*", "MeshInstance3D", true, false):    # ropa sin brillo de plastico
		if mi.mesh != null:
			for i in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
				if m != null:
					m.metallic = 0.0
					m.roughness = 0.9
	for i in 14:
		_make_dog()
	for i in 5:
		_make_flock()

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m

func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func _box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3) -> void:
	var b := BoxMesh.new()
	b.size = size
	_part(parent, b, mat, pos)

func _street_point(from: Vector2, lo: float, hi: float) -> Vector2:
	var best := from
	for i in 300:
		var p: Vector2 = w.net_walk.pos(w.net_walk.random_key(rng))
		var d := p.distance_to(from)
		best = p
		if d > lo and d < hi:
			break
	return best

func _place(p: Vector2) -> void:
	spot = p
	marker.position = Vector3(p.x, Ground.h(p.x, p.y), p.y)

func _new_rider() -> void:
	state = 0
	rider.visible = true
	_place(_street_point(Vector2(w.car.position.x, w.car.position.z), 60.0, 220.0))

func _say(t: String) -> void:
	_msg = t
	_msg_t = 4.0

func _make_dog() -> void:
	var d := Node3D.new()
	add_child(d)
	var c: Color = [Color(0.45, 0.27, 0.12), Color(0.08, 0.07, 0.06), Color(0.8, 0.68, 0.45)][rng.randi() % 3]
	var m := _mat(c)
	_box(d, Vector3(0.28, 0.28, 0.65), m, Vector3(0, 0.45, 0))
	_box(d, Vector3(0.24, 0.24, 0.28), m, Vector3(0, 0.68, -0.4))
	_box(d, Vector3(0.06, 0.3, 0.06), m, Vector3(0, 0.68, 0.36))
	for x in [-0.1, 0.1]:
		for z in [-0.23, 0.23]:
			_box(d, Vector3(0.07, 0.34, 0.07), m, Vector3(x, 0.17, z))
	var start := _street_point(Vector2(w.car.position.x, w.car.position.z), 8.0, 150.0)
	d.position = Vector3(start.x, 0, start.y)
	dogs.append({"n": d, "home": start, "goal": start, "wait": 0.0})

func _make_flock() -> void:
	var f := Node3D.new()
	add_child(f)
	var m := _mat(Color(0.1, 0.1, 0.12))
	for i in 9:
		var b := Node3D.new()
		b.position = Vector3(rng.randf_range(-6, 6), rng.randf_range(-2, 2), rng.randf_range(-6, 6))
		f.add_child(b)
		for s in [-1.0, 1.0]:
			_box(b, Vector3(0.5, 0.03, 0.16), m, Vector3(s * 0.25, 0, 0))
	flocks.append({"n": f, "r": rng.randf_range(30, 90), "a": rng.randf() * TAU, "h": rng.randf_range(22, 40),
		"c": Vector2(rng.randf_range(-120, 120), rng.randf_range(-120, 120))})

func _process(delta: float) -> void:
	_t += delta
	_msg_t -= delta
	var me: Node3D = w.actor()
	var mp := Vector2(me.global_position.x, me.global_position.z)
	fill.global_position = me.global_position + Vector3(0, 3.5, 0)
	fill.light_energy = w.daynight.night * 1.4
	for d in dogs:
		var n: Node3D = d["n"]
		var p := Vector2(n.position.x, n.position.z)
		var goal: Vector2 = d["goal"]
		var speed := 1.3
		if p.distance_to(mp) < 7.0:      # se asusta y corre
			goal = p + (p - mp).normalized() * 6.0
			speed = 5.0
		elif p.distance_to(goal) < 0.3:
			d["wait"] -= delta
			if d["wait"] <= 0.0:
				d["wait"] = rng.randf_range(1.0, 6.0)
				d["goal"] = (d["home"] as Vector2) + Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 6))
		var np := p.move_toward(goal, speed * delta)
		if np != p:
			n.rotation.y = atan2(p.x - np.x, p.y - np.y)
		n.position = Vector3(np.x, Ground.h(np.x, np.y), np.y)
	for f in flocks:
		var n: Node3D = f["n"]
		f["a"] += delta * 9.0 / f["r"]
		var c: Vector2 = mp + (f["c"] as Vector2)
		var a: float = f["a"]
		var goal3 := Vector3(c.x + cos(a) * f["r"], Ground.h(c.x, c.y) + f["h"], c.y + sin(a) * f["r"])
		n.position = goal3 if n.position == Vector3.ZERO else n.position.lerp(goal3, 1.0 - exp(-0.8 * delta))
		n.rotation.y = -a
		for b in n.get_children():
			var flap := sin(_t * 9.0 + b.position.x) * 0.6
			(b.get_child(0) as Node3D).rotation.z = -flap
			(b.get_child(1) as Node3D).rotation.z = flap
