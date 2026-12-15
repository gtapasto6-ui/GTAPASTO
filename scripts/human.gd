class_name Human
extends Node3D
## Persona de poligonos bajos con animacion de caminar/correr/saltar.

static var _cache: Dictionary = {}
static var _mats: Dictionary = {}

var body: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var _t := 0.0
var _lean := 0.0

static func _m(c: Color, rough := 0.85) -> StandardMaterial3D:
	var k := "%s|%s" % [c, rough]
	if not _mats.has(k):
		_mats[k] = Tex.flat(c, rough)
	return _mats[k]

static func _st(c: Color) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(_m(c))
	return st

static func _box(st: SurfaceTool, size: Vector3, pos: Vector3) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	st.append_from(bm, 0, Transform3D(Basis(), pos))

static func _sphere(st: SurfaceTool, r: float, pos: Vector3, scl: Vector3) -> void:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 10
	sm.rings = 6
	st.append_from(sm, 0, Transform3D(Basis().scaled(scl), pos))

static func _capsule(st: SurfaceTool, r: float, h: float, pos: Vector3) -> void:
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = h
	cm.radial_segments = 8
	cm.rings = 3
	st.append_from(cm, 0, Transform3D(Basis(), pos))

static func _upper(shirt: Color, pants: Color, skin: Color, hair: Color, accent: Color, cap: bool) -> ArrayMesh:
	var k := "up|%s|%s|%s|%s|%s|%s|%s" % [shirt, pants, skin, hair, accent, cap, 0]
	if _cache.has(k):
		return _cache[k]
	var s := _st(shirt)
	_box(s, Vector3(0.46, 0.6, 0.26), Vector3(0, 1.28, 0))
	var a := _st(accent if accent.a > 0.0 else shirt.darkened(0.15))
	_box(a, Vector3(0.47, 0.09, 0.27), Vector3(0, 1.4, 0))
	var pn := _st(pants)
	_box(pn, Vector3(0.44, 0.24, 0.25), Vector3(0, 0.97, 0))
	var sk := _st(skin)
	_sphere(sk, 0.12, Vector3(0, 1.72, 0), Vector3(1, 1.15, 1))
	var neck := CylinderMesh.new()
	neck.top_radius = 0.05
	neck.bottom_radius = 0.06
	neck.height = 0.12
	neck.radial_segments = 6
	sk.append_from(neck, 0, Transform3D(Basis(), Vector3(0, 1.58, 0)))
	var h := _st(hair)
	_sphere(h, 0.13, Vector3(0, 1.77, 0.02), Vector3(1.0, 0.8, 1.05))
	if cap:
		_box(h, Vector3(0.22, 0.025, 0.17), Vector3(0, 1.755, -0.15))
	var e := _st(Color(0.05, 0.05, 0.05))
	for x in [-0.045, 0.045]:
		_box(e, Vector3(0.03, 0.03, 0.01), Vector3(x, 1.73, -0.115))
	var mesh := ArrayMesh.new()
	for st in [s, a, pn, sk, h, e]:
		(st as SurfaceTool).commit(mesh)
	_cache[k] = mesh
	return mesh

static func _arm(shirt: Color, skin: Color) -> ArrayMesh:
	var k := "arm|%s|%s" % [shirt, skin]
	if _cache.has(k):
		return _cache[k]
	var s := _st(shirt)
	_capsule(s, 0.07, 0.3, Vector3(0, -0.14, 0))
	var sk := _st(skin)
	_capsule(sk, 0.055, 0.42, Vector3(0, -0.4, 0))
	var mesh := ArrayMesh.new()
	s.commit(mesh)
	sk.commit(mesh)
	_cache[k] = mesh
	return mesh

static func _leg(pants: Color) -> ArrayMesh:
	var k := "leg|%s" % [pants]
	if _cache.has(k):
		return _cache[k]
	var p := _st(pants)
	_capsule(p, 0.095, 0.95, Vector3(0, -0.47, 0))
	var sh := _st(Color(0.92, 0.92, 0.92))
	_box(sh, Vector3(0.15, 0.09, 0.3), Vector3(0, -0.93, -0.06))
	var mesh := ArrayMesh.new()
	p.commit(mesh)
	sh.commit(mesh)
	_cache[k] = mesh
	return mesh

func _mi(mesh: Mesh, parent: Node3D, pos := Vector3.ZERO) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	parent.add_child(pivot)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	pivot.add_child(mi)
	return pivot

func build(shirt: Color, pants: Color, skin: Color, hair: Color, accent := Color(0, 0, 0, 0), cap := false) -> void:
	body = Node3D.new()
	add_child(body)
	_mi(_upper(shirt, pants, skin, hair, accent, cap), body)
	arm_l = _mi(_arm(shirt, skin), body, Vector3(-0.31, 1.52, 0))
	arm_r = _mi(_arm(shirt, skin), body, Vector3(0.31, 1.52, 0))
	leg_l = _mi(_leg(pants), body, Vector3(-0.12, 0.98, 0))
	leg_r = _mi(_leg(pants), body, Vector3(0.12, 0.98, 0))
	_t = randf() * TAU

## speed01: 0 parado, ~0.5 caminando, 1 corriendo.
func animate(delta: float, speed01: float, airborne := false) -> void:
	if body == null:
		return
	_t += delta * lerpf(4.0, 12.0, clampf(speed01, 0.0, 1.0))
	var amp := 0.75 * clampf(speed01, 0.0, 1.0)
	if airborne:
		leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.5, 10.0 * delta)
		leg_r.rotation.x = lerpf(leg_r.rotation.x, -0.4, 10.0 * delta)
		arm_l.rotation.x = lerpf(arm_l.rotation.x, 2.4, 10.0 * delta)
		arm_r.rotation.x = lerpf(arm_r.rotation.x, 2.4, 10.0 * delta)
		return
	var sw := sin(_t)
	if speed01 < 0.02:
		sw = 0.0
	leg_l.rotation.x = lerpf(leg_l.rotation.x, sw * amp, 18.0 * delta)
	leg_r.rotation.x = lerpf(leg_r.rotation.x, -sw * amp, 18.0 * delta)
	var idle := sin(Time.get_ticks_msec() * 0.002) * 0.03
	arm_l.rotation.x = lerpf(arm_l.rotation.x, -sw * amp * 0.9 + idle, 18.0 * delta)
	arm_r.rotation.x = lerpf(arm_r.rotation.x, sw * amp * 0.9 - idle, 18.0 * delta)
	body.position.y = absf(cos(_t)) * 0.05 * clampf(speed01, 0.0, 1.0)
	_lean = lerpf(_lean, clampf(speed01 - 0.5, 0.0, 0.5) * 0.35, 6.0 * delta)
	body.rotation.x = -_lean
