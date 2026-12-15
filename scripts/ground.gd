class_name Ground
extends RefCounted
## Altura del terreno (rejilla de data/terrain.bin) para que calles, casas, carros y gente sigan la ladera.

static var nx := 0
static var nz := 0
static var cell := 3.0
static var x0 := 0.0
static var z0 := 0.0
static var hs := PackedFloat32Array()
static var loaded := false

static func load_terrain() -> bool:
	var f := FileAccess.open("res://data/terrain.bin", FileAccess.READ)
	if f == null:
		push_warning("Sin data/terrain.bin: terreno plano")
		return false
	f.get_buffer(4)
	nx = f.get_32()
	nz = f.get_32()
	cell = f.get_float()
	x0 = f.get_float()
	z0 = f.get_float()
	hs = f.get_buffer(nx * nz * 4).to_float32_array()
	loaded = true
	return true

static func h(x: float, z: float) -> float:
	if not loaded:
		return 0.0
	var fx := clampf((x - x0) / cell, 0.0, nx - 1.001)
	var fz := clampf((z - z0) / cell, 0.0, nz - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var a := hs[iz * nx + ix]
	var b := hs[iz * nx + ix + 1]
	var c := hs[(iz + 1) * nx + ix]
	var d := hs[(iz + 1) * nx + ix + 1]
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)

static func normal(x: float, z: float) -> Vector3:
	var e := cell
	var dx := h(x + e, z) - h(x - e, z)
	var dz := h(x, z + e) - h(x, z - e)
	return Vector3(-dx, 2.0 * e, -dz).normalized()

## distancia fuera del rectangulo de terreno (0 dentro)
static func outside_dist(x: float, z: float) -> float:
	if not loaded:
		return 0.0
	var ex := maxf(maxf(x0 - x, x - (x0 + (nx - 1) * cell)), 0.0)
	var ez := maxf(maxf(z0 - z, z - (z0 + (nz - 1) * cell)), 0.0)
	return Vector2(ex, ez).length()
