class_name Landmarks
extends RefCounted
## Lugares reales de la expansion: iglesias, colegios, hospital, carcel, cementerio, canchas,
## parques infantiles, polideportivos, muros y el rio Pasto. Usa las mallas por bloque de CityBuilder.

const CREAM := Color(0.93, 0.89, 0.76)
const WHITE := Color(0.94, 0.94, 0.91)
const GRAY := Color(0.60, 0.60, 0.57)
const IRON := Color(0.16, 0.18, 0.20)
const RED := Color(0.72, 0.13, 0.11)
const GREEN := Color(0.10, 0.42, 0.24)
const YELLOW := Color(0.95, 0.76, 0.14)
const BLUE := Color(0.15, 0.34, 0.68)

var city: CityBuilder
var data: Dictionary
var chunks: Dictionary

func _init(c: CityBuilder, d: Dictionary, ch: Dictionary) -> void:
	city = c
	data = d
	chunks = ch

# ------------------------------------------------------------ utilidades
func _c(p: Vector2) -> Dictionary:
	return city._chunk(chunks, Vector2i(floori(p.x / CityBuilder.CHUNK), floori(p.y / CityBuilder.CHUNK)))

func _det(p: Vector2) -> SurfaceTool:
	return city._surf(_c(p), "detail")

func _v3(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)

## caja orientada: u = direccion del ancho en el plano
func box(p: Vector2, y: float, u: Vector2, w: float, h: float, d: float, col: Color, solid := false) -> void:
	var uu := Vector3(u.x, 0, u.y)
	var nn := Vector3(-u.y, 0, u.x)
	city._obox(_det(p), Vector3(p.x, y + h * 0.5, p.y), uu, nn, Vector3(w, h, d), col)
	if solid:
		var n2 := Vector2(-u.y, u.x)
		var q := [p - u * w * 0.5 - n2 * d * 0.5, p + u * w * 0.5 - n2 * d * 0.5, p + u * w * 0.5 + n2 * d * 0.5, p - u * w * 0.5 + n2 * d * 0.5]
		for i in 4:
			solid_wall(q[i], q[(i + 1) % 4], y, y, h)

func solid_wall(a: Vector2, b: Vector2, ya: float, yb: float, h: float) -> void:
	var c := _c(a)
	var f: Array = c["faces"]
	var a0 := _v3(a, ya); var b0 := _v3(b, yb); var b1 := _v3(b, yb + h); var a1 := _v3(a, ya + h)
	f.append(a0); f.append(b0); f.append(b1)
	f.append(a0); f.append(b1); f.append(a1)

func flat_quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, y: float, col: Color) -> void:
	city._quad3(_det(a), _v3(a, y), _v3(b, y), _v3(c, y), _v3(d, y), col)

func line(a: Vector2, b: Vector2, y: float, width: float, col: Color) -> void:
	var n := (b - a).orthogonal().normalized() * width * 0.5
	flat_quad(a - n, b - n, b + n, a + n, y, col)

func ring(ctr: Vector2, r: float, y: float, col: Color, a0 := 0.0, a1 := TAU) -> void:
	var n := 20
	for i in n:
		var t0 := lerpf(a0, a1, float(i) / n)
		var t1 := lerpf(a0, a1, float(i + 1) / n)
		line(ctr + Vector2(cos(t0), sin(t0)) * r, ctr + Vector2(cos(t1), sin(t1)) * r, y, 0.09, col)

static func poly_of(pts: Array) -> PackedVector2Array:
	var p := PackedVector2Array()
	for q in pts:
		p.append(Vector2(q[0], q[1]))
	return p

## rectangulo orientado: [centro, u (eje largo), v, largo, ancho]
static func obb(poly: PackedVector2Array) -> Array:
	var u := Vector2.RIGHT
	var best := 0.0
	for i in poly.size():
		var e := poly[(i + 1) % poly.size()] - poly[i]
		if e.length() > best:
			best = e.length()
			u = e.normalized()
	var v := u.orthogonal()
	var mn := Vector2(1e9, 1e9)
	var mx := -mn
	for q in poly:
		var l := Vector2(q.dot(u), q.dot(v))
		mn = mn.min(l)
		mx = mx.max(l)
	var m := (mn + mx) * 0.5
	var c := u * m.x + v * m.y
	var L := mx.x - mn.x
	var W := mx.y - mn.y
	if W > L:
		return [c, v, -u, W, L]
	return [c, u, v, L, W]

func sign_text(text: String, pos: Vector3, facing: Vector2, size := 0.5, col := Color.WHITE) -> void:
	if text == "":
		return
	if city != null and city._collecting_signs:
		city._sign(text.to_upper(), pos, Vector3(facing.x, 0.0, facing.y), maxf(size * 6.0, 2.5), col, Color(0.08, 0.10, 0.14))
		return
	var lb := Label3D.new()
	lb.text = text.to_upper()
	lb.font_size = 64
	lb.pixel_size = size / 64.0
	lb.outline_size = 14
	lb.modulate = col
	lb.outline_modulate = Color(0.08, 0.10, 0.14)
	lb.width = 900.0
	lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lb.double_sided = false
	lb.visibility_range_end = 150.0
	lb.position = pos
	lb.rotation.y = atan2(facing.x, facing.y)
	city.add_child(lb)

## lado del poligono que mejor da a la calle: [a, b, normal hacia afuera]
func front_edge(poly: PackedVector2Array) -> Array:
	var ccw := city._signed_area(poly) > 0.0
	var best := -1e9
	var res := []
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var l := a.distance_to(b)
		if l < 2.0:
			continue
		var d := (b - a) / l
		var out := Vector2(d.y, -d.x) if ccw else Vector2(-d.y, d.x)
		var dr := city._dist_to_road((a + b) * 0.5 + out * 0.3)
		var score := minf(l, 12.0) - minf(float(dr[0]), 40.0) * 1.5
		if ((dr[1] as Vector2) - (a + b) * 0.5).dot(out) < 0.0:
			score -= 30.0
		if score > best:
			best = score
			res = [a, b, out]
	return res

func blocked(p: Vector2, margin := 1.0) -> bool:
	return city.point_in_building(p) or float(city._dist_to_road(p)[0]) < margin

func cross(p: Vector2, y: float, u: Vector2, h: float, col: Color) -> void:
	box(p, y, u, h * 0.09, h, h * 0.09, col)
	box(p, y + h * 0.65, u, h * 0.5, h * 0.09, h * 0.09, col)

func door(a: Vector2, out: Vector2, d: Vector2, y: float, w: float, h: float, col: Color) -> void:
	box(a + out * 0.06, y, d, w + 0.3, h + 0.15, 0.06, WHITE.darkened(0.15))
	box(a + out * 0.1, y, d, w, h, 0.06, col)
	box(a + out * 0.14, y, d, 0.06, h, 0.02, col.darkened(0.4))

# ------------------------------------------------------------ edificios institucionales
func building(bd: Dictionary, poly: PackedVector2Array, i: int) -> void:
	var use: String = bd["use"]
	if use == "sports_roof":
		_roof_court(bd, poly)
		return
	var o := obb(poly)
	var c := _c(o[0])
	var y0: float = float(bd.get("y0", 0.0))
	var floors := 2
	var wall := CREAM
	var band := RED.darkened(0.15)
	match use:
		"church", "shrine":
			floors = 2; wall = WHITE if i % 2 == 0 else CREAM; band = Color(0.62, 0.30, 0.20)
		"hospital":
			floors = 3; wall = WHITE; band = Color(0.2, 0.55, 0.75)
		"police":
			floors = 2; wall = WHITE; band = GREEN
		"prison":
			floors = 3; wall = Color(0.72, 0.71, 0.68); band = GRAY.darkened(0.2)
		"community":
			floors = 1; wall = Color(0.96, 0.80, 0.45); band = GREEN
		"library":
			floors = 2; wall = Color(0.80, 0.46, 0.32); band = WHITE
		"restaurant", "pharmacy", "music_school":
			floors = 2; wall = WHITE; band = RED if use == "restaurant" else (GREEN if use == "pharmacy" else BLUE)
		"school":
			floors = 2
	if float(bd.get("h", 0.0)) > 0.0:
		floors = clampi(int(round(float(bd["h"]) / 3.0)), 1, 4)
	if use == "church":
		floors = 2
	var H := 3.0 * floors
	var ccw := city._signed_area(poly) > 0.0
	var tex := "plaster_blank" if use in ["church", "shrine", "prison"] else "plaster_bigwin"
	for k in poly.size():
		var a := poly[k]
		var b := poly[(k + 1) % poly.size()]
		var l := a.distance_to(b)
		if l < 0.05:
			continue
		var gl := minf(Ground.h(a.x, a.y), Ground.h(b.x, b.y)) - 0.2
		var d := (b - a) / l
		var out := Vector2(d.y, -d.x) if ccw else Vector2(-d.y, d.x)
		if gl < y0:
			city._quad3(_det(o[0]), _v3(a, gl), _v3(b, gl), _v3(b, y0), _v3(a, y0), GRAY)
			solid_wall(a, b, gl, gl, y0 - gl)
		for f in floors:
			var surf := tex if l >= 3.0 else "plaster_blank"
			city._wall(c, surf, a, b, y0, 3.0 * f, 3.0 * f + 3.0, maxf(1.0, roundf(l / 4.0)), wall, true)
			# franja de color entre pisos y zocalo
			var m := (a + b) * 0.5 + out * 0.04
			box(m, y0 + 3.0 * f + (0.0 if f == 0 else -0.12), d, l, 0.7 if f == 0 else 0.24, 0.06, band)
	if use == "church":      # vitrales a los costados
		for k in poly.size():
			var a := poly[k]
			var b := poly[(k + 1) % poly.size()]
			var l := a.distance_to(b)
			if l < 6.0:
				continue
			var d := (b - a) / l
			var out := Vector2(d.y, -d.x) if ccw else Vector2(-d.y, d.x)
			var fr := front_edge(poly)
			if not fr.is_empty() and a == fr[0]:
				continue
			for j in int(l / 3.5):
				var m := a + d * (1.9 + j * 3.5) + out * 0.07
				box(m, y0 + 1.5, d, 1.1, 2.9, 0.05, Color(0.62, 0.30, 0.20))
				box(m + out * 0.03, y0 + 1.65, d, 0.8, 2.6, 0.04, [BLUE, RED.darkened(0.3), GREEN][j % 3])
	var fe := front_edge(poly)
	if fe.is_empty():
		return
	var fa: Vector2 = fe[0]
	var fb: Vector2 = fe[1]
	var out: Vector2 = fe[2]
	var d := (fb - fa).normalized()
	var mid := (fa + fb) * 0.5
	var fl := fa.distance_to(fb)
	var label: String = bd.get("label", "")
	if use == "church":
		_church_top(poly, o, y0, H, wall, mid, d, out, fl)
		sign_text(label, _v3(mid + out * 0.25, y0 + 3.5), out, 0.38)
		return
	city._flat_roof(c, poly, y0 + H, band.lerp(WHITE, 0.3), 100.0, i, false, wall)
	door(mid, out, d, y0, minf(2.2, fl * 0.5), 2.4, band.darkened(0.2))
	box(mid + out * 0.55, y0 + 2.65, d, minf(3.4, fl), 0.14, 1.1, band)     # alero de la entrada
	sign_text(label, _v3(mid + out * 0.2, y0 + minf(H - 0.4, 3.45)), out, 0.4)
	if use == "hospital":
		var s := mid + out * 0.22 + d * minf(fl * 0.32, 5.0)
		box(s, y0 + H - 2.0, d, 1.5, 0.45, 0.08, RED)
		box(s, y0 + H - 2.52, d, 0.45, 1.5, 0.08, RED)
		sign_text("Urgencias", _v3(mid + out * 1.15, y0 + 2.7), out, 0.28, Color(1, 0.35, 0.3))
	if use == "police":
		box(mid + d * minf(fl * 0.4, 3.0) + out * 0.3, y0 + H, d, 0.08, 2.6, 0.08, GRAY)
		for j in 3:
			box(mid + d * (minf(fl * 0.4, 3.0) + 0.5) + out * 0.3, y0 + H + 2.2 - 0.28 * j, d, 0.9, 0.28, 0.03, [YELLOW, BLUE, RED][j])

func _church_top(poly: PackedVector2Array, o: Array, y0: float, H: float, wall: Color, mid: Vector2, d: Vector2, out: Vector2, fl: float) -> void:
	var ctr: Vector2 = o[0]
	var u: Vector2 = o[1]
	var v: Vector2 = o[2]
	var hl: float = o[3] * 0.5
	var hw: float = o[4] * 0.5
	var c := _c(ctr)
	city._flat_roof(c, poly, y0 + H, wall, 100.0, 7, false, wall)
	# techo de teja a dos aguas sobre el eje largo
	var rect := PackedVector2Array([ctr - u * hl - v * hw, ctr + u * hl - v * hw, ctr + u * hl + v * hw, ctr - u * hl + v * hw])
	city._gable(c, rect, y0 + H + 0.45, wall, 3)
	# torre del campanario a un lado de la fachada
	var tw := clampf(fl * 0.24, 2.2, 3.6)
	var tp := mid + d * (fl * 0.5 - tw * 0.55) - out * (tw * 0.45)
	var th := H + 4.5
	box(tp, y0, d, tw, th, tw, wall, true)
	box(tp, y0 + H + 0.6, d, tw + 0.25, 0.25, tw + 0.25, Color(0.62, 0.30, 0.20))
	for side in [d, -d, out, -out]:
		var sd: Vector2 = side
		box(tp + sd * (tw * 0.5 + 0.03), y0 + H + 2.0, sd.orthogonal(), tw * 0.42, 1.6, 0.06, IRON)
	var det := _det(ctr)
	var apex := _v3(tp, y0 + th + 2.0)
	var r := tw * 0.62
	var q := [tp + d * r + out * r, tp - d * r + out * r, tp - d * r - out * r, tp + d * r - out * r]
	for k in 4:
		var A: Vector2 = q[k]
		var B: Vector2 = q[(k + 1) % 4]
		city._tri(det, _v3(A, y0 + th), _v3(B, y0 + th), apex, Vector2(), Vector2(), Vector2(), Color(0.55, 0.22, 0.14))
	cross(tp, y0 + th + 2.0, d, 1.3, IRON)
	# portada: puerta en arco, roseton y cruz
	var dw := minf(2.6, fl * 0.35)
	door(mid, out, d, y0, dw, 2.9, Color(0.36, 0.20, 0.11))
	for k in 5:
		box(mid + out * 0.1, y0 + 2.9 + k * 0.16, d, dw * cos(k * 0.29), 0.17, 0.06, Color(0.36, 0.20, 0.11))
	for k in 3:
		box(mid + out * 0.12, y0 + 4.5 + k * 0.28, d, [0.6, 1.1, 0.6][k], 0.28, 0.06, BLUE)
	cross(mid + out * 0.2, y0 + H + 0.45, d, 1.2, WHITE)
	box(mid + out * 0.8, y0 - 0.15, d, dw + 1.4, 0.2, 1.5, GRAY)

func _roof_court(bd: Dictionary, poly: PackedVector2Array) -> void:
	var o := obb(poly)
	var ctr: Vector2 = o[0]
	var u: Vector2 = o[1]
	var v: Vector2 = o[2]
	var hl: float = o[3] * 0.5
	var hw: float = o[4] * 0.5
	var y := Ground.h(ctr.x, ctr.y)
	var h := 6.0 if hw > 5.0 else 3.2
	var n := maxi(1, int(round(hl * 2.0 / 7.0)))
	for k in n + 1:
		var s := -hl + 2.0 * hl * k / n
		for side: float in [-1.0, 1.0]:
			var p: Vector2 = ctr + u * s + v * hw * side
			var gy := Ground.h(p.x, p.y) - 0.2
			box(p, gy, u, 0.28, y + h - gy, 0.28, BLUE, true)
	var steps := 8 if hw > 5.0 else 2
	var st := city._surf(_c(ctr), "zinc")
	for k in steps:
		var t0 := -1.0 + 2.0 * k / steps
		var t1 := -1.0 + 2.0 * (k + 1) / steps
		var h0 := y + h + (1.0 - t0 * t0) * hw * 0.25
		var h1 := y + h + (1.0 - t1 * t1) * hw * 0.25
		var a := _v3(ctr - u * hl + v * hw * t0, h0)
		var b := _v3(ctr + u * hl + v * hw * t0, h0)
		var c := _v3(ctr + u * hl + v * hw * t1, h1)
		var e := _v3(ctr - u * hl + v * hw * t1, h1)
		city._tri(st, a, b, c, Vector2(0, t0), Vector2(hl, t0), Vector2(hl, t1), Color.WHITE)
		city._tri(st, a, c, e, Vector2(0, t0), Vector2(hl, t1), Vector2(0, t1), Color.WHITE)
	sign_text(bd.get("label", ""), _v3(ctr + v * (hw + 0.2), y + h - 0.4), v, 0.5)

# ------------------------------------------------------------ lugares al aire libre
func find_hospital_exit() -> void:
	for p in data.get("places", []):
		if String(p.get("kind", "")) != "hospital":
			continue
		if not String(p.get("name", "")).to_lower().contains("civil"):
			continue
		var poly := poly_of(p["pts"])
		if poly.size() < 3:
			continue
		var c := Vector2.ZERO
		for q in poly:
			c += q
		c /= float(poly.size())
		var dr: Array = city._dist_to_road(c)
		var rp: Vector2 = dr[1]
		var out_v := (rp - c).normalized()
		city.hospital_exit = rp
		city.hospital_out = out_v if out_v.length() > 0.01 else Vector2(0, 1)
		return

func build_place(p: Dictionary) -> void:
	var poly := poly_of(p["pts"])
	if poly.is_empty():
		return
	if p["kind"] == "cross":
		_monument_cross(poly[0], p["name"])
		return
	if p["kind"] == "shrine":
		var s := Vector2.ZERO
		for q in poly:
			s += q
		_shrine(s / poly.size(), p["name"])
		return
	if p["node"] or poly.size() < 3:
		return
	match p["kind"]:
		"pitch": _pitch(p, poly)
		"playground": _playground(p, poly)
		"school": _compound(poly, p["name"], 1.0, CREAM, true)
		"hospital": _compound(poly, p["name"], 0.8, WHITE, true)
		"prison": _prison(poly)
		"cemetery": _cemetery(poly, p["name"])
		"park": _park(p, poly)
		"pool": _water(poly, p, true)
		"water": _water(poly, p, false)

func build_places() -> void:
	for p in data.get("places", []):
		build_place(p)

func _monument_cross(p: Vector2, name: String) -> void:
	var y := Ground.h(p.x, p.y)
	box(p, y - 0.3, Vector2.RIGHT, 2.4, 0.8, 2.4, GRAY, true)
	box(p, y + 0.5, Vector2.RIGHT, 1.4, 0.6, 1.4, WHITE)
	cross(p, y + 1.1, Vector2.RIGHT, 6.0, WHITE)
	sign_text(name, _v3(p + Vector2(0, 1.25), y + 0.2), Vector2.DOWN, 0.22)

func _shrine(p: Vector2, name: String) -> void:
	if city.point_in_building(p):
		return
	var dr := city._dist_to_road(p)
	var out := ((dr[1] as Vector2) - p).normalized()
	if float(dr[0]) < 0.8:
		p -= out * (1.2 - float(dr[0]))
	var d := out.orthogonal()
	var y := Ground.h(p.x, p.y)
	box(p, y - 0.2, d, 1.2, 1.4, 1.2, GRAY, true)
	box(p, y + 1.2, d, 0.55, 1.1, 0.38, BLUE if name.begins_with("Virgen") else WHITE)
	box(p, y + 2.3, d, 0.30, 0.34, 0.30, Color(0.85, 0.66, 0.52))
	box(p, y + 2.65, d, 0.5, 0.06, 0.5, YELLOW)
	for s: float in [-1.0, 1.0]:
		box(p + d * 0.42 * s + out * 0.05, y + 1.7, d, 0.32, 0.12, 0.12, WHITE)
	sign_text(name, _v3(p + out * 0.65, y + 0.8), out, 0.18)

func _pitch(p: Dictionary, poly: PackedVector2Array) -> void:
	var o := obb(poly)
	var ctr: Vector2 = o[0]
	var u: Vector2 = o[1]
	var v: Vector2 = o[2]
	var hl: float = o[3] * 0.5
	var hw: float = o[4] * 0.5
	if hw < 2.0:
		return
	var y: float = float(p.get("y", Ground.h(ctr.x, ctr.y))) + 0.05
	var sport: String = p.get("sport", "")
	var soccer := sport == "soccer"
	var chaza := sport == "chaza"
	var floor_col: Color = Color(0.07, 0.17, 0.05) if soccer else (Color(0.24, 0.15, 0.08) if chaza else [Color(0.07, 0.19, 0.12), Color(0.09, 0.13, 0.22), Color(0.17, 0.18, 0.18)][absi(int(ctr.x + ctr.y)) % 3])
	var idx := Geometry2D.triangulate_polygon(poly)
	var det := _det(ctr)
	for t in range(0, idx.size(), 3):
		city._tri(det, _v3(poly[idx[t]], y), _v3(poly[idx[t + 1]], y), _v3(poly[idx[t + 2]], y), Vector2(), Vector2(), Vector2(), floor_col)
	var L := hl - 0.6
	var W := hw - 0.6
	var yl := y + 0.015
	var P := func(a: float, b: float) -> Vector2: return ctr + u * a + v * b
	for e in [[-L, -W, L, -W], [L, -W, L, W], [L, W, -L, W], [-L, W, -L, -W], [0.0, -W, 0.0, W]]:
		line(P.call(e[0], e[1]), P.call(e[2], e[3]), yl, 0.1, WHITE)
	if chaza:
		for s: float in [-0.5, 0.5]:
			line(P.call(L * s, -W), P.call(L * s, W), yl, 0.1, WHITE)
		sign_text(p.get("name", "") if p.get("name", "") != "" else "Cancha de chaza", _v3(P.call(0.0, hw + 0.4), y + 1.4), v, 0.35)
		return
	ring(ctr, minf(1.8, W * 0.5), yl, WHITE)
	var gw := minf(3.0, W * 0.9) if not soccer else minf(7.0, W)
	var gh := 2.0 if not soccer else 2.4
	for s: float in [-1.0, 1.0]:
		var gx: float = L * s
		for side: float in [-0.5, 0.5]:
			box(P.call(gx, gw * side), y, u, 0.1, gh, 0.1, WHITE, true)
			box(P.call(gx + 0.45 * s, gw * side), y + gh - 0.1, u, 0.9, 0.07, 0.07, WHITE)
		box(P.call(gx, 0.0), y + gh - 0.1, v, gw, 0.1, 0.1, WHITE)
		box(P.call(gx + 0.9 * s, 0.0), y + gh - 0.1, v, gw, 0.05, 0.05, GRAY)
		for k in 7:
			box(P.call(gx + 0.9 * s, gw * (k / 6.0 - 0.5)), y, u, 0.025, gh - 0.1, 0.025, GRAY)
		ring(P.call(gx, 0.0), minf(3.0, W * 0.75), yl, YELLOW, u.angle() + (PI * 0.5 if s > 0 else -PI * 0.5), u.angle() + (PI * 1.5 if s > 0 else PI * 0.5))
		if sport.contains("basketball"):
			var hp: Vector2 = P.call(gx + 0.45 * s, 0.0)
			box(hp, y, u, 0.14, 3.4, 0.14, BLUE)
			box(hp - u * 0.35 * s, y + 3.0, v, 1.7, 1.0, 0.06, WHITE)
			box(hp - u * 0.6 * s, y + 3.05, v, 0.45, 0.05, 0.45, Color(0.95, 0.4, 0.05))
	var name: String = p.get("name", "")
	if name != "":
		box(P.call(-L * 0.5, hw + 0.35), y, u, 0.1, 1.9, 0.1, IRON)
		sign_text(name, _v3(P.call(-L * 0.5, hw + 0.45), y + 2.1), v, 0.3)

func _playground(p: Dictionary, poly: PackedVector2Array) -> void:
	var o := obb(poly)
	var ctr: Vector2 = o[0]
	var u: Vector2 = o[1]
	var v: Vector2 = o[2]
	var s := clampf(float(o[4]) / 9.0, 0.45, 1.0)
	if city.point_in_building(ctr):
		return
	var y: float = float(p.get("y", Ground.h(ctr.x, ctr.y)))
	# rodadero
	var r := ctr - u * 2.8 * s
	box(r, y, u, 1.0, 1.5, 1.0, YELLOW, true)
	for k in 6:
		box(r + u * (0.7 + k * 0.38), y + 1.35 - k * 0.24, u, 0.4, 0.1, 0.7, RED)
		if k < 4:
			box(r - u * (0.65 + k * 0.2), y, u, 0.15, 1.3 - k * 0.33, 0.7, BLUE)
	# columpios
	var c := ctr + u * 2.2 * s + v * 1.2 * s
	for side: float in [-1.6, 1.6]:
		box(c + u * side, y, u, 0.12, 2.5, 0.12, BLUE, true)
	box(c, y + 2.45, u, 3.35, 0.1, 0.1, BLUE)
	for side: float in [-0.7, 0.7]:
		for k: float in [-0.25, 0.25]:
			box(c + u * (side + k), y + 0.5, u, 0.03, 1.95, 0.03, IRON)
		box(c + u * side, y + 0.45, u, 0.6, 0.07, 0.25, RED)
	# sube y baja
	var b := ctr - v * 2.2 * s
	box(b, y, u, 0.3, 0.55, 0.4, IRON)
	box(b, y + 0.55, u, 3.0, 0.1, 0.28, GREEN)

func _park(p: Dictionary, poly: PackedVector2Array) -> void:
	if city._signed_area(poly) == 0.0:
		return
	var ctr := Vector2.ZERO
	for q in poly:
		ctr += q
	ctr /= poly.size()
	var placed := 0
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		if a.distance_to(b) < 6.0 or placed >= 6:
			continue
		var d := (b - a).normalized()
		var q := ((a + b) * 0.5).move_toward(ctr, 1.3)
		if blocked(q, 0.6):
			continue
		var y := Ground.h(q.x, q.y)
		var inw := (ctr - q).normalized()
		box(q, y + 0.42, d, 1.8, 0.08, 0.5, Color(0.45, 0.28, 0.14), true)
		box(q - inw * 0.25, y + 0.6, d, 1.8, 0.4, 0.07, Color(0.45, 0.28, 0.14))
		for s: float in [-0.75, 0.75]:
			box(q + d * s, y - 0.1, d, 0.1, 0.55, 0.45, IRON)
		placed += 1
	var name: String = p.get("name", "")
	if name != "" and not blocked(ctr, 0.5):
		var y := Ground.h(ctr.x, ctr.y)
		box(ctr, y - 0.2, Vector2.RIGHT, 0.12, 2.0, 0.12, IRON)
		sign_text(name, _v3(ctr + Vector2(0, 0.1), y + 2.1), Vector2.DOWN, 0.32)
		sign_text(name, _v3(ctr - Vector2(0, 0.1), y + 2.1), Vector2.UP, 0.32)

func _water(poly: PackedVector2Array, p: Dictionary, pool: bool) -> void:
	var y: float = float(p.get("y", Ground.h(poly[0].x, poly[0].y))) + 0.08
	var idx := Geometry2D.triangulate_polygon(poly)
	var det := _det(poly[0])
	var col := Color(0.04, 0.30, 0.48) if pool else Color(0.04, 0.09, 0.08)
	for t in range(0, idx.size(), 3):
		city._tri(det, _v3(poly[idx[t]], y), _v3(poly[idx[t + 1]], y), _v3(poly[idx[t + 2]], y), Vector2(), Vector2(), Vector2(), col)
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		box((a + b) * 0.5, y - 0.3, (b - a).normalized(), a.distance_to(b) + 0.3, 0.45, 0.35, WHITE if pool else GRAY)

# ------------------------------------------------------------ cerramientos
## muro o reja siguiendo el terreno; deja libres calles y casas. gate = punto donde va el porton
func fence(pts: PackedVector2Array, h: float, col: Color, reja: bool, gate := Vector2(1e9, 1e9)) -> void:
	for i in pts.size() - 1:
		var l := pts[i].distance_to(pts[i + 1])
		var n := maxi(1, int(ceil(l / 3.0)))
		for k in n:
			var a := pts[i].lerp(pts[i + 1], float(k) / n)
			var b := pts[i].lerp(pts[i + 1], float(k + 1) / n)
			var m := (a + b) * 0.5
			if m.distance_to(gate) < 3.2 or blocked(m, -0.3) or a.distance_to(b) < 0.1:
				continue
			var d := (b - a).normalized()
			var ya := Ground.h(a.x, a.y) - 0.1
			var yb := Ground.h(b.x, b.y) - 0.1
			var y := minf(ya, yb)
			var hh := h + absf(ya - yb)
			var seg := a.distance_to(b)
			if reja:
				box(m, y, d, seg + 0.05, 0.9, 0.22, col)
				box(m, y + h - 0.1, d, seg, 0.07, 0.07, IRON)
				for j in int(seg / 0.35):
					box(a + d * (0.18 + j * 0.35), y + 0.9, d, 0.04, h - 0.8, 0.04, IRON)
				box(a, y, d, 0.3, h + 0.2, 0.3, col)
			else:
				box(m, y, d, seg + 0.05, hh, 0.25, col)
				box(m, y + hh, d, seg + 0.1, 0.1, 0.36, col.darkened(0.3))
			solid_wall(a, b, y, y, hh)

func _closed(poly: PackedVector2Array) -> PackedVector2Array:
	var p := poly.duplicate()
	p.append(poly[0])
	return p

func _gate(gate: Vector2, d: Vector2, out: Vector2, name: String, col: Color) -> void:
	var y := Ground.h(gate.x, gate.y) - 0.1
	for s: float in [-3.2, 3.2]:
		box(gate + d * s, y, d, 0.7, 3.8, 0.7, col, true)
	box(gate, y + 3.4, d, 7.1, 0.8, 0.4, col)
	sign_text(name, _v3(gate + out * 0.45, y + 3.8), out, 0.36)
	sign_text(name, _v3(gate - out * 0.45, y + 3.8), -out, 0.36)

func _compound(poly: PackedVector2Array, name: String, hscale: float, col: Color, reja: bool) -> void:
	var fe := front_edge(poly)
	if fe.is_empty():
		return
	var gate: Vector2 = ((fe[0] as Vector2) + fe[1]) * 0.5
	if name.to_lower().contains("hospit") and (city.hospital_exit == Vector2.INF or name.to_lower().contains("civil")):
		city.hospital_exit = gate + (fe[2] as Vector2) * 3.5          # afuera del porton, sobre el anden
		city.hospital_out = fe[2]
	fence(_closed(poly), 2.5 * hscale, col, reja, gate)
	if not blocked(gate, -0.3):
		_gate(gate, ((fe[1] as Vector2) - fe[0]).normalized(), fe[2], name, col)
	var in2: Vector2 = gate - (fe[2] as Vector2) * 5.0
	if not blocked(in2, 0.5) and Geometry2D.is_point_in_polygon(in2, poly):
		var y := Ground.h(in2.x, in2.y)
		box(in2, y, Vector2.RIGHT, 0.1, 7.0, 0.1, GRAY, true)
		for j in 3:
			box(in2 + Vector2(0.8, 0), y + 6.4 - 0.35 * j - (0.17 if j == 0 else 0.0), Vector2.RIGHT, 1.5, 0.7 if j == 0 else 0.35, 0.03, [YELLOW, BLUE, RED][j])

func _prison(poly: PackedVector2Array) -> void:
	var fe := front_edge(poly)
	if fe.is_empty():
		return
	var gate: Vector2 = ((fe[0] as Vector2) + fe[1]) * 0.5
	fence(_closed(poly), 5.5, Color(0.70, 0.69, 0.65), false, gate)
	_gate(gate, ((fe[1] as Vector2) - fe[0]).normalized(), fe[2], "INPEC - EPMSC Pasto", Color(0.55, 0.56, 0.58))
	var gy := Ground.h(gate.x, gate.y)
	box(gate, gy - 0.1, ((fe[1] as Vector2) - fe[0]).normalized(), 5.8, 3.4, 0.18, IRON, true)
	for q in poly:
		if blocked(q, -1.0):
			continue
		var y := Ground.h(q.x, q.y) - 0.2
		box(q, y, Vector2.RIGHT, 1.8, 7.2, 1.8, Color(0.66, 0.65, 0.62), true)
		box(q, y + 7.2, Vector2.RIGHT, 2.8, 0.25, 2.8, GRAY)
		box(q, y + 7.45, Vector2.RIGHT, 2.3, 1.1, 2.3, IRON)
		box(q, y + 8.55, Vector2.RIGHT, 3.0, 0.2, 3.0, GREEN.darkened(0.3))

func _cemetery(poly: PackedVector2Array, name: String) -> void:
	var fe := front_edge(poly)
	if fe.is_empty():
		return
	var gate: Vector2 = ((fe[0] as Vector2) + fe[1]) * 0.5
	fence(_closed(poly), 3.0, WHITE, false, gate)
	_gate(gate, ((fe[1] as Vector2) - fe[0]).normalized(), fe[2], name, CREAM)
	cross(gate, Ground.h(gate.x, gate.y) + 4.1, ((fe[1] as Vector2) - fe[0]).normalized(), 1.6, IRON)
	var o := obb(poly)
	var ctr: Vector2 = o[0]
	var u: Vector2 = o[1]
	var v: Vector2 = o[2]
	var hl: float = o[3] * 0.5
	var hw: float = o[4] * 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var free := func(p: Vector2, r: float) -> bool:
		for q in [p, p + u * r, p - u * r, p + v * 1.5, p - v * 1.5]:
			if not Geometry2D.is_point_in_polygon(q, poly) or blocked(q, 1.0):
				return false
		return p.distance_to(gate) > 12.0
	var row := 0
	var b := -hw + 4.0
	while b < hw - 3.0:
		var a := -hl + 4.0
		while a < hl - 3.0:
			var p: Vector2 = ctr + u * a + v * b
			if row % 4 == 0:       # galeria de bovedas
				if free.call(p, 3.2):
					var y := Ground.h(p.x, p.y) - 0.15
					box(p, y, u, 6.2, 3.1, 1.8, WHITE if row % 8 == 0 else CREAM, true)
					box(p, y + 3.1, u, 6.5, 0.18, 2.2, Color(0.55, 0.28, 0.18))
					for side: float in [-0.92, 0.92]:
						for ix in 6:
							for iy in 3:
								box(p + u * (-2.5 + ix) + v * side, y + 0.35 + iy * 0.88, u, 0.78, 0.62, 0.04, GRAY.darkened(rng.randf() * 0.35))
				a += 7.4
			else:
				if rng.randf() < 0.8 and free.call(p, 0.8):
					var y := Ground.h(p.x, p.y) - 0.08
					var col := [WHITE, GRAY, CREAM, Color(0.4, 0.4, 0.42)][rng.randi() % 4] as Color
					box(p, y, v, 2.0, 0.28, 0.9, col)
					var head := p - v * 1.1
					if rng.randf() < 0.6:
						cross(head, y, u, 1.1, col)
					else:
						box(head, y, u, 0.8, 0.85, 0.14, col)
					if rng.randf() < 0.35:
						box(p + v * 0.7, y + 0.28, u, 0.22, 0.22, 0.22, [RED, YELLOW, Color(0.85, 0.35, 0.7)][rng.randi() % 3])
				elif rng.randf() < 0.12 and free.call(p, 0.8):
					var y := Ground.h(p.x, p.y) - 0.2
					city._prism(_det(p), Vector3(p.x, y, p.y), 0.18, 1.0, 6, Color(0.30, 0.2, 0.12))
					for k in 5:
						city._prism(_det(p), Vector3(p.x, y + 0.9 + k * 0.9, p.y), 0.8 - k * 0.13, 0.9, 8, Color(0.10, 0.27, 0.14))
				a += 2.4
		b += 3.6
		row += 1

# ------------------------------------------------------------ lineas: muros, rejas y rio
func build_line(l: Dictionary) -> void:
	var pts := poly_of(l["pts"])
	if pts.size() < 2:
		return
	match l["kind"]:
		"wall": fence(pts, 2.4, Color(0.78, 0.74, 0.66), false)
		"fence": fence(pts, 2.2, Color(0.70, 0.70, 0.68), true)
		"river": _river(l["pts"])

func build_lines() -> void:
	for l in data.get("lines", []):
		build_line(l)

func _river(pts: Array) -> void:
	for i in pts.size() - 1:
		var a := Vector2(pts[i][0], pts[i][1])
		var b := Vector2(pts[i + 1][0], pts[i + 1][1])
		if a.distance_to(b) < 0.05:
			continue
		var ya: float = float(pts[i][2]) if (pts[i] as Array).size() > 2 else Ground.h(a.x, a.y) - 0.15
		var yb: float = float(pts[i + 1][2]) if (pts[i + 1] as Array).size() > 2 else Ground.h(b.x, b.y) - 0.15
		var n := (b - a).normalized().orthogonal() * 5.0
		var det := _det(a)
		city._quad3(det, _v3(a - n, ya), _v3(b - n, yb), _v3(b + n, yb), _v3(a + n, ya), Color(0.045, 0.085, 0.065))
		if i % 2 == 0:
			for s: float in [-1.0, 1.0]:
				var r: Vector2 = a + n * s * (0.9 + 0.15 * sin(i * 3.7))
				box(r, ya - 0.3, (b - a).normalized(), 1.4, 0.6 + 0.4 * absf(sin(i * 1.3)), 1.0, GRAY.darkened(0.25))
		# barandas del puente donde una calle cruza el rio (consulta O(1) via _seggrid)
		var mid_r := (a + b) * 0.5
		var rc: Vector2i = city._cell(mid_r, 40.0)
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				var gk := Vector2i(rc.x + dx, rc.y + dy)
				if not city._seggrid.has(gk):
					continue
				for sseg in city._seggrid[gk]:
					var sa: Vector2 = sseg[0]
					var sb: Vector2 = sseg[1]
					var hit = Geometry2D.segment_intersects_segment(a, b, sa, sb)
					if hit == null:
						continue
					var d := (sb - sa).normalized()
					var shw: float = float(sseg[2])
					for s: float in [-1.0, 1.0]:
						var m: Vector2 = (hit as Vector2) + d.orthogonal() * s * (shw + 0.4)
						var y := Ground.h((hit as Vector2).x, (hit as Vector2).y)
						box(m, y + 1.0, d, 13.0, 0.14, 0.14, YELLOW)
						box(m, y - 0.8, d, 13.0, 0.9, 0.5, GRAY)
						for k in 9:
							box(m + d * (k * 1.6 - 6.4), y, d, 0.14, 1.05, 0.14, YELLOW)
						solid_wall(m - d * 6.5, m + d * 6.5, y, y, 1.2)
