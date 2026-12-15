class_name CityBuilder
extends Node3D
## Ciudad de Nueva Aranda y alrededores: calles (CityRoads) + casas con estilo vernaculo de Pasto.

const CHUNK := 160.0
var far_nodes: Array = []   # casas lejanas (distancia de dibujado segun el perfil grafico)
const NEAR_DIST := 420.0     # mas lejos se dibuja una version liviana de las casas
const PAINTS := [Color(0.24, 0.45, 0.78), Color(0.90, 0.76, 0.22), Color(0.22, 0.60, 0.58), Color(0.58, 0.76, 0.64),
	Color(0.88, 0.58, 0.44), Color(0.78, 0.30, 0.28), Color(0.93, 0.91, 0.85), Color(0.90, 0.72, 0.76),
	Color(0.66, 0.74, 0.88), Color(0.92, 0.66, 0.26), Color(0.76, 0.76, 0.74), Color(0.96, 0.96, 0.93),
	Color(0.86, 0.82, 0.64), Color(0.46, 0.70, 0.54), Color(0.93, 0.91, 0.85), Color(0.76, 0.76, 0.74)]
const SIGNS := [Color(0.90, 0.20, 0.18), Color(0.20, 0.45, 0.85), Color(0.97, 0.80, 0.15), Color(0.2, 0.65, 0.4), Color(0.96, 0.5, 0.1)]
const BRICK := Color(0.64, 0.33, 0.24)

var data: Dictionary
var hospital_exit := Vector2.INF    # salida del Hospital Civil (la llena Landmarks)
var hospital_out := Vector2.ZERO    # hacia donde mira la salida
var progreso: Callable      # actualiza la pantalla de carga
var roads: CityRoads
var segments: Array = []
var bld_mats: Array = []
var _mats: Dictionary = {}
var _bpolys: Array = []
var _bgrid: Dictionary = {}
var _jgrid: Dictionary = {}
var _seggrid: Dictionary = {}
var _major_grid: Dictionary = {}
var _shop_segs: Array = []
var build_profile: Dictionary = {}
var median_pts: Array = []
var fronts: Array = []     # [pos Vector2, y, dir Vector2, setback] frentes de casas (para rejas)

func build(d: Dictionary) -> void:
	var t0 := Time.get_ticks_msec()
	data = d
	roads = CityRoads.new()
	roads.prepare(d)
	roads.build(self)
	roads.build_labels(self)
	segments = roads.segments
	median_pts = roads.median_pts
	build_profile["01_roads"] = Time.get_ticks_msec() - t0; t0 = Time.get_ticks_msec()
	_index_roads()
	_index_buildings()
	build_profile["02_index"] = Time.get_ticks_msec() - t0; t0 = Time.get_ticks_msec()
	await _build_buildings()
	build_profile["03_buildings_total"] = Time.get_ticks_msec() - t0

func _v2(p) -> Vector2:
	return Vector2(p[0], p[1])

func _rnd(i: int, salt: int) -> float:
	return fposmod(sin(float(i) * 12.9898 + float(salt) * 78.233) * 43758.5453, 1.0)

func _cell(p: Vector2, s: float) -> Vector2i:
	return Vector2i(floori(p.x / s), floori(p.y / s))

# ------------------------------------------------------------ consultas
func near_junction(p: Vector2, r: float) -> bool:
	var c := _cell(p, 10.0)
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var k := Vector2i(c.x + dx, c.y + dy)
			if _jgrid.has(k):
				for q in _jgrid[k]:
					if (q as Vector2).distance_to(p) < r:
						return true
	return false

func point_in_building(p: Vector2, _margin: float = 0.0) -> bool:
	var k := _cell(p, 30.0)
	if not _bgrid.has(k):
		return false
	for i in _bgrid[k]:
		if Geometry2D.is_point_in_polygon(p, _bpolys[i]):
			return true
	return false

func _index_roads() -> void:
	for k in roads.junctions:
		var q: Vector2 = (roads.junctions[k] as Dictionary)["p"]
		var c := _cell(q, 10.0)
		if not _jgrid.has(c):
			_jgrid[c] = []
		(_jgrid[c] as Array).append(q)
	for c: CityRoads.Chain in roads.chains:
		if c.type in CityRoads.PATH_TYPES:
			continue
		var shw: float = c.hw + CityRoads.CURB_W + CityRoads.SW
		for j in range(c.P.size() - 1):
			var sa: Vector2 = c.P[j]
			var sb: Vector2 = c.P[j + 1]
			var seen_c := {}
			var steps := maxi(1, int(sa.distance_to(sb) / 20.0))
			for q in range(steps + 1):
				var cc := _cell(sa.lerp(sb, float(q) / steps), 40.0)
				if not seen_c.has(cc):
					seen_c[cc] = true
					if not _seggrid.has(cc):
						_seggrid[cc] = []
					(_seggrid[cc] as Array).append([sa, sb, shw, c.type])
			if c.type in CityRoads.MAJOR:
				_shop_segs.append([sa, sb])
				for cc in seen_c:
					if not _major_grid.has(cc):
						_major_grid[cc] = []
					(_major_grid[cc] as Array).append([sa, sb])

func _index_buildings() -> void:
	for bd in data["buildings"]:
		var poly := PackedVector2Array()
		for p in bd["pts"]:
			poly.append(_v2(p))
		_bpolys.append(poly)
		var i := _bpolys.size() - 1
		if poly.size() < 3:
			continue
		var mn := poly[0]
		var mx := poly[0]
		for q in poly:
			mn = Vector2(minf(mn.x, q.x), minf(mn.y, q.y))
			mx = Vector2(maxf(mx.x, q.x), maxf(mx.y, q.y))
		var c0 := _cell(mn - Vector2(1, 1), 30.0)
		var c1 := _cell(mx + Vector2(1, 1), 30.0)
		for cx in range(c0.x, c1.x + 1):
			for cy in range(c0.y, c1.y + 1):
				var k := Vector2i(cx, cy)
				if not _bgrid.has(k):
					_bgrid[k] = []
				(_bgrid[k] as Array).append(i)

func _dist_to_road(p: Vector2) -> Array:
	var best := 999.0
	var bq := p
	var c := _cell(p, 40.0)
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var k := Vector2i(c.x + dx, c.y + dy)
			if _seggrid.has(k):
				for s in _seggrid[k]:
					var q := Geometry2D.get_closest_point_to_segment(p, s[0], s[1])
					var dd := q.distance_to(p) - float(s[2])
					if dd < best:
						best = dd
						bq = q
	return [best, bq]

func _near_major(p: Vector2) -> bool:
	var c := _cell(p, 40.0)
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var k := Vector2i(c.x + dx, c.y + dy)
			if _major_grid.has(k):
				for s in _major_grid[k]:
					if Geometry2D.get_closest_point_to_segment(p, s[0], s[1]).distance_squared_to(p) < 400.0:
						return true
	return false

# ------------------------------------------------------------ materiales
func _facade_mat(file: String) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/building.gdshader")
	sm.set_shader_parameter("albedo_tex", Tex.get_tex(file))
	sm.set_shader_parameter("normal_tex", Tex.get_tex(file.replace(".png", "_n.png")))
	bld_mats.append(sm)
	return sm

func _chunk(chunks: Dictionary, key: Vector2i) -> Dictionary:
	if not chunks.has(key):
		chunks[key] = {"st": {}, "faces": []}
	return chunks[key]

func _surf(c: Dictionary, name: String) -> SurfaceTool:
	var sts: Dictionary = c["st"]
	if not sts.has(name):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		sts[name] = st
	return sts[name]

const _OBOX_F := [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]
const _UV_FLAT := Vector2(0.05, 0.1)

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, col: Color) -> void:
	var n := (c - a).cross(b - a)
	var ls := n.length_squared()
	if ls < 1e-8:
		return
	n /= sqrt(ls)
	st.set_color(col)
	st.set_normal(n)
	st.set_uv(ua)
	st.add_vertex(a)
	st.set_color(col)
	st.set_normal(n)
	st.set_uv(ub)
	st.add_vertex(b)
	st.set_color(col)
	st.set_normal(n)
	st.set_uv(uc)
	st.add_vertex(c)

func _quad3(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var n := (c - a).cross(b - a)
	var ls := n.length_squared()
	if ls < 1e-8:
		return
	n /= sqrt(ls)
	st.set_color(col)
	st.set_normal(n)
	st.set_uv(_UV_FLAT)
	st.add_vertex(a)
	st.set_color(col)
	st.set_normal(n)
	st.set_uv(_UV_FLAT)
	st.add_vertex(b)
	st.set_color(col)
	st.set_normal(n)
	st.set_uv(_UV_FLAT)
	st.add_vertex(c)
	st.set_color(col)
	st.set_normal(n)
	st.set_uv(_UV_FLAT)
	st.add_vertex(a)
	st.set_color(col)
	st.set_normal(n)
	st.set_uv(_UV_FLAT)
	st.add_vertex(c)
	st.set_color(col)
	st.set_normal(n)
	st.set_uv(_UV_FLAT)
	st.add_vertex(d)

func _obox(st: SurfaceTool, c: Vector3, u: Vector3, n: Vector3, size: Vector3, col: Color) -> void:
	var hu := u * (size.x * 0.5)
	var hn := n * (size.z * 0.5)
	var hy := Vector3(0.0, size.y * 0.5, 0.0)
	var p0 := c - hu - hn - hy
	var p1 := c + hu - hn - hy
	var p2 := c - hu + hn - hy
	var p3 := c + hu + hn - hy
	var p4 := c - hu - hn + hy
	var p5 := c + hu - hn + hy
	var p6 := c - hu + hn + hy
	var p7 := c + hu + hn + hy
	_quad3(st, p0, p1, p3, p2, col)
	_quad3(st, p4, p6, p7, p5, col)
	_quad3(st, p0, p4, p5, p1, col)
	_quad3(st, p2, p3, p7, p6, col)
	_quad3(st, p0, p2, p6, p4, col)
	_quad3(st, p1, p5, p7, p3, col)

func _prism(st: SurfaceTool, c: Vector3, r: float, h: float, sides: int, col: Color) -> void:
	for i in range(sides):
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var p0 := c + Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := c + Vector3(cos(a1) * r, 0, sin(a1) * r)
		var t0 := p0 + Vector3(0, h, 0)
		var t1 := p1 + Vector3(0, h, 0)
		_quad3(st, p0, p1, t1, t0, col)
		_tri(st, c + Vector3(0, h, 0), t0, t1, Vector2(0.05, 0.1), Vector2(0.05, 0.1), Vector2(0.05, 0.1), col)

## pared con textura de un piso. y0r/y1r relativos al piso de la casa (para UV), base = altura del piso.
func _wall(c: Dictionary, surf: String, a: Vector2, b: Vector2, ybase: float, f0: float, f1: float, tiles: float, col: Color, collide: bool) -> void:
	var st := _surf(c, surf)
	var a0 := Vector3(a.x, ybase + f0, a.y)
	var b0 := Vector3(b.x, ybase + f0, b.y)
	var a1 := Vector3(a.x, ybase + f1, a.y)
	var b1 := Vector3(b.x, ybase + f1, b.y)
	var v0 := 1.0 - fposmod(f0, 3.0) / 3.0 if f1 - f0 <= 3.001 else 1.0 - f0 / 3.0
	var v1 := v0 - (f1 - f0) / 3.0
	if f1 - f0 <= 3.001 and fposmod(f0, 3.0) < 0.001:
		v0 = 1.0
		v1 = 1.0 - (f1 - f0) / 3.0
	_tri(st, a0, b0, b1, Vector2(0, v0), Vector2(tiles, v0), Vector2(tiles, v1), col)
	_tri(st, a0, b1, a1, Vector2(0, v0), Vector2(tiles, v1), Vector2(0, v1), col)
	if collide:
		var f: Array = c["faces"]
		f.append(a0); f.append(b0); f.append(b1)
		f.append(a0); f.append(b1); f.append(a1)

func _signed_area(poly: PackedVector2Array) -> float:
	var s := 0.0
	for i in poly.size():
		var p := poly[i]
		var q := poly[(i + 1) % poly.size()]
		s += p.x * q.y - q.x * p.y
	return s * 0.5

# ------------------------------------------------------------ edificios
func _build_buildings() -> void:
	_mats = {}
	for k in ["brick_win", "brick_win2", "brick_blank", "plaster_win", "plaster_bigwin", "plaster_balcony", "plaster_blank",
			"block_blank", "g_garage", "g_garage_wood", "g_door", "g_shop", "g_shop_open", "corrugated", "wall_whiteblue"]:
		_mats[k] = _facade_mat(k + ".png")
	_mats["slab"] = Tex.mat("roof_slab.png", Color(0.66, 0.65, 0.62), 0.9, "roof_slab_n.png", 1.0)
	_mats["zinc"] = Tex.mat("roof_zinc.png", Color(0.78, 0.78, 0.76), 0.55, "roof_zinc_n.png", 1.4)
	_mats["teja"] = Tex.mat("roof_teja.png", Color(1, 1, 1), 0.8, "roof_teja_n.png", 1.6)
	_mats["base"] = Tex.mat("concrete.png", Color(0.82, 0.8, 0.76), 0.95, "concrete_n.png")
	for k in ["slab", "zinc", "teja", "base"]:
		WeatherSystem.register(_mats[k], 0.76, 0.35 if k == "zinc" else 0.6)
	var det := Tex.flat(Color.WHITE, 0.8)
	det.vertex_color_use_as_albedo = true
	_mats["detail"] = det
	var fm := StandardMaterial3D.new()
	fm.albedo_texture = Tex.get_tex("fence_white.png")
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	fm.alpha_scissor_threshold = 0.5
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	fm.roughness = 0.6
	_mats["fence"] = fm
	var chunks: Dictionary = {}
	var tb := Time.get_ticks_msec()
	var i := -1
	for bd in data["buildings"]:
		i += 1
		var poly: PackedVector2Array = _bpolys[i]
		var n := poly.size()
		if n < 3 or bd.has("use"):
			continue
		_one_building(chunks, bd, poly, i)
		if i % 400 == 0 and progreso.is_valid():
			var total: int = data["buildings"].size()
			await progreso.call("Construyendo casas %d de %d... %d%%" % [i, total, 25 + 55 * i / total])
	build_profile["03a_one_building_loop"] = Time.get_ticks_msec() - tb; tb = Time.get_ticks_msec()
	for w in data.get("walls", []):
		_hero_wall(chunks, w)
	var lm := Landmarks.new(self, data, chunks)
	i = -1
	for bd in data["buildings"]:
		i += 1
		if bd.has("use") and _bpolys[i].size() >= 3:
			lm.building(bd, _bpolys[i], i)
	lm.build_places()
	lm.build_lines()
	build_profile["03b_landmarks"] = Time.get_ticks_msec() - tb; tb = Time.get_ticks_msec()
	var far := _build_far()
	build_profile["03c_build_far"] = Time.get_ticks_msec() - tb; tb = Time.get_ticks_msec()
	for key in chunks:
		var c: Dictionary = chunks[key]
		var mesh := ArrayMesh.new()
		for surf in c["st"]:
			var st: SurfaceTool = c["st"][surf]
			st.set_material(_mats[surf])
			if surf != "detail":
				st.generate_tangents()
			st.commit(mesh)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.visibility_range_end = NEAR_DIST
		mi.visibility_range_end_margin = 40.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(mi)
		if far.has(key):
			var farst: SurfaceTool = far[key]
			farst.set_material(_mats["detail"])
			var fi := MeshInstance3D.new()
			fi.mesh = farst.commit()
			fi.visibility_range_begin = NEAR_DIST
			fi.visibility_range_begin_margin = 40.0
			fi.visibility_range_end = GraphicsProfiles.far_for(GraphicsProfiles.saved_level())
			fi.visibility_range_end_margin = 120.0
			fi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			far_nodes.append(fi)
			fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(fi)
		var faces_arr: Array = c["faces"]
		if faces_arr.size() > 0:
			var body := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var shape := ConcavePolygonShape3D.new()
			shape.set_faces(PackedVector3Array(faces_arr))
			shape.backface_collision = true      # paredes solidas por las dos caras
			cs.shape = shape
			body.add_child(cs)
			add_child(body)
		c["faces"] = []
	build_profile["03d_commit_chunks"] = Time.get_ticks_msec() - tb

## version liviana por bloque (solo paredes y tapa de color) para ver la ciudad de lejos
func _build_far() -> Dictionary:
	var far := {}
	var i := -1
	for bd in data["buildings"]:
		i += 1
		var poly: PackedVector2Array = _bpolys[i]
		if poly.size() < 3:
			continue
		var cen := Vector2.ZERO
		for q in poly:
			cen += q
		cen /= float(poly.size())
		var key := Vector2i(floori(cen.x / CHUNK), floori(cen.y / CHUNK))
		if not far.has(key):
			var ns := SurfaceTool.new()
			ns.begin(Mesh.PRIMITIVE_TRIANGLES)
			far[key] = ns
		var st: SurfaceTool = far[key]
		var y0 := float(bd.get("y0", 0.0))
		var h := float(bd["h"]) if float(bd["h"]) > 0.0 else 3.0 * (1 + int(_rnd(i, 21) * 3.0))
		var col: Color = BRICK if _rnd(i, 22) < 0.35 else PAINTS[int(_rnd(i, 23) * PAINTS.size()) % PAINTS.size()]
		col = col.darkened(0.12)
		for k in poly.size():
			var a := poly[k]
			var b := poly[(k + 1) % poly.size()]
			_quad3(st, Vector3(a.x, y0 - 1.0, a.y), Vector3(b.x, y0 - 1.0, b.y), Vector3(b.x, y0 + h, b.y), Vector3(a.x, y0 + h, a.y), col)
		var idx := Geometry2D.triangulate_polygon(poly)
		for t in range(0, idx.size(), 3):
			var p0 := poly[idx[t]]
			var p1 := poly[idx[t + 1]]
			var p2 := poly[idx[t + 2]]
			_tri(st, Vector3(p0.x, y0 + h, p0.y), Vector3(p1.x, y0 + h, p1.y), Vector3(p2.x, y0 + h, p2.y), Vector2(), Vector2(), Vector2(), Color(0.55, 0.54, 0.52))
	return far

## muros largos (p. ej. el muro blanco con zocalo azul de la Cra 28A)
func _hero_wall(chunks: Dictionary, w: Dictionary) -> void:
	var pts: Array = w["pts"]
	var tex: String = w["tex"]
	var tn: Array = w.get("tint", [1, 1, 1])
	var tint := Color(tn[0], tn[1], tn[2])
	var h: float = float(w["h"])
	var p0 := _v2(pts[0])
	var c := _chunk(chunks, Vector2i(floori(p0.x / CHUNK), floori(p0.y / CHUNK)))
	for k in range(pts.size() - 1):
		var a := _v2(pts[k])
		var b := _v2(pts[k + 1])
		var l := a.distance_to(b)
		if l < 0.1:
			continue
		var ya := Ground.h(a.x, a.y) - 0.05
		var yb := Ground.h(b.x, b.y) - 0.05
		var st := _surf(c, tex)
		var tiles := l / 4.0
		_tri(st, Vector3(a.x, ya, a.y), Vector3(b.x, yb, b.y), Vector3(b.x, yb + h, b.y), Vector2(0, 1), Vector2(tiles, 1), Vector2(tiles, 0), tint)
		_tri(st, Vector3(a.x, ya, a.y), Vector3(b.x, yb + h, b.y), Vector3(a.x, ya + h, a.y), Vector2(0, 1), Vector2(tiles, 0), Vector2(0, 0), tint)
		var f: Array = c["faces"]
		f.append(Vector3(a.x, ya, a.y)); f.append(Vector3(b.x, yb, b.y)); f.append(Vector3(b.x, yb + h, b.y))
		f.append(Vector3(a.x, ya, a.y)); f.append(Vector3(b.x, yb + h, b.y)); f.append(Vector3(a.x, ya + h, a.y))
		# tapa
		var det := _surf(c, "detail")
		var dd := (b - a) / l
		var nn := Vector2(-dd.y, dd.x) * 0.12
		_quad3(det, Vector3(a.x - nn.x, ya + h, a.y - nn.y), Vector3(b.x - nn.x, yb + h, b.y - nn.y), Vector3(b.x + nn.x, yb + h, b.y + nn.y), Vector3(a.x + nn.x, ya + h, a.y + nn.y), Color(0.78, 0.78, 0.76))

func _pick_floors(i: int, area: float, near_major: bool, h: float) -> int:
	if h > 0.0:
		return clampi(int(round(h / 3.0)), 1, 6)
	var r := _rnd(i, 21)
	if near_major:
		return 2 if r < 0.2 else (3 if r < 0.6 else 4)
	if r < 0.08:
		return 1
	if r < 0.52:
		return 2
	if r < 0.90:
		return 3
	return 4

func _one_building(chunks: Dictionary, bd: Dictionary, poly: PackedVector2Array, i: int) -> void:
	var n := poly.size()
	var y0: float = float(bd.get("y0", 0.0))
	var cen := Vector2.ZERO
	for q in poly:
		cen += q
	cen /= float(n)
	var c := _chunk(chunks, Vector2i(floori(cen.x / CHUNK), floori(cen.y / CHUNK)))
	var sarea := _signed_area(poly)
	var area := absf(sarea)
	var ccw := sarea > 0.0
	var near_major := _near_major(cen)
	var kind: String = str(bd.get("btype", ""))
	var floors := _pick_floors(i, area, near_major, float(bd["h"]))
	if n >= 9 and area < 160.0:
		floors = 1
	var warehouse := area > 260.0 and n <= 8 and float(bd["h"]) <= 0.0
	if warehouse:
		floors = 2 if area > 600.0 else 1
	# acabado
	var rf := _rnd(i, 22)
	var fin := "paint"
	if rf < 0.30:
		fin = "brick"
	elif rf < 0.52:
		fin = "mixed"
	elif rf < 0.60:
		fin = "block"
	var paint: Color = PAINTS[int(_rnd(i, 23) * PAINTS.size()) % PAINTS.size()]
	var paint2: Color = PAINTS[int(_rnd(i, 24) * PAINTS.size()) % PAINTS.size()]
	var sign_col: Color = SIGNS[int(_rnd(i, 25) * SIGNS.size()) % SIGNS.size()]
	var brick_t := Color.WHITE.darkened(_rnd(i, 26) * 0.1)
	var H := 3.0 * floors
	if warehouse:
		H = 5.5 if floors == 1 else 9.0
	var det := _surf(c, "detail")
	var tinted := ["plaster_win", "plaster_bigwin", "plaster_balcony", "plaster_blank", "g_garage", "g_garage_wood", "g_door", "g_shop", "g_shop_open"]
	var balcony_done := 0
	for k in range(n):
		var a := poly[k]
		var b := poly[(k + 1) % n]
		var l := a.distance_to(b)
		if l < 0.05:
			continue
		var d2 := (b - a) / l
		var out2 := Vector2(d2.y, -d2.x) if ccw else Vector2(-d2.y, d2.x)
		var mid := (a + b) * 0.5
		var dr := _dist_to_road(mid + out2 * 0.3)
		var street: bool = float(dr[0]) < 9.0 and ((dr[1] as Vector2) - mid).normalized().dot(out2) > 0.35
		var tiles := maxf(1.0, roundf(l / 4.0))
		# zocalo / cimiento hasta el terreno
		var gl := minf(minf(Ground.h(a.x, a.y), Ground.h(b.x, b.y)), Ground.h(mid.x, mid.y)) - 0.12
		if gl < y0 - 0.02:
			var sb := _surf(c, "base")
			var a0 := Vector3(a.x, gl, a.y)
			var b0 := Vector3(b.x, gl, b.y)
			var a1 := Vector3(a.x, y0, a.y)
			var b1 := Vector3(b.x, y0, b.y)
			var hh := (y0 - gl) / 2.0
			_tri(sb, a0, b0, b1, Vector2(0, hh), Vector2(l / 2.0, hh), Vector2(l / 2.0, 0), Color.WHITE)
			_tri(sb, a0, b1, a1, Vector2(0, hh), Vector2(l / 2.0, 0), Vector2(0, 0), Color.WHITE)
			var f: Array = c["faces"]
			f.append(a0); f.append(b0); f.append(b1)
			f.append(a0); f.append(b1); f.append(a1)
		if warehouse:
			var wsurf := "corrugated"
			var wcol := Color(0.25, 0.45, 0.80) if _rnd(i, 27) < 0.5 else Color(0.93, 0.93, 0.93)
			if street and _rnd(i, 28) < 0.6:
				wsurf = "wall_whiteblue"
				wcol = Color.WHITE
			if H > 5.6:
				_wall(c, wsurf, a, b, y0, 0.0, 3.0, tiles, wcol, true)
				_wall(c, wsurf, a, b, y0, 3.0, H, tiles, wcol, true)
			else:
				_wall(c, wsurf, a, b, y0, 0.0, minf(H, 3.0) , tiles, wcol, true)
				_wall(c, wsurf, a, b, y0, 3.0, H, tiles, wcol, true)
			continue
		if street and l >= 2.8:
			_decorate(c, a, b, d2, out2, y0, floors, paint, i * 31 + k, near_major)
		for f in range(floors):
			var f0 := 3.0 * f
			var f1 := f0 + 3.0
			var top := f == floors - 1
			var surf := "plaster_blank"
			var col := paint
			var is_brick := fin == "brick" or (fin == "mixed" and top and floors >= 2)
			if f >= 1 and fin == "mixed" and not top:
				col = paint2 if _rnd(i, 29) < 0.3 else paint
			var rw := _rnd(i * 31 + k, 40 + f)
			if is_brick:
				col = brick_t
				surf = "brick_blank"
				if street and l >= 2.5:
					surf = "brick_win2" if rw < 0.4 else "brick_win"
				elif l >= 3.0 and rw < 0.25:
					surf = "brick_win2"
			elif fin == "block":
				col = Color.WHITE
				surf = "block_blank"
			else:
				if street and l >= 2.5:
					surf = "plaster_win" if rw < 0.5 else ("plaster_bigwin" if rw < 0.78 else "plaster_win")
					if f >= 1 and l >= 4.5 and balcony_done < 2 and rw > 0.84:
						surf = "plaster_balcony"
						balcony_done += 1
				elif l >= 3.0 and rw < 0.2:
					surf = "plaster_win"
			if f == 0 and street and l >= 2.8:
				var rg := _rnd(i, 30)
				var gsurf := ""
				if near_major and rg < 0.75:
					gsurf = "g_shop" if _rnd(i, 31) < 0.55 else "g_shop_open"
				elif rg < 0.40:
					gsurf = "g_garage"
				elif rg < 0.62:
					gsurf = "g_garage_wood"
				else:
					gsurf = "g_door"
				if is_brick and fin == "brick" and gsurf.begins_with("g_") and not near_major:
					col = paint
				else:
					col = paint if not (fin == "block") else paint
				if gsurf.begins_with("g_shop") or l < 5.5:
					_wall(c, gsurf, a, b, y0, f0, f1, tiles if l < 5.5 else tiles, col, true)
					if gsurf.begins_with("g_shop") and l >= 3.0:
						var nn := Vector3(out2.x, 0, out2.y)
						var uu := Vector3(d2.x, 0, d2.y)
						var m3 := Vector3(mid.x, y0 + 2.72, mid.y) + nn * 0.04
						_obox(det, m3, uu, nn, Vector3(l * 0.86, 0.5, 0.06), sign_col)
				else:
					var m := a + d2 * 4.0
					_wall(c, gsurf, a, m, y0, f0, f1, 1.0, col, true)
					_wall(c, "plaster_blank" if not (is_brick and fin == "brick") else "brick_blank", m, b, y0, f0, f1,
						maxf(1.0, roundf((l - 4.0) / 4.0)), col if not (is_brick and fin == "brick") else brick_t, true)
				continue
			if f == 0 and not street and fin != "brick" and fin != "block":
				surf = "plaster_blank" if rw < 0.8 else "plaster_win"
			_wall(c, surf, a, b, y0, f0, f1, tiles, col, true)
	if warehouse:
		_flat_roof(c, poly, y0 + H, Color(0.62, 0.62, 0.6), area, i, false, paint)
		return
	# --- techo
	var style_r := _rnd(i, 32)
	var rect := n == 4
	var roof_col := Color(0.55, 0.55, 0.55)
	if rect and floors <= 2 and area < 320.0 and style_r < 0.28:
		_shed(c, poly, y0 + H, paint if not (fin == "brick") else brick_t, i, fin == "brick")
	elif rect and floors <= 3 and area < 320.0 and style_r < 0.36:
		_gable(c, poly, y0 + H, paint, i)
	else:
		var pcol := (brick_t * BRICK) if (fin == "brick" or (fin == "mixed")) else paint.lerp(Color.WHITE, 0.12)
		_flat_roof(c, poly, y0 + H, pcol, area, i, fin != "paint", paint)
	# reja del cerramiento (casas con retiro)
	var sbk: float = float(bd.get("setback", 0.0))
	if sbk > 1.0 and bool(bd.get("infill", false)) and rect:
		_front_fence(c, poly, ccw, y0, sbk)

func _flat_roof(c: Dictionary, poly: PackedVector2Array, y: float, pcol: Color, area: float, i: int, rebar: bool, paint: Color) -> void:
	var n := poly.size()
	var st := _surf(c, "slab")
	var idx := Geometry2D.triangulate_polygon(poly)
	for t in range(0, idx.size(), 3):
		var p0 := poly[idx[t]]
		var p1 := poly[idx[t + 1]]
		var p2 := poly[idx[t + 2]]
		_tri(st, Vector3(p0.x, y, p0.y), Vector3(p1.x, y, p1.y), Vector3(p2.x, y, p2.y), p0 / 4.0, p1 / 4.0, p2 / 4.0, Color.WHITE)
	var det := _surf(c, "detail")
	var ph := 0.45 + 0.4 * _rnd(i, 33)
	var neg_area := _signed_area(poly) < 0.0
	for k in range(n):
		var a := poly[k]
		var b := poly[(k + 1) % n]
		_quad3(det, Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), Vector3(b.x, y + ph, b.y), Vector3(a.x, y + ph, a.y), pcol)
		var cap := pcol.lightened(0.18)
		var d := (b - a).normalized()
		var out := Vector2(d.y, -d.x)
		if neg_area:
			out = -out
		var a2 := a + out * 0.09
		var b2 := b + out * 0.09
		_quad3(det, Vector3(a.x, y + ph, a.y), Vector3(b.x, y + ph, b.y), Vector3(b2.x, y + ph + 0.01, b2.y), Vector3(a2.x, y + ph + 0.01, a2.y), cap)
	var cen := Vector2.ZERO
	for q in poly:
		cen += q
	cen /= float(n)
	# varillas de columnas (piso por construir)
	if rebar and n == 4 and _rnd(i, 34) < 0.7:
		for k in range(4):
			var q := poly[k].lerp(cen, 0.07)
			_obox(det, Vector3(q.x, y + 0.7, q.y), Vector3.RIGHT, Vector3.BACK, Vector3(0.2, 1.4, 0.2), Color(0.60, 0.59, 0.56))
			_obox(det, Vector3(q.x, y + 1.7, q.y), Vector3.RIGHT, Vector3.BACK, Vector3(0.025, 0.9, 0.025), Color(0.20, 0.17, 0.15))
			_obox(det, Vector3(q.x + 0.05, y + 1.6, q.y + 0.05), Vector3.RIGHT, Vector3.BACK, Vector3(0.025, 0.7, 0.025), Color(0.28, 0.2, 0.15))
	if area > 25.0 and Geometry2D.is_point_in_polygon(cen, poly):
		var rt := _rnd(i, 35)
		if rt < 0.5:
			_prism(det, Vector3(cen.x, y, cen.y), 0.62, 1.25, 9, Color(0.07, 0.07, 0.08) if rt < 0.38 else Color(0.15, 0.32, 0.65))
		if _rnd(i, 36) < 0.22:
			var ap := Vector3(cen.x + 1.5, y, cen.y + 1.0)
			_obox(det, ap + Vector3(0, 2.0, 0), Vector3.RIGHT, Vector3.BACK, Vector3(0.06, 4.0, 0.06), Color(0.3, 0.3, 0.32))
			_obox(det, ap + Vector3(0, 3.6, 0), Vector3.RIGHT, Vector3.BACK, Vector3(1.0, 0.04, 0.04), Color(0.3, 0.3, 0.32))
		if _rnd(i, 37) < 0.3:   # ropa tendida / lamina suelta
			_obox(det, Vector3(cen.x - 1.2, y + 0.9, cen.y - 0.6), Vector3.RIGHT, Vector3.BACK, Vector3(2.2, 0.03, 0.03), Color(0.2, 0.2, 0.2))

func _shed(c: Dictionary, poly: PackedVector2Array, y: float, wall_col: Color, i: int, brick: bool) -> void:
	var p0 := poly[0]
	var p1 := poly[1]
	var p2 := poly[2]
	var p3 := poly[3]
	var long01 := p0.distance_to(p1) >= p1.distance_to(p2)
	var q0 := p0
	var q1 := p1
	var q2 := p2
	var q3 := p3
	if not long01:
		q0 = p1; q1 = p2; q2 = p3; q3 = p0
	# q0-q1 y q3-q2 son los lados largos; q0-q1 sera el borde alto o bajo
	var hi0 := q0
	var hi1 := q1
	var lo0 := q3
	var lo1 := q2
	if _rnd(i, 38) < 0.5:
		hi0 = q3; hi1 = q2; lo0 = q0; lo1 = q1
	var span := ((hi0 + hi1) * 0.5).distance_to((lo0 + lo1) * 0.5)
	var rise := clampf(span * 0.16, 0.5, 1.3)
	var ov := (lo0 - hi0).normalized() * 0.4
	var ovs := ov
	var L0 := lo0 + ovs
	var L1 := lo1 + ovs
	var H0 := Vector3(hi0.x, y + rise, hi0.y)
	var H1 := Vector3(hi1.x, y + rise, hi1.y)
	var A := Vector3(L0.x, y - 0.1, L0.y)
	var B := Vector3(L1.x, y - 0.1, L1.y)
	var st := _surf(c, "zinc")
	var u0 := 0.0
	var u1 := hi0.distance_to(hi1) / 2.0
	var vs := span / 2.0
	var tint := Color(0.95, 0.95, 0.95) if _rnd(i, 39) < 0.6 else Color(0.85, 0.62, 0.5)
	_tri(st, A, B, H1, Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, vs), tint)
	_tri(st, A, H1, H0, Vector2(u0, 0), Vector2(u1, vs), Vector2(u0, vs), tint)
	var det := _surf(c, "detail")
	var wc := wall_col if not brick else BRICK
	_tri(det, Vector3(hi0.x, y, hi0.y), Vector3(lo0.x, y, lo0.y), H0, Vector2(), Vector2(), Vector2(), wc)
	_tri(det, Vector3(hi1.x, y, hi1.y), Vector3(lo1.x, y, lo1.y), H1, Vector2(), Vector2(), Vector2(), wc)
	# pared alta del lado de la cumbrera
	_quad3(det, Vector3(hi0.x, y, hi0.y), Vector3(hi1.x, y, hi1.y), H1, H0, wc)

func _gable(c: Dictionary, poly: PackedVector2Array, h: float, col: Color, i: int) -> void:
	var p0 := poly[0]
	var p1 := poly[1]
	var p2 := poly[2]
	var p3 := poly[3]
	var long01 := p0.distance_to(p1) + p2.distance_to(p3) >= p1.distance_to(p2) + p3.distance_to(p0)
	var short_len := minf(p1.distance_to(p2), p0.distance_to(p1)) if long01 else minf(p0.distance_to(p1), p1.distance_to(p2))
	var rise := clampf(short_len * 0.25, 1.0, 2.4)
	var q0 := p0
	var q1 := p1
	var q2 := p2
	var q3 := p3
	if not long01:
		q0 = p1; q1 = p2; q2 = p3; q3 = p0
	var r1 := (q1 + q2) * 0.5
	var r2 := (q3 + q0) * 0.5
	var R1 := Vector3(r1.x, h + rise, r1.y)
	var R2 := Vector3(r2.x, h + rise, r2.y)
	var st := _surf(c, "teja")
	var rd := (r1 - r2) / maxf((r1 - r2).length(), 0.01)
	for side in range(2):
		var a: Vector2 = q0 if side == 0 else q2
		var b: Vector2 = q1 if side == 0 else q3
		var ra: Vector3 = R2 if side == 0 else R1
		var rb: Vector3 = R1 if side == 0 else R2
		var rpt: Vector2 = r2 if side == 0 else r1
		var outv := (a - rpt).normalized() * 0.5
		var ae := a + outv
		var be := b + outv
		var A := Vector3(ae.x, h - 0.12, ae.y)
		var B := Vector3(be.x, h - 0.12, be.y)
		var slope := sqrt(pow((ae - rpt).length(), 2.0) + (rise + 0.12) * (rise + 0.12))
		var ua := ae.dot(rd) / 1.6
		var ub := be.dot(rd) / 1.6
		var vs := slope / 2.4
		_tri(st, A, B, rb, Vector2(ua, 0), Vector2(ub, 0), Vector2(ub, vs), Color.WHITE)
		_tri(st, A, rb, ra, Vector2(ua, 0), Vector2(ub, vs), Vector2(ua, vs), Color.WHITE)
	var sw := _surf(c, "detail")
	_tri(sw, Vector3(q1.x, h, q1.y), Vector3(q2.x, h, q2.y), R1, Vector2(), Vector2(), Vector2(), col)
	_tri(sw, Vector3(q3.x, h, q3.y), Vector3(q0.x, h, q0.y), R2, Vector2(), Vector2(), Vector2(), col)

func _front_fence(c: Dictionary, poly: PackedVector2Array, ccw: bool, y0: float, setback: float) -> void:
	# reja blanca a lo largo del lado que da a la calle (retiro > 1 m)
	var st := _surf(c, "fence")
	var n := poly.size()
	for k in range(n):
		var a := poly[k]
		var b := poly[(k + 1) % n]
		var l := a.distance_to(b)
		if l < 3.0:
			continue
		var d := (b - a) / l
		var out := Vector2(d.y, -d.x) if ccw else Vector2(-d.y, d.x)
		var mid := (a + b) * 0.5
		var dr := _dist_to_road(mid + out * 0.3)
		if float(dr[0]) > setback + 1.5 or ((dr[1] as Vector2) - mid).normalized().dot(out) < 0.6:
			continue
		var a2 := a + out * (setback - 0.15)
		var b2 := b + out * (setback - 0.15)
		var ya := maxf(Ground.h(a2.x, a2.y), y0 - 0.2)
		var yb := maxf(Ground.h(b2.x, b2.y), y0 - 0.2)
		var tl := l / 3.0
		_tri(st, Vector3(a2.x, ya, a2.y), Vector3(b2.x, yb, b2.y), Vector3(b2.x, yb + 1.8, b2.y), Vector2(0, 1), Vector2(tl, 1), Vector2(tl, 0), Color.WHITE)
		_tri(st, Vector3(a2.x, ya, a2.y), Vector3(b2.x, yb + 1.8, b2.y), Vector3(a2.x, ya + 1.8, a2.y), Vector2(0, 1), Vector2(tl, 0), Vector2(0, 0), Color.WHITE)

# ------------------------------------------------------------ relieve de fachadas
const SHOPS := ["TIENDA DOÑA ROSA", "PANADERÍA EL GALERAS", "HELADOS DE PAILA", "MISCELÁNEA SAN JUAN", "DROGUERÍA ATRIZ",
	"FERRETERÍA NARIÑO", "PELUQUERÍA EL ESTILO", "EMPANADAS DE AÑEJO", "INTERNET Y RECARGAS", "CUY ASADO", "CAFÉ LA MERCED", "SASTRERÍA CENTRAL"]
const GRAFFITI := ["¡QUE VIVA PASTO!", "GALERAS VIVE", "CARNAVAL 2027", "SUR REBELDE", "PASTO CITY", "NEGROS Y BLANCOS"]

func _sign(text: String, pos: Vector3, out: Vector3, width: float, col: Color, edge: Color, tilt: float = 0.0) -> void:
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = 96
	lb.outline_size = 22
	lb.modulate = col
	lb.outline_modulate = edge
	lb.pixel_size = minf(0.0042, width / (text.length() * 66.0))
	lb.position = pos
	lb.rotation = Vector3(0, atan2(out.x, out.z), tilt)
	lb.double_sided = false
	lb.visibility_range_end = 60.0
	add_child(lb)

## Balcones, cornisas, columnas, aleros, toldos, letreros y grafitis en las fachadas que dan a la calle.
func _decorate(c: Dictionary, a: Vector2, b: Vector2, d2: Vector2, out2: Vector2, y0: float, floors: int, paint: Color, seed_i: int, major: bool) -> void:
	var det := _surf(c, "detail")
	var u := Vector3(d2.x, 0, d2.y)
	var o := Vector3(out2.x, 0, out2.y)
	var l := a.distance_to(b)
	var mid := Vector3((a.x + b.x) * 0.5, y0, (a.y + b.y) * 0.5)
	var trim := Color(0.95, 0.93, 0.87) if _rnd(seed_i, 60) < 0.65 else Color(0.35, 0.2, 0.14)
	var accent: Color = SIGNS[int(_rnd(seed_i, 61) * SIGNS.size()) % SIGNS.size()]
	var up := Vector3.UP
	# cornisas entre pisos y columnas en las esquinas
	for f in range(1, floors + 1):
		_obox(det, mid + up * (3.0 * f) + o * 0.09, u, o, Vector3(l + 0.1, 0.16, 0.2), trim)
	for e: Vector2 in [a, b]:
		_obox(det, Vector3(e.x, y0 + 1.5 * floors, e.y) + o * 0.05, u, o, Vector3(0.24, 3.0 * floors, 0.18), trim)
	# balcones con baranda y materas
	var has_balcony := floors >= 2 and l >= 3.2 and _rnd(seed_i, 62) < 0.6
	if has_balcony:
		for f in range(1, floors):
			if f > 1 and _rnd(seed_i, 63 + f) < 0.5:
				continue
			var w := minf(l - 0.8, 4.2)
			var base := mid + up * (3.0 * f + 0.1)
			var iron := Color(0.1, 0.1, 0.12) if _rnd(seed_i, 64) < 0.6 else trim
			_obox(det, base + o * 0.35, u, o, Vector3(w, 0.14, 0.7), trim)
			_obox(det, base + o * 0.67 + up * 0.98, u, o, Vector3(w, 0.07, 0.07), iron)
			var bars := int(w / 0.32)
			for j in range(bars + 1):
				_obox(det, base + o * 0.67 + u * (-w * 0.5 + w * j / bars) + up * 0.5, u, o, Vector3(0.04, 0.95, 0.04), iron)
			for s in [-0.35, 0.3]:
				var pot: Vector3 = base + o * 0.5 + u * (w * s) + up * 0.22
				_obox(det, pot, u, o, Vector3(0.28, 0.28, 0.28), Color(0.62, 0.3, 0.18))
				_obox(det, pot + up * 0.3, u, o, Vector3(0.38, 0.3, 0.34), Color(0.13, 0.42, 0.14))
				_obox(det, pot + up * 0.48, u, o, Vector3(0.18, 0.12, 0.18), accent)
	# alero de teja
	if _rnd(seed_i, 70) < 0.4:
		var hy := y0 + 3.0 * floors
		var p0 := Vector3(a.x, hy + 0.35, a.y)
		var p1 := Vector3(b.x, hy + 0.35, b.y)
		var tiles_n := int(l / 0.4) + 1
		for j in tiles_n:
			var q0 := p0.lerp(p1, float(j) / tiles_n)
			var q1 := p0.lerp(p1, float(j + 1) / tiles_n)
			var tc := Color(0.66, 0.27, 0.16) if j % 2 == 0 else Color(0.52, 0.2, 0.12)
			_quad3(det, q0, q1, q1 + o * 0.65 - up * 0.35, q0 + o * 0.65 - up * 0.35, tc)
			_quad3(det, q0 + o * 0.65 - up * 0.35, q1 + o * 0.65 - up * 0.35, q1, q0, tc.darkened(0.35))
	# toldo rayado y letrero
	var shop := _rnd(seed_i, 71) < (0.55 if major else 0.16)
	if shop and l >= 3.2:
		var w := minf(l - 0.6, 3.6)
		var stripes := int(w / 0.4)
		for j in stripes:
			var q0 := mid + up * 2.55 + u * (-w * 0.5 + w * j / stripes)
			var q1 := q0 + u * (w / stripes)
			var sc := accent if j % 2 == 0 else Color(0.96, 0.95, 0.9)
			var drop := o * 0.85 - up * 0.4
			_quad3(det, q0, q1, q1 + drop, q0 + drop, sc)
			_quad3(det, q0 + drop, q1 + drop, q1, q0, sc.darkened(0.3))
		_obox(det, mid + up * 2.86 + o * 0.16, u, o, Vector3(w, 0.5, 0.08), accent.darkened(0.25))
		_sign(SHOPS[int(_rnd(seed_i, 72) * SHOPS.size()) % SHOPS.size()], mid + up * 2.86 + o * 0.22, o, w - 0.2, Color.WHITE, Color(0.08, 0.06, 0.05))
	elif _rnd(seed_i, 73) < 0.1 and l >= 3.5:
		_sign(GRAFFITI[int(_rnd(seed_i, 74) * GRAFFITI.size()) % GRAFFITI.size()], mid + up * 1.5 + o * 0.12, o, minf(l - 0.6, 4.0),
			accent.lightened(0.25), Color(0.1, 0.02, 0.2), _rnd(seed_i, 75) * 0.14 - 0.07)
