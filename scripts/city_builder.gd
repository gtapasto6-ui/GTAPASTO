class_name CityBuilder
extends Node3D
## Ciudad de Nueva Aranda y alrededores: calles (CityRoads) + casas con estilo vernaculo de Pasto.

const CHUNK := 250.0         # unificado con SectorManager.SECTOR_SIZE (250x250 m)
var near_nodes: Array = []  # casas cercanas detalladas (distancia segun perfil grafico)
var far_nodes: Array = []   # casas lejanas (distancia de dibujado segun el perfil grafico)
const NEAR_DIST := 420.0     # valor por defecto; ajustado por perfil grafico
var active_near_dist := NEAR_DIST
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

# --- streaming por sectores y cache persistente ---
var cache := WorldCache.new()
var loaded_sectors: Dictionary = {}       # Vector2i -> {node, far_node, building_count, empty, from_cache, build_ms}
var _blds_by_sec: Dictionary = {}         # Vector2i -> Array[int] (edificios regulares)
var _lm_blds_by_sec: Dictionary = {}      # Vector2i -> Array[int] (edificios landmark)
var _walls_by_sec: Dictionary = {}        # Vector2i -> Array[Dictionary] (hero walls)
var _places_by_sec: Dictionary = {}       # Vector2i -> Array[Dictionary] (places/POIs 3D)
var _lines_by_sec: Dictionary = {}        # Vector2i -> Array[Dictionary] (muros/rejas/rios)
var _load_queue: Array = []               # Array[Vector2i] ordenada por prioridad
var _queued_set: Dictionary = {}          # Vector2i -> true
var _prewarm_queue: Array = []            # sectores adyacentes para precalentar PSEC en segundo plano
var _prewarm_set: Dictionary = {}
var _unload_queue: Array = []             # descarga escalonada (max 1 sector/frame)
var _pending_near_meshes: Array = []      # [{holder, surf_dict, sec}] malla detallada diferida (1/frame)
var _pending_collisions: Array = []       # [{holder, shape, sec}] colisiones diferidas (1/frame)
var _pending_sign_jobs: Array = []        # [{snode, sd}] letreros Label3D escalonados (max 2/frame)
var _build_mutex := Mutex.new()
var _bg_task_id := -1
var _bg_inflight := Vector2i(999999, 999999)
var _bg_inflight_prewarm := false
var _bg_result: Dictionary = {}
var _last_center := Vector2i(999999, 999999)
var _last_unload_r := 3
var _last_pinned: Dictionary = {}
var _pending_signs: Array = []            # captura temporal de letreros por sector
var _collecting_signs := false
var active_building_count := 0
var unloaded_sector_count := 0
var last_unload_ms := 0.0
var frame_budget_ms := 8.0
var _landmarks_holder: Node3D
var _streaming_ready := false

func build(d: Dictionary, initial_pos := Vector2.INF) -> void:
	var t0 := Time.get_ticks_msec()
	data = d
	roads = CityRoads.new()
	roads.prepare(d)
	roads.init_materials()
	segments = roads.segments
	median_pts = roads.median_pts
	build_profile["01_roads_prepare"] = Time.get_ticks_msec() - t0; t0 = Time.get_ticks_msec()
	_index_roads()
	_index_buildings()
	_index_sector_content()
	build_profile["02_index"] = Time.get_ticks_msec() - t0; t0 = Time.get_ticks_msec()
	_init_materials()
	cache.setup(data)
	var lm_init := Landmarks.new(self, data, {})
	lm_init.find_hospital_exit()
	build_profile["03_hospital_index"] = Time.get_ticks_msec() - t0; t0 = Time.get_ticks_msec()
	var start_pos := initial_pos
	if start_pos == Vector2.INF:
		start_pos = _default_start_pos()
	var start_sec := SectorManager.world_to_sector(start_pos)
	var init_list: Array = []
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			init_list.append(Vector2i(start_sec.x + dx, start_sec.y + dy))
	init_list.sort_custom(func(a: Vector2i, b: Vector2i): return a.distance_squared_to(start_sec) < b.distance_squared_to(start_sec))
	var idx := 0
	for sec in init_list:
		idx += 1
		ensure_sector_loaded(sec)
		if progreso.is_valid() and idx % 3 == 0:
			await progreso.call("Cargando sectores iniciales %d/%d... %d%%" % [idx, init_list.size(), 30 + 50 * idx / init_list.size()])
	_streaming_ready = true
	build_profile["04_initial_sectors"] = Time.get_ticks_msec() - t0

func _default_start_pos() -> Vector2:
	if FileAccess.file_exists("res://data/recorrido.json"):
		var p = JSON.parse_string(FileAccess.get_file_as_string("res://data/recorrido.json"))
		if typeof(p) == TYPE_ARRAY and not (p as Array).is_empty():
			var s0: Dictionary = (p as Array)[0]
			return Vector2(float(s0["x"]), float(s0["z"]))
	for r in data.get("roads", []):
		var pts: Array = r.get("pts", [])
		if not pts.is_empty():
			return _v2(pts[0])
	return Vector2.ZERO

func _index_sector_content() -> void:
	_blds_by_sec.clear()
	_lm_blds_by_sec.clear()
	_walls_by_sec.clear()
	_places_by_sec.clear()
	_lines_by_sec.clear()
	var blds: Array = data.get("buildings", [])
	for i in blds.size():
		var poly: PackedVector2Array = _bpolys[i]
		if poly.size() < 3:
			continue
		var cen := Vector2.ZERO
		for q in poly:
			cen += q
		cen /= float(poly.size())
		var sec := Vector2i(floori(cen.x / CHUNK), floori(cen.y / CHUNK))
		var bd: Dictionary = blds[i]
		if bd.has("use"):
			if not _lm_blds_by_sec.has(sec):
				_lm_blds_by_sec[sec] = []
			(_lm_blds_by_sec[sec] as Array).append(i)
		else:
			if not _blds_by_sec.has(sec):
				_blds_by_sec[sec] = []
			(_blds_by_sec[sec] as Array).append(i)
	for w in data.get("walls", []):
		var pts: Array = w.get("pts", [])
		if pts.is_empty():
			continue
		var p0 := _v2(pts[0])
		var sec := Vector2i(floori(p0.x / CHUNK), floori(p0.y / CHUNK))
		if not _walls_by_sec.has(sec):
			_walls_by_sec[sec] = []
		(_walls_by_sec[sec] as Array).append(w)
	for pl in data.get("places", []):
		var pts: Array = pl.get("pts", [])
		if pts.is_empty():
			continue
		var c := Vector2.ZERO
		for q in pts:
			c += _v2(q)
		c /= float(pts.size())
		var sec := Vector2i(floori(c.x / CHUNK), floori(c.y / CHUNK))
		if not _places_by_sec.has(sec):
			_places_by_sec[sec] = []
		(_places_by_sec[sec] as Array).append(pl)
	for ln in data.get("lines", []):
		var pts: Array = ln.get("pts", [])
		if pts.size() < 2:
			continue
		var pm := _v2(pts[pts.size() / 2])
		var sec := Vector2i(floori(pm.x / CHUNK), floori(pm.y / CHUNK))
		if not _lines_by_sec.has(sec):
			_lines_by_sec[sec] = []
		(_lines_by_sec[sec] as Array).append(ln)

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
					(_seggrid[cc] as Array).append([sa, sb, shw, c.type, c.name])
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

func nearest_street_name(p: Vector2, max_d: float = 14.0) -> String:
	var best_d2 := max_d * max_d
	var sn := ""
	var c := _cell(p, 40.0)
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var k := Vector2i(c.x + dx, c.y + dy)
			if not _seggrid.has(k):
				continue
			for s in _seggrid[k]:
				var nm: String = s[4]
				if nm == "":
					continue
				var q := Geometry2D.get_closest_point_to_segment(p, s[0], s[1])
				var d2 := p.distance_squared_to(q)
				if d2 < best_d2:
					best_d2 = d2
					sn = nm
	return sn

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

# ------------------------------------------------------------ materiales y landmarks globales
func _init_materials() -> void:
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

func _build_global_landmarks() -> void:
	var chunks: Dictionary = {}
	var lm := Landmarks.new(self, data, chunks)
	lm.build_places()
	lm.build_lines()
	_landmarks_holder = Node3D.new()
	_landmarks_holder.name = "GlobalLandmarks"
	add_child(_landmarks_holder)
	for key in chunks:
		var c: Dictionary = chunks[key]
		var mesh := ArrayMesh.new()
		for surf in c["st"]:
			var st: SurfaceTool = c["st"][surf]
			st.set_material(_mats[surf])
			if surf != "detail":
				st.generate_tangents()
			st.commit(mesh)
		if mesh.get_surface_count() > 0:
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.visibility_range_end = NEAR_DIST + 120.0
			_landmarks_holder.add_child(mi)
		var faces_arr: Array = c["faces"]
		if faces_arr.size() > 0:
			var body := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var shape := ConcavePolygonShape3D.new()
			shape.set_faces(PackedVector3Array(faces_arr))
			shape.backface_collision = true
			cs.shape = shape
			body.add_child(cs)
			_landmarks_holder.add_child(body)

# ------------------------------------------------------------ streaming por sectores
func is_sector_loaded(sec: Vector2i) -> bool:
	return loaded_sectors.has(sec)

func sector_building_count(sec: Vector2i) -> int:
	return (_blds_by_sec.get(sec, []) as Array).size() + (_lm_blds_by_sec.get(sec, []) as Array).size()

func ensure_area_loaded(pos: Vector2, radius: int = 1) -> void:
	var center := SectorManager.world_to_sector(pos)
	for dx in range(-radius, radius + 1):
		for dy in range(-radius, radius + 1):
			ensure_sector_loaded(Vector2i(center.x + dx, center.y + dy))

func _exit_tree() -> void:
	if _bg_task_id != -1:
		WorkerThreadPool.wait_for_task_completion(_bg_task_id)
		_bg_task_id = -1

func _is_sector_empty(sec: Vector2i) -> bool:
	var bcount := sector_building_count(sec)
	if bcount > 0:
		return false
	if not (_walls_by_sec.get(sec, []) as Array).is_empty():
		return false
	if roads != null and not (roads.chains_by_sector.get(sec, []) as Array).is_empty():
		return false
	if not (_places_by_sec.get(sec, []) as Array).is_empty():
		return false
	if not (_lines_by_sec.get(sec, []) as Array).is_empty():
		return false
	return true

func request_prewarm(center: Vector2i, ring: int) -> void:
	if not _streaming_ready or not _load_queue.is_empty():
		return
	for dx in range(-ring, ring + 1):
		for dy in range(-ring, ring + 1):
			if maxi(absi(dx), absi(dy)) < ring:
				continue
			var s := Vector2i(center.x + dx, center.y + dy)
			if loaded_sectors.has(s) or _queued_set.has(s) or _prewarm_set.has(s):
				continue
			if _is_sector_empty(s):
				continue
			if FileAccess.file_exists(cache.sector_path(s)):
				continue
			_prewarm_set[s] = true
			_prewarm_queue.append(s)
	if _prewarm_queue.size() > 1:
		_prewarm_queue.sort_custom(func(a: Vector2i, b: Vector2i): return a.distance_squared_to(center) < b.distance_squared_to(center))

func request_sectors(center: Vector2i, load_r: int, unload_r: int, pinned: Dictionary = {}) -> void:
	_last_center = center
	_last_unload_r = unload_r
	_last_pinned = pinned.duplicate()
	# Cancelacion segura de sectores en cola fuera del nuevo radio de carga
	if not _load_queue.is_empty():
		var kept: Array = []
		for q in _load_queue:
			var s: Vector2i = q
			if pinned.has(s) or maxi(absi(s.x - center.x), absi(s.y - center.y)) <= load_r:
				kept.append(s)
			else:
				_queued_set.erase(s)
		_load_queue = kept
	# Limpiar prewarm obsoleto
	if not _prewarm_queue.is_empty():
		var kept_pw: Array = []
		for q in _prewarm_queue:
			var s: Vector2i = q
			if maxi(absi(s.x - center.x), absi(s.y - center.y)) <= unload_r + 1:
				kept_pw.append(s)
			else:
				_prewarm_set.erase(s)
		_prewarm_queue = kept_pw
	# Encolar descargas lejanas escalonadas (max 1/frame en _process)
	for sec in loaded_sectors.keys():
		var s: Vector2i = sec
		if pinned.has(s):
			continue
		if maxi(absi(s.x - center.x), absi(s.y - center.y)) > unload_r:
			if not (s in _unload_queue):
				_unload_queue.append(s)
	var wanted: Array = []
	for dx in range(-load_r, load_r + 1):
		for dy in range(-load_r, load_r + 1):
			var s := Vector2i(center.x + dx, center.y + dy)
			if not loaded_sectors.has(s) and not _queued_set.has(s) and s != _bg_inflight:
				wanted.append(s)
	for s in pinned.keys():
		var ps: Vector2i = s
		if not loaded_sectors.has(ps) and not _queued_set.has(ps) and ps != _bg_inflight:
			wanted.append(ps)
	if not wanted.is_empty():
		for s in wanted:
			_queued_set[s] = true
			_load_queue.append(s)
		_load_queue.sort_custom(func(a: Vector2i, b: Vector2i): return a.distance_squared_to(center) < b.distance_squared_to(center))

func _worker_build_sector(sec: Vector2i, prewarm_only: bool) -> void:
	var t0 := Time.get_ticks_usec()
	_build_mutex.lock()
	var cached := cache.load_sector(sec)
	if not cached.is_empty():
		var col_shape: ConcavePolygonShape3D = null
		if not prewarm_only:
			var faces_c: PackedVector3Array = cached.get("faces", PackedVector3Array())
			if faces_c.size() > 0:
				col_shape = ConcavePolygonShape3D.new()
				col_shape.set_faces(faces_c)
				col_shape.backface_collision = true
		_bg_result = {
			"sec": sec,
			"payload": cached,
			"col_shape": col_shape,
			"from_cache": true,
			"build_ms": (Time.get_ticks_usec() - t0) / 1000.0,
			"prewarm_only": prewarm_only,
		}
		_build_mutex.unlock()
		return
	var payload := _build_sector_payload(sec)
	cache.save_sector(sec, payload)
	var col_shape2: ConcavePolygonShape3D = null
	if not prewarm_only:
		var faces_p: PackedVector3Array = payload.get("faces", PackedVector3Array())
		if faces_p.size() > 0:
			col_shape2 = ConcavePolygonShape3D.new()
			col_shape2.set_faces(faces_p)
			col_shape2.backface_collision = true
	_bg_result = {
		"sec": sec,
		"payload": payload,
		"col_shape": col_shape2,
		"from_cache": false,
		"build_ms": (Time.get_ticks_usec() - t0) / 1000.0,
		"prewarm_only": prewarm_only,
	}
	_build_mutex.unlock()

func _process(_delta: float) -> void:
	if not _streaming_ready:
		return
	var t_start := Time.get_ticks_usec()

	# 0) Malla detallada incremental (max 2 superficies/frame para eliminar picos de subida VBO en OpenGL)
	var did_heavy := false
	if not _pending_near_meshes.is_empty():
		var nj: Dictionary = _pending_near_meshes[0]
		var raw_holder = nj["holder"]
		var sec_n: Vector2i = nj["sec"]
		if not is_instance_valid(raw_holder) or not loaded_sectors.has(sec_n):
			_pending_near_meshes.pop_front()
		else:
			var holder_n: Node3D = raw_holder
			var mesh_n: ArrayMesh = nj.get("mesh")
			if mesh_n == null:
				mesh_n = ArrayMesh.new()
				nj["mesh"] = mesh_n
			var pairs: Array = nj["pairs"]
			var idx_p: int = int(nj["idx"])
			var added_s := 0
			while idx_p < pairs.size() and added_s < 2:
				var pair: Array = pairs[idx_p]
				var s_idx := mesh_n.get_surface_count()
				mesh_n.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pair[0])
				mesh_n.surface_set_material(s_idx, pair[1])
				idx_p += 1
				added_s += 1
			nj["idx"] = idx_p
			did_heavy = true
			if idx_p >= pairs.size():
				_pending_near_meshes.pop_front()
				if mesh_n.get_surface_count() > 0:
					var ni := MeshInstance3D.new()
					ni.mesh = mesh_n
					ni.visibility_range_end = active_near_dist
					ni.visibility_range_end_margin = 40.0
					ni.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
					near_nodes.append(ni)
					holder_n.add_child(ni)
					(loaded_sectors[sec_n] as Dictionary)["near_node"] = ni

	# 1) Colisiones diferidas (max 1 sector/frame; usa shape ya cocinado en el worker thread)
	if not did_heavy and not _pending_collisions.is_empty():
		var cjob: Dictionary = _pending_collisions.pop_front()
		var raw_c = cjob["holder"]
		var shape: ConcavePolygonShape3D = cjob.get("shape")
		if is_instance_valid(raw_c) and shape != null:
			var holder: Node = raw_c
			var body := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			cs.shape = shape
			body.add_child(cs)
			holder.add_child(body)
			did_heavy = true

	# 1b) Letreros Label3D escalonados (max 1/frame para evitar picos del atlas de fuente en GPU)
	if not did_heavy and not _pending_sign_jobs.is_empty():
		var sj: Dictionary = _pending_sign_jobs.pop_front()
		var raw_sn = sj["snode"]
		if is_instance_valid(raw_sn):
			var sn: Node3D = raw_sn
			_spawn_sign_node(sn, sj["sd"] as Dictionary)

	# 2) Descarga escalonada (max 1 sector/frame)
	if not did_heavy and not _unload_queue.is_empty():
		var u: Vector2i = _unload_queue.pop_front()
		if not _last_pinned.has(u) and maxi(absi(u.x - _last_center.x), absi(u.y - _last_center.y)) > _last_unload_r:
			unload_sector(u)
			did_heavy = true

	# 3) Cosechar resultado del worker en segundo plano (instanciacion rapida < 2 ms)
	if not did_heavy and _bg_task_id != -1 and WorkerThreadPool.is_task_completed(_bg_task_id):
		WorkerThreadPool.wait_for_task_completion(_bg_task_id)
		_bg_task_id = -1
		var res := _bg_result
		_bg_result = {}
		var done_sec := _bg_inflight
		_bg_inflight = Vector2i(999999, 999999)
		_bg_inflight_prewarm = false
		if not res.is_empty() and not bool(res.get("prewarm_only", false)):
			var still_needed: bool = _last_pinned.has(done_sec) or _last_center.x == 999999 or maxi(absi(done_sec.x - _last_center.x), absi(done_sec.y - _last_center.y)) <= _last_unload_r
			if still_needed and not loaded_sectors.has(done_sec):
				_instantiate_sector_from_payload(done_sec, res["payload"] as Dictionary, bool(res["from_cache"]), float(res["build_ms"]), true, res.get("col_shape"))

	# 4) Lanzar siguiente tarea en segundo plano (sin bloquear el hilo principal)
	if _bg_task_id == -1:
		while not _load_queue.is_empty():
			var sec: Vector2i = _load_queue.pop_front()
			_queued_set.erase(sec)
			if loaded_sectors.has(sec):
				continue
			if _is_sector_empty(sec):
				loaded_sectors[sec] = {
					"node": null, "near_node": null, "far_node": null,
					"building_count": 0, "empty": true, "from_cache": false, "build_ms": 0.0,
				}
				if (Time.get_ticks_usec() - t_start) / 1000.0 >= frame_budget_ms:
					break
				continue
			_bg_inflight = sec
			_bg_inflight_prewarm = false
			_bg_task_id = WorkerThreadPool.add_task(_worker_build_sector.bind(sec, false))
			break
		# Si no hay carga activa, precalentar en segundo plano 1 sector del anillo siguiente
		if _bg_task_id == -1 and not _prewarm_queue.is_empty():
			var psec: Vector2i = _prewarm_queue.pop_front()
			_prewarm_set.erase(psec)
			if not loaded_sectors.has(psec) and not _is_sector_empty(psec) and not FileAccess.file_exists(cache.sector_path(psec)):
				_bg_inflight = psec
				_bg_inflight_prewarm = true
				_bg_task_id = WorkerThreadPool.add_task(_worker_build_sector.bind(psec, true))

func set_lod_distances(near_d: float, far_d: float) -> void:
	active_near_dist = near_d
	for ni in near_nodes:
		if is_instance_valid(ni):
			(ni as MeshInstance3D).visibility_range_end = near_d
	for fi in far_nodes:
		if is_instance_valid(fi):
			var fm := fi as MeshInstance3D
			fm.visibility_range_begin = near_d
			fm.visibility_range_end = far_d

func unload_sector(sec: Vector2i) -> bool:
	if not loaded_sectors.has(sec):
		return false
	var t0 := Time.get_ticks_usec()
	var rec: Dictionary = loaded_sectors[sec]
	var nn: Node = rec.get("near_node")
	if nn != null:
		near_nodes.erase(nn)
	var fn: Node = rec.get("far_node")
	if fn != null:
		far_nodes.erase(fn)
	var node: Node = rec.get("node")
	if node != null and is_instance_valid(node):
		node.queue_free()
	active_building_count = maxi(0, active_building_count - int(rec.get("building_count", 0)))
	loaded_sectors.erase(sec)
	unloaded_sector_count += 1
	last_unload_ms = (Time.get_ticks_usec() - t0) / 1000.0
	return true

func ensure_sector_loaded(sec: Vector2i) -> bool:
	if loaded_sectors.has(sec):
		return true
	var t0 := Time.get_ticks_usec()
	var bcount := sector_building_count(sec)
	var walls: Array = _walls_by_sec.get(sec, [])
	var rchains: Array = roads.chains_by_sector.get(sec, []) if roads != null else []
	var s_places: Array = _places_by_sec.get(sec, [])
	var s_lines: Array = _lines_by_sec.get(sec, [])
	if bcount == 0 and walls.is_empty() and rchains.is_empty() and s_places.is_empty() and s_lines.is_empty():
		loaded_sectors[sec] = {
			"node": null,
			"far_node": null,
			"building_count": 0,
			"empty": true,
			"from_cache": false,
			"build_ms": (Time.get_ticks_usec() - t0) / 1000.0,
		}
		return true
	_build_mutex.lock()
	var cached := cache.load_sector(sec)
	if not cached.is_empty():
		_build_mutex.unlock()
		_instantiate_sector_from_payload(sec, cached, true, (Time.get_ticks_usec() - t0) / 1000.0, false)
		return true
	var payload := _build_sector_payload(sec)
	cache.save_sector(sec, payload)
	_build_mutex.unlock()
	_instantiate_sector_from_payload(sec, payload, false, (Time.get_ticks_usec() - t0) / 1000.0, false)
	return true

func _build_sector_payload(sec: Vector2i) -> Dictionary:
	var chunks: Dictionary = {}
	_pending_signs = []
	_collecting_signs = true
	var blds: Array = data.get("buildings", [])
	var reg_ids: Array = _blds_by_sec.get(sec, [])
	for idx in reg_ids:
		var i: int = idx
		_one_building(chunks, blds[i], _bpolys[i], i)
	for w in _walls_by_sec.get(sec, []):
		_hero_wall(chunks, w)
	var lm_ids: Array = _lm_blds_by_sec.get(sec, [])
	var s_places: Array = _places_by_sec.get(sec, [])
	var s_lines: Array = _lines_by_sec.get(sec, [])
	if not lm_ids.is_empty() or not s_places.is_empty() or not s_lines.is_empty():
		var lm := Landmarks.new(self, data, chunks)
		for idx in lm_ids:
			var i: int = idx
			lm.building(blds[i], _bpolys[i], i)
		for pl in s_places:
			lm.build_place(pl)
		for ln in s_lines:
			lm.build_line(ln)
	_collecting_signs = false
	var signs_copy := _pending_signs.duplicate()
	_pending_signs = []
	var road_surfaces: Dictionary = roads.build_sector_surfaces(sec) if roads != null else {}

	# Consolidar superficies de cualquier sub-chunk generado en este sector
	var surf_arrays: Dictionary = {}
	var all_faces := PackedVector3Array()
	var merged_sts: Dictionary = {}
	for k in chunks:
		var c: Dictionary = chunks[k]
		for sname in c["st"]:
			if not merged_sts.has(sname):
				merged_sts[sname] = []
			(merged_sts[sname] as Array).append(c["st"][sname])
		var farr: Array = c["faces"]
		if not farr.is_empty():
			all_faces.append_array(PackedVector3Array(farr))
	for sname in merged_sts:
		var arr_list: Array = []
		for st_obj in merged_sts[sname]:
			var st: SurfaceTool = st_obj
			if sname != "detail":
				st.generate_tangents()
			var arr := st.commit_to_arrays()
			if not arr.is_empty() and arr[Mesh.ARRAY_VERTEX] != null and not (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
				arr_list.append(arr)
		if not arr_list.is_empty():
			surf_arrays[sname] = arr_list

	var far_st := _build_far_for_sector(reg_ids, lm_ids)
	var far_arrays: Array = []
	if far_st != null:
		var fa := far_st.commit_to_arrays()
		if not fa.is_empty() and fa[Mesh.ARRAY_VERTEX] != null and not (fa[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			far_arrays = fa

	return {
		"surfaces": surf_arrays,
		"road_surfaces": road_surfaces,
		"far_arrays": far_arrays,
		"faces": all_faces,
		"signs": signs_copy,
		"building_count": reg_ids.size() + lm_ids.size(),
	}

func _instantiate_sector_from_payload(sec: Vector2i, payload: Dictionary, from_cache: bool, build_ms: float, defer_collision := false, prebuilt_shape: ConcavePolygonShape3D = null) -> void:
	var holder := Node3D.new()
	holder.name = "Sector_%d_%d" % [sec.x, sec.y]
	add_child(holder)

	var surf_dict: Dictionary = payload.get("surfaces", {})
	var ni: MeshInstance3D = null
	if defer_collision and not surf_dict.is_empty():
		var pairs: Array = []
		for sname in surf_dict:
			var mat: Material = _mats.get(sname)
			if mat == null:
				continue
			for arr in surf_dict[sname]:
				pairs.append([arr, mat])
		if not pairs.is_empty():
			_pending_near_meshes.append({"holder": holder, "pairs": pairs, "idx": 0, "mesh": null, "sec": sec})
	else:
		var mesh := ArrayMesh.new()
		for sname in surf_dict:
			var mat: Material = _mats.get(sname)
			if mat == null:
				continue
			for arr in surf_dict[sname]:
				var s_idx := mesh.get_surface_count()
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				mesh.surface_set_material(s_idx, mat)
		if mesh.get_surface_count() > 0:
			ni = MeshInstance3D.new()
			ni.mesh = mesh
			ni.visibility_range_end = active_near_dist
			ni.visibility_range_end_margin = 40.0
			ni.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			near_nodes.append(ni)
			holder.add_child(ni)

	var road_dict: Dictionary = payload.get("road_surfaces", {})
	if not road_dict.is_empty() and roads != null:
		var rmesh := ArrayMesh.new()
		for rname in road_dict:
			var rmat: Material = roads.road_mats.get(rname)
			if rmat == null:
				continue
			var r_idx := rmesh.get_surface_count()
			rmesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, road_dict[rname])
			rmesh.surface_set_material(r_idx, rmat)
		if rmesh.get_surface_count() > 0:
			var rmi := MeshInstance3D.new()
			rmi.name = "Roads"
			rmi.mesh = rmesh
			rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(rmi)

	var fi: MeshInstance3D = null
	var far_arr: Array = payload.get("far_arrays", [])
	if not far_arr.is_empty():
		var fmesh := ArrayMesh.new()
		fmesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, far_arr)
		fmesh.surface_set_material(0, _mats["detail"])
		fi = MeshInstance3D.new()
		fi.mesh = fmesh
		fi.visibility_range_begin = active_near_dist
		fi.visibility_range_begin_margin = 40.0
		fi.visibility_range_end = GraphicsProfiles.far_for(GraphicsProfiles.saved_level())
		fi.visibility_range_end_margin = 120.0
		fi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		far_nodes.append(fi)
		holder.add_child(fi)

	var faces: PackedVector3Array = payload.get("faces", PackedVector3Array())
	if faces.size() > 0 or prebuilt_shape != null:
		if defer_collision and prebuilt_shape != null:
			_pending_collisions.append({"holder": holder, "shape": prebuilt_shape, "sec": sec})
		else:
			var body := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var shape := prebuilt_shape
			if shape == null:
				shape = ConcavePolygonShape3D.new()
				shape.set_faces(faces)
				shape.backface_collision = true
			cs.shape = shape
			body.add_child(cs)
			holder.add_child(body)

	var signs: Array = payload.get("signs", [])
	if not signs.is_empty():
		var snode := Node3D.new()
		snode.name = "Signs"
		holder.add_child(snode)
		if defer_collision:
			# En perfiles BAJO/MEDIO solo encolar letreros cercanos (hasta 12/sector) para evitar picos del atlas de fuente
			var lim := 12 if GraphicsProfiles.level <= 1 else signs.size()
			for idx_s in mini(lim, signs.size()):
				_pending_sign_jobs.append({"snode": snode, "sd": signs[idx_s]})
		else:
			for sd in signs:
				_spawn_sign_node(snode, sd)

	var bcnt := int(payload.get("building_count", 0))
	active_building_count += bcnt
	loaded_sectors[sec] = {
		"node": holder,
		"near_node": ni,
		"far_node": fi,
		"building_count": bcnt,
		"empty": false,
		"from_cache": from_cache,
		"build_ms": build_ms,
	}

## version liviana por sector (solo paredes y tapa de color) para ver la ciudad de lejos
func _build_far_for_sector(reg_ids: Array, lm_ids: Array) -> SurfaceTool:
	var all_ids: Array = []
	all_ids.append_array(reg_ids)
	all_ids.append_array(lm_ids)
	if all_ids.is_empty():
		return null
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blds: Array = data.get("buildings", [])
	for idx in all_ids:
		var i: int = idx
		var bd: Dictionary = blds[i]
		var poly: PackedVector2Array = _bpolys[i]
		if poly.size() < 3:
			continue
		var y0 := float(bd.get("y0", 0.0))
		var h := float(bd["h"]) if float(bd["h"]) > 0.0 else 3.0 * (1 + int(_rnd(i, 21) * 3.0))
		var fcen := Vector2.ZERO
		for q in poly:
			fcen += q
		fcen /= float(poly.size())
		var arch_far := PastoArchitecture.classify(bd, fcen, absf(_signed_area(poly)), clampi(int(round(h / 3.0)), 1, 6), false, i)
		var col: Color = BRICK if arch_far["fin"] == "brick" else (arch_far["paint"] as Color)
		col = col.darkened(0.10)
		for k in poly.size():
			var a := poly[k]
			var b := poly[(k + 1) % poly.size()]
			_quad3(st, Vector3(a.x, y0 - 1.0, a.y), Vector3(b.x, y0 - 1.0, b.y), Vector3(b.x, y0 + h, b.y), Vector3(a.x, y0 + h, a.y), col)
		var tri_idx := Geometry2D.triangulate_polygon(poly)
		for t in range(0, tri_idx.size(), 3):
			var p0 := poly[tri_idx[t]]
			var p1 := poly[tri_idx[t + 1]]
			var p2 := poly[tri_idx[t + 2]]
			_tri(st, Vector3(p0.x, y0 + h, p0.y), Vector3(p1.x, y0 + h, p1.y), Vector3(p2.x, y0 + h, p2.y), Vector2(), Vector2(), Vector2(), Color(0.55, 0.54, 0.52))
	return st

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
	# clasificacion arquitectonica determinista por zona de Pasto (10 familias)
	var arch := PastoArchitecture.classify(bd, cen, area, floors, near_major, i)
	var fin: String = arch["fin"]
	var paint: Color = arch["paint"]
	var paint2: Color = PAINTS[int(_rnd(i, 24) * PAINTS.size()) % PAINTS.size()]
	var sign_col: Color = SIGNS[int(_rnd(i, 25) * SIGNS.size()) % SIGNS.size()]
	var brick_t := Color.WHITE.darkened(_rnd(i, 26) * 0.1)
	var roof_pref: String = arch["roof_pref"]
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
	# --- techo segun familia arquitectonica y zona
	var style_r := _rnd(i, 32)
	var rect := n == 4
	if rect and floors <= 3 and area < 420.0 and roof_pref == "teja":
		_gable(c, poly, y0 + H, paint, i)
	elif rect and floors <= 2 and area < 320.0 and (roof_pref == "zinc" or style_r < 0.28):
		_shed(c, poly, y0 + H, paint if not (fin == "brick") else brick_t, i, fin == "brick")
	elif rect and floors <= 3 and area < 320.0 and style_r < 0.36:
		_gable(c, poly, y0 + H, paint, i)
	else:
		var pcol := (brick_t * BRICK) if (fin == "brick" or (fin == "mixed")) else paint.lerp(Color.WHITE, 0.12)
		_flat_roof(c, poly, y0 + H, pcol, area, i, fin != "paint" and roof_pref != "teja", paint)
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
	var sd := {"text": text, "pos": pos, "out": out, "width": width, "col": col, "edge": edge, "tilt": tilt}
	if _collecting_signs:
		_pending_signs.append(sd)
		return
	_spawn_sign_node(self, sd)

func _spawn_sign_node(parent: Node3D, sd: Dictionary) -> void:
	var text: String = sd["text"]
	var out: Vector3 = sd["out"]
	var width: float = float(sd["width"])
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = 48
	lb.outline_size = 10
	lb.modulate = sd["col"]
	lb.outline_modulate = sd["edge"]
	lb.pixel_size = minf(0.0084, width / maxf(text.length() * 33.0, 1.0))
	lb.position = sd["pos"]
	lb.rotation = Vector3(0, atan2(out.x, out.z), float(sd["tilt"]))
	lb.double_sided = false
	lb.visibility_range_end = 55.0
	parent.add_child(lb)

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
