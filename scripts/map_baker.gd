class_name MapBaker
extends Node2D
## Dibuja UNA sola vez el mapa de Pasto (manzanas, parques, calles) en un SubViewport.
## GPS lo copia a una textura que usan el minimapa y el mapa completo.

var data: Dictionary
var origin := Vector2.ZERO
var sc := 1.25                     # pixeles por metro

const BG := Color(0.16, 0.19, 0.24)
const GREEN := Color(0.19, 0.33, 0.25)
const WATER := Color(0.16, 0.30, 0.45)
const PARKING := Color(0.22, 0.25, 0.31)
const BLD := Color(0.29, 0.33, 0.41)
const CASING := Color(0.06, 0.07, 0.09)
const MAIN_FILL := Color(0.97, 0.86, 0.46)
const MINOR_FILL := Color(0.80, 0.84, 0.90)
const SERVICE_FILL := Color(0.52, 0.57, 0.65)
const FOOT_FILL := Color(0.42, 0.52, 0.45)
const MAIN_TYPES := ["primary", "trunk", "secondary", "tertiary"]
const MINOR_TYPES := ["residential", "unclassified", "living_street"]
const FOOT_TYPES := ["footway", "path", "pedestrian", "steps", "track", "cycleway"]

func _p(a: Array) -> Vector2:
	return (Vector2(a[0], a[1]) - origin) * sc

func _poly(pts: Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	for a in pts:
		o.append(_p(a))
	return o

# Cada draw_colored_polygon / draw_circle crea buffers de GPU propios; con miles de
# poligonos se agotan los objetos de Vulkan (VkResult -10). Por eso toda la geometria
# se junta en pocas mallas (una por color/capa) y se dibuja con draw_mesh.
class Batch:
	var v := PackedVector2Array()
	var idx := PackedInt32Array()

	func poly(p: PackedVector2Array) -> void:
		if p.size() < 3:
			return
		var tri := Geometry2D.triangulate_polygon(p)
		if tri.is_empty():
			return
		var base := v.size()
		v.append_array(p)
		for t in tri:
			idx.append(base + t)

	func circle(c: Vector2, r: float, segs := 8) -> void:
		var base := v.size()
		v.append(c)
		for k in segs:
			var a := TAU * float(k) / float(segs)
			v.append(c + Vector2(cos(a), sin(a)) * r)
		for k in segs:
			idx.append(base)
			idx.append(base + 1 + k)
			idx.append(base + 1 + (k + 1) % segs)

	func line(pts: PackedVector2Array, width: float) -> void:
		var r := width * 0.5
		for i in range(pts.size() - 1):
			var a := pts[i]
			var b := pts[i + 1]
			var d := b - a
			if d.length() < 0.01:
				continue
			var n := Vector2(-d.y, d.x).normalized() * r
			var base := v.size()
			v.append(a + n)
			v.append(a - n)
			v.append(b - n)
			v.append(b + n)
			idx.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))
		for q in pts:
			circle(q, r, 8)

var _meshes: Array = []

func _flush(b: Batch, col: Color) -> void:
	if b.idx.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = b.v
	arr[Mesh.ARRAY_INDEX] = b.idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_meshes.append(m)                 # hay que conservarla mientras se dibuja
	draw_mesh(m, null, Transform2D.IDENTITY, col)

func _draw() -> void:
	var sz := Vector2(get_viewport().size)
	draw_rect(Rect2(Vector2.ZERO, sz), BG)
	# areas (parques, canchas, agua...), una malla por color
	var area_b: Dictionary = {}
	for a in data["areas"]:
		var col := GREEN
		match String(a["kind"]):
			"water": col = WATER
			"parking": col = PARKING
			"school", "hospital", "prison": col = Color(0.24, 0.28, 0.36)
			"cemetery": col = Color(0.22, 0.30, 0.27)
		if not area_b.has(col):
			area_b[col] = Batch.new()
		(area_b[col] as Batch).poly(_poly(a["pts"]))
	for col in area_b:
		_flush(area_b[col], col)
	# edificios
	var bb := Batch.new()
	for b in data["buildings"]:
		bb.poly(_poly(b["pts"]))
	_flush(bb, BLD)
	# calles: de menor a mayor importancia, cada grupo con su borde oscuro
	var groups: Array = [FOOT_TYPES, ["service"], MINOR_TYPES, MAIN_TYPES]
	var fills: Array = [FOOT_FILL, SERVICE_FILL, MINOR_FILL, MAIN_FILL]
	for gi in groups.size():
		var types: Array = groups[gi]
		var casing := Batch.new()
		var fill := Batch.new()
		for r in data["roads"]:
			if not (String(r["type"]) in types):
				continue
			var wd: float = maxf(float(r["w"]) * sc, 2.6)
			if gi == 0:
				wd = 2.4
			var ln := _poly(r["pts"])
			if gi > 0:
				casing.line(ln, wd + 3.0)
			fill.line(ln, wd)
		_flush(casing, CASING)
		_flush(fill, fills[gi])
