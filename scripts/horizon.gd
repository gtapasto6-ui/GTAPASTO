class_name Horizon
extends Node3D
## Volcan Galeras y montanas que rodean Pasto (valle de Atriz). SOLO relieve visual: sin colision,
## sin calles, sin casas. Datos: data/horizon.bin (relieve) + data/horizon.png (color pintado),
## generados con tools/build_horizon.py. Una sola malla por baldosa, 3 niveles de detalle, sin sombras.

const TILE := 3200.0                       # lado de cada baldosa (m)
const LOD_STEP := [100.0, 200.0, 400.0]    # separacion de vertices: cerca / media / lejos
const R_MAX := 24500.0                     # radio maximo desde el centro del mapa
const RELIEF := 1.2                        # 1.0 = alturas reales. >1 exagera las montanas (ej. 1.15)
const TILE_X0 := -22400.0
const TILE_Z0 := -20800.0
const NTX := 14
const NTZ := 12
## Posiciones (X este, Z sur, origen Plaza de Narino). Galeras: 1.22111 N, 77.35917 O.
const GALERAS := Vector2(-8658.0, -795.0)
const MORASURCO := Vector2(-1900.0, -7300.0)

var nx := 0
var nz := 0
var cell := 50.0
var fx0 := 0.0
var fz0 := 0.0
var hs := PackedFloat32Array()
var mat: ShaderMaterial
var center := Vector2.ZERO
var tri_count := 0
var tile_count := 0

func build(center_: Vector2) -> bool:
	center = center_
	if not _load_field():
		push_warning("Sin data/horizon.bin: no hay montanas")
		return false
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/horizon.gdshader")
	var src := load("res://data/horizon.png") as Texture2D
	var img: Image = null
	if src != null:
		img = src.get_image()
		if img != null and img.is_compressed():
			img.decompress()
	if img == null or img.is_empty():
		push_warning("Falta data/horizon.png")
		img = Image.create(8, 8, false, Image.FORMAT_RGB8)
		img.fill(Color(0.3, 0.42, 0.22))
	img.generate_mipmaps()
	mat.set_shader_parameter("albedo_map", ImageTexture.create_from_image(img))
	mat.set_shader_parameter("map_rect", Vector4(fx0, fz0, (nx - 1) * cell, (nz - 1) * cell))
	for tz in range(NTZ):
		for tx in range(NTX):
			_make_tile(tx, tz)
	return true

func _load_field() -> bool:
	var f := FileAccess.open("res://data/horizon.bin", FileAccess.READ)
	if f == null:
		return false
	f.get_buffer(4)
	nx = f.get_32()
	nz = f.get_32()
	cell = f.get_float()
	fx0 = f.get_float()
	fz0 = f.get_float()
	hs = f.get_buffer(nx * nz * 4).to_float32_array()
	return hs.size() == nx * nz

## Relieve de las montanas (bilineal sobre la rejilla).
func _hf(x: float, z: float) -> float:
	var fx := clampf((x - fx0) / cell, 0.0, nx - 1.001)
	var fz := clampf((z - fz0) / cell, 0.0, nz - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var k := iz * nx + ix
	var a: float = hs[k]
	var b: float = hs[k + 1]
	var c: float = hs[k + nx]
	var d: float = hs[k + nx + 1]
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)

## Altura final: bajo el mapa de calles queda 9 m debajo del suelo (oculta); fuera de el, sube suave
## desde la altura del borde del mapa hasta el relieve de las montanas en ~1100 m.
func height(x: float, z: float) -> float:
	var h := _hf(x, z) * RELIEF
	if not Ground.loaded:
		return h
	var gx1 := Ground.x0 + (Ground.nx - 1) * Ground.cell
	var gz1 := Ground.z0 + (Ground.nz - 1) * Ground.cell
	var dx := maxf(Ground.x0 - x, x - gx1)
	var dz := maxf(Ground.z0 - z, z - gz1)
	var gh := Ground.h(x, z)
	if dx < 0.0 and dz < 0.0:
		var depth := -maxf(dx, dz)
		return gh - lerpf(0.4, 9.0, clampf(depth / 20.0, 0.0, 1.0))
	var od := Vector2(maxf(dx, 0.0), maxf(dz, 0.0)).length()
	return lerpf(gh - 0.4, h, smoothstep(0.0, 1100.0, od))

func _rect_dist(p: Vector2) -> float:
	if not Ground.loaded:
		return p.distance_to(center)
	var gx1 := Ground.x0 + (Ground.nx - 1) * Ground.cell
	var gz1 := Ground.z0 + (Ground.nz - 1) * Ground.cell
	var dx := maxf(maxf(Ground.x0 - p.x, p.x - gx1), 0.0)
	var dz := maxf(maxf(Ground.z0 - p.y, p.y - gz1), 0.0)
	return Vector2(dx, dz).length()

func _tile_inside_ground(ox: float, oz: float) -> bool:
	if not Ground.loaded:
		return false
	var gx1 := Ground.x0 + (Ground.nx - 1) * Ground.cell
	var gz1 := Ground.z0 + (Ground.nz - 1) * Ground.cell
	return ox >= Ground.x0 + 200.0 and ox + TILE <= gx1 - 200.0 and oz >= Ground.z0 + 200.0 and oz + TILE <= gz1 - 200.0

func _pick_lod(c: Vector2) -> int:
	var dc := _rect_dist(c)
	var dg := c.distance_to(GALERAS)
	var dm := c.distance_to(MORASURCO)
	if dc < 3300.0 or dg < 5200.0:
		return 0
	if dc < 12500.0 or dg < 9500.0 or dm < 4500.0:
		return 1
	return 2

func _make_tile(tx: int, tz: int) -> void:
	var ox := TILE_X0 + tx * TILE
	var oz := TILE_Z0 + tz * TILE
	var c := Vector2(ox + TILE * 0.5, oz + TILE * 0.5)
	if c.distance_to(center) > R_MAX:
		return
	if _tile_inside_ground(ox, oz):
		return
	var lod := _pick_lod(c)
	var s: float = LOD_STEP[lod]
	var n := int(round(TILE / s))
	var w := n + 3                       # alturas con 1 vertice extra por lado (para normales)
	var hh := PackedFloat32Array()
	hh.resize(w * w)
	for j in range(w):
		for i in range(w):
			hh[j * w + i] = height(ox + (i - 1) * s, oz + (j - 1) * s)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	var side := n + 1
	verts.resize(side * side)
	norms.resize(side * side)
	for j in range(side):
		for i in range(side):
			var k := (j + 1) * w + (i + 1)
			var hl: float = hh[k - 1]
			var hr: float = hh[k + 1]
			var hd: float = hh[k - w]
			var hu: float = hh[k + w]
			verts[j * side + i] = Vector3(ox + i * s, hh[k], oz + j * s)
			norms[j * side + i] = Vector3(hl - hr, 2.0 * s, hd - hu).normalized()
	idx.resize(n * n * 6)
	var q := 0
	for j in range(n):
		for i in range(n):
			var a := j * side + i
			var b := a + side
			idx[q] = a; idx[q + 1] = a + 1; idx[q + 2] = b
			idx[q + 3] = a + 1; idx[q + 4] = b + 1; idx[q + 5] = b
			q += 6
	# faldon: baja el borde de la baldosa para que no se vean grietas entre niveles de detalle
	var drop := s * 0.9 + 30.0
	var edge: Array = []
	for i in range(side):
		edge.append(i)                                   # norte
	for j in range(1, side):
		edge.append(j * side + n)                        # este
	for i in range(n - 1, -1, -1):
		edge.append(n * side + i)                        # sur
	for j in range(n - 1, 0, -1):
		edge.append(j * side)                            # oeste
	var base := verts.size()
	for e in edge:
		var v: Vector3 = verts[e]
		verts.append(Vector3(v.x, v.y - drop, v.z))
		norms.append(norms[e])
	var m := edge.size()
	for t in range(m):
		var t2 := (t + 1) % m
		var a2: int = edge[t]
		var b2: int = edge[t2]
		idx.append_array(PackedInt32Array([a2, b2, base + t, b2, base + t2, base + t]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	tile_count += 1
	tri_count += idx.size() / 3

## Lo llama DayNight en cada cuadro: luz, color de la bruma y de las nubes segun la hora y el clima.
func set_env(sun_dir: Vector3, sun_col: Color, moon_dir: Vector3, moon_col: Color, amb: Color,
		haze: Color, cloud: Color, overcast: float, day: float) -> void:
	if mat == null:
		return
	mat.set_shader_parameter("sun_dir", sun_dir)
	mat.set_shader_parameter("sun_col", sun_col)
	mat.set_shader_parameter("moon_dir", moon_dir)
	mat.set_shader_parameter("moon_col", moon_col)
	mat.set_shader_parameter("amb_col", amb)
	mat.set_shader_parameter("haze_col", haze)
	mat.set_shader_parameter("cloud_col", cloud)
	mat.set_shader_parameter("haze_dist", lerpf(17500.0, 11500.0, overcast))
	mat.set_shader_parameter("mist", lerpf(0.35, 0.6, overcast) * lerpf(0.5, 1.0, day))
	# Pasto casi siempre tiene nubes sobre el Galeras: la cima (~2100 m con RELIEF 1.2) queda con su gorro de nubes; nublado baja a las laderas
	mat.set_shader_parameter("cloud_base", lerpf(1900.0, 1100.0, clampf(overcast * 1.2, 0.0, 1.0)))
	mat.set_shader_parameter("cloud_cover", lerpf(0.55, 0.98, overcast))
