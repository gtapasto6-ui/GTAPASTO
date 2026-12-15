class_name GangAccessories
extends RefCounted
## Distintivo de cada pandilla (color propio) que se pega al hueso de la cabeza: bandana, gorra,
## gorro de lana (en Pasto hace frio) o pañoleta al cuello. Son mallas diminutas y compartidas.

enum Style { BANDANA, GORRA, GORRO, PANOLETA }
const HEAD_Y := 0.115          # centro de la cabeza sobre el hueso "Head" (m)
const HEAD_R := 0.096          # radio de la cabeza (m)
static var _meshes: Dictionary = {}
static var _mats: Dictionary = {}

static func _mat(c: Color) -> StandardMaterial3D:
	var k := c.to_html()
	if not _mats.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.92
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[k] = m
	return _mats[k]

static func _part(parent: Node3D, mesh: Mesh, c: Color, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(c)
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

static func _ring(r_in: float, r_out: float, key: String) -> Mesh:
	if not _meshes.has(key):
		var t := TorusMesh.new()
		t.inner_radius = r_in
		t.outer_radius = r_out
		t.rings = 14
		t.ring_segments = 6
		_meshes[key] = t
	return _meshes[key]

static func _dome(r: float, key: String) -> Mesh:
	if not _meshes.has(key):
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.is_hemisphere = true
		s.radial_segments = 14
		s.rings = 6
		_meshes[key] = s
	return _meshes[key]

static func _box(size: Vector3, key: String) -> Mesh:
	if not _meshes.has(key):
		var b := BoxMesh.new()
		b.size = size
		_meshes[key] = b
	return _meshes[key]

## Devuelve el nodo con el distintivo (en el espacio del hueso de la cabeza).
static func make(style: int, col: Color, accent: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Distintivo"
	match style:
		Style.BANDANA:       # banda en la frente con nudo atras
			_part(root, _ring(0.090, 0.103, "band"), col, Vector3(0, HEAD_Y + 0.02, 0.0))
			_part(root, _box(Vector3(0.05, 0.05, 0.03), "knot"), col, Vector3(0, HEAD_Y + 0.02, -0.108), Vector3(0.0, 0.0, 0.5))
		Style.GORRA:         # gorra beisbolera hacia adelante
			_part(root, _dome(0.106, "cap"), col, Vector3(0, HEAD_Y + 0.012, -0.004), Vector3.ZERO, Vector3(1.0, 0.8, 1.06))
			_part(root, _box(Vector3(0.15, 0.010, 0.085), "visor"), accent, Vector3(0, HEAD_Y + 0.028, 0.118), Vector3(-0.12, 0.0, 0.0))
		Style.GORRO:         # gorro de lana con ribete
			_part(root, _dome(0.112, "beanie"), col, Vector3(0, HEAD_Y + 0.012, -0.004), Vector3.ZERO, Vector3(1.0, 0.86, 1.06))
			_part(root, _ring(0.094, 0.113, "rim"), accent, Vector3(0, HEAD_Y + 0.016, -0.004), Vector3.ZERO, Vector3(1.0, 1.0, 1.06))
		_:                   # pañoleta al cuello
			_part(root, _ring(0.07, 0.092, "scarf"), col, Vector3(0, -0.01, 0.0))
			_part(root, _box(Vector3(0.07, 0.07, 0.02), "scarf_tip"), accent, Vector3(0, -0.06, 0.085), Vector3(0.0, 0.0, 0.78))
	return root
