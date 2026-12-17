class_name CityRoads
extends RefCounted
## Calles de Nueva Aranda: calzada de concreto en losas, bordillo, anden angosto, separador con pasto,
## flechas, cebras, "X" y nombres pintados. Todo sigue la ladera (alturas del terreno estampado).

const CURB_H := 0.14
const CURB_W := 0.12
const SW := 1.35
const PATH_TYPES := ["footway", "pedestrian", "path", "steps", "cycleway"]
const MAJOR := ["tertiary", "secondary", "primary", "trunk"]
const VEH_TYPES := ["tertiary", "secondary", "primary", "trunk", "residential", "unclassified", "living_street", "service"]

class Chain:
	var P := PackedVector2Array()
	var Y := PackedFloat32Array()
	var N := PackedVector2Array()      # normal con miter (lado +)
	var cum := PackedFloat32Array()
	var hw := 3.0
	var type := ""
	var name := ""
	var ow := false
	var id := 0
	var jd := PackedFloat32Array()     # distancia a la union mas cercana
	var jr := PackedFloat32Array()     # radio de esa union
	var med := PackedInt32Array()      # lado (+1/-1) donde hay separador, 0 = no
	var medq := PackedVector2Array()   # punto de la otra calzada
	var medy := PackedFloat32Array()

var chains: Array = []
var chains_by_sector: Dictionary = {}  # Vector2i -> Array[Chain]
var road_mats: Dictionary = {}
var junctions: Dictionary = {}        # key -> {"p": Vector2, "y": float, "r": float}
var median_pts: Array = []            # [Vector2 pos, float y]
var segments: Array = []              # para el minimapa y nombres: [a, b, nombre]
var label_nodes: Array = []

var _st: Dictionary = {}
var _med_seen: Dictionary = {}

func _v2(p) -> Vector2:
	return Vector2(p[0], p[1])

func _sb(name: String, mat: Material) -> SurfaceTool:
	if not _st.has(name):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(mat)
		_st[name] = st
	return _st[name]

func _vtx(st: SurfaceTool, p: Vector2, y: float, n: Vector3, uv: Vector2) -> void:
	st.set_normal(n)
	st.set_uv(uv)
	st.add_vertex(Vector3(p.x, y, p.y))

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2) -> void:
	for q in [[a, ua], [b, ub], [c, uc], [a, ua], [c, uc], [d, ud]]:
		st.set_normal(n)
		st.set_uv(q[1])
		st.add_vertex(q[0])

# ------------------------------------------------------------ preparar cadenas
func prepare(data: Dictionary) -> void:
	var deg: Dictionary = {}
	var cid := 0
	for r in data["roads"]:
		var kind: String = r["type"]
		var c := Chain.new()
		c.type = kind
		c.name = r["name"]
		c.ow = bool(r.get("ow", false))
		c.hw = float(r["w"]) * 0.5
		c.id = cid
		cid += 1
		var last := Vector2(1e9, 1e9)
		for p in r["pts"]:
			var q := _v2(p)
			if q.distance_to(last) < 0.05:
				continue
			c.P.append(q)
			c.Y.append(float(p[2]) if p.size() > 2 else Ground.h(q.x, q.y) + 0.06)
			last = q
		if c.P.size() < 2:
			continue
		var n := c.P.size()
		c.cum.resize(n)
		c.N.resize(n)
		var s := 0.0
		for i in range(n):
			if i > 0:
				s += c.P[i].distance_to(c.P[i - 1])
			c.cum[i] = s
			var d0 := Vector2.ZERO
			var d1 := Vector2.ZERO
			if i > 0:
				d0 = (c.P[i] - c.P[i - 1]).normalized()
			if i < n - 1:
				d1 = (c.P[i + 1] - c.P[i]).normalized()
			if i == 0:
				d0 = d1
			if i == n - 1:
				d1 = d0
			var n0 := Vector2(-d0.y, d0.x)
			var n1 := Vector2(-d1.y, d1.x)
			var nm := (n0 + n1)
			nm = nm.normalized() if nm.length() > 0.001 else n0
			var k := 1.0 / maxf(0.55, nm.dot(n0))
			c.N[i] = nm * minf(k, 1.8)
		c.jd.resize(n)
		c.jr.resize(n)
		c.med.resize(n)
		c.medq.resize(n)
		c.medy.resize(n)
		for i in range(n):
			c.jd[i] = 999.0
		chains.append(c)
		var mid_p := c.P[c.P.size() / 2]
		var csec := SectorManager.world_to_sector(mid_p)
		if not chains_by_sector.has(csec):
			chains_by_sector[csec] = []
		(chains_by_sector[csec] as Array).append(c)
		for i in range(c.P.size()):
			segments.append([c.P[i], c.P[mini(i + 1, c.P.size() - 1)], c.name])
		if kind in PATH_TYPES:
			continue
		for i in range(n):
			var k2 := RoadNet.key(c.P[i])
			if not deg.has(k2):
				deg[k2] = {"nb": {}, "p": c.P[i], "y": c.Y[i], "r": c.hw}
			var dd: Dictionary = deg[k2]
			(dd["nb"] as Dictionary)[RoadNet.key(c.P[maxi(i - 1, 0)]) if i > 0 else RoadNet.key(c.P[1])] = true
			(dd["nb"] as Dictionary)[RoadNet.key(c.P[mini(i + 1, n - 1)]) if i < n - 1 else RoadNet.key(c.P[n - 2])] = true
			dd["r"] = maxf(float(dd["r"]), c.hw)
	for k in deg:
		var dd: Dictionary = deg[k]
		if (dd["nb"] as Dictionary).size() >= 3:
			junctions[k] = {"p": dd["p"], "y": dd["y"], "r": dd["r"]}
	# distancia a union a lo largo de cada cadena
	for c: Chain in chains:
		if c.type in PATH_TYPES:
			continue
		var n := c.P.size()
		var best := 999.0
		var br := 0.0
		for i in range(n):
			var k := RoadNet.key(c.P[i])
			if junctions.has(k):
				best = 0.0
				br = float((junctions[k] as Dictionary)["r"])
			elif i > 0:
				best += c.cum[i] - c.cum[i - 1]
			c.jd[i] = best
			c.jr[i] = br
		best = 999.0
		for i in range(n - 1, -1, -1):
			var k := RoadNet.key(c.P[i])
			if junctions.has(k):
				best = 0.0
				br = float((junctions[k] as Dictionary)["r"])
			elif i < n - 1:
				best += c.cum[i + 1] - c.cum[i]
			if best < c.jd[i]:
				c.jd[i] = best
				c.jr[i] = br
	_find_medians()

func _find_medians() -> void:
	var grid: Dictionary = {}
	for c: Chain in chains:
		if not c.ow or c.type in PATH_TYPES:
			continue
		for i in range(c.P.size()):
			var k := Vector2i(floori(c.P[i].x / 12.0), floori(c.P[i].y / 12.0))
			if not grid.has(k):
				grid[k] = []
			(grid[k] as Array).append([c, i])
	for c: Chain in chains:
		if not c.ow or c.type in PATH_TYPES:
			continue
		var n := c.P.size()
		for i in range(n):
			var p := c.P[i]
			var dirA := (c.P[mini(i + 1, n - 1)] - c.P[maxi(i - 1, 0)]).normalized()
			var kc := Vector2i(floori(p.x / 12.0), floori(p.y / 12.0))
			var best := 1e9
			var bq := Vector2.ZERO
			var by := 0.0
			var bhw := 0.0
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					var kk := Vector2i(kc.x + dx, kc.y + dy)
					if not grid.has(kk):
						continue
					for e in grid[kk]:
						var o: Chain = e[0]
						if o == c:
							continue
						var j: int = e[1]
						var dirB := (o.P[mini(j + 1, o.P.size() - 1)] - o.P[maxi(j - 1, 0)]).normalized()
						if dirA.dot(dirB) > -0.3:
							continue
						# proyectar sobre los dos segmentos vecinos
						for sj in [j - 1, j]:
							if sj < 0 or sj + 1 >= o.P.size():
								continue
							var q := Geometry2D.get_closest_point_to_segment(p, o.P[sj], o.P[sj + 1])
							var dd := p.distance_to(q)
							if dd < best:
								best = dd
								bq = q
								var tt := 0.0
								var sl := o.P[sj].distance_to(o.P[sj + 1])
								if sl > 0.01:
									tt = o.P[sj].distance_to(q) / sl
								by = lerpf(o.Y[sj], o.Y[sj + 1], tt)
								bhw = o.hw
			if best < c.hw + bhw + 12.0 and best > c.hw + bhw + 0.6:
				var side := 1 if c.N[i].dot(bq - p) > 0.0 else -1
				c.med[i] = side
				c.medq[i] = bq
				c.medy[i] = by

# ------------------------------------------------------------ mallas (por sector + compatibilidad)
func init_materials() -> void:
	if not road_mats.is_empty():
		return
	var m_road := WeatherSystem.surface_mat("road_concrete.png", Color.WHITE, 0.9, "road_concrete_n.png", 1.1, 1.0)
	var m_curb := WeatherSystem.surface_mat("sidewalk_conc.png", Color(0.80, 0.80, 0.78), 0.9, "sidewalk_conc_n.png", 1.0, 0.0)
	var m_walk := WeatherSystem.surface_mat("sidewalk_conc.png", Color(0.84, 0.83, 0.80), 0.9, "sidewalk_conc_n.png", 1.0, 0.5)
	var m_path := WeatherSystem.surface_mat("sidewalk_conc.png", Color(0.9, 0.88, 0.85), 0.9, "sidewalk_conc_n.png", 1.0, 0.5)
	var m_grass := Tex.mat("grass2.png", Color(0.95, 1.0, 0.9), 0.95, "grass2_n.png")
	var paint_w := Tex.flat(Color(0.84, 0.84, 0.80), 0.85)
	var paint_x := Tex.flat(Color(0.72, 0.72, 0.68), 0.9)
	WeatherSystem.register(paint_w, 0.8, 0.45)
	WeatherSystem.register(paint_x, 0.8, 0.45)
	WeatherSystem.register(m_grass, 0.82, 0.75)
	road_mats = {
		"road": m_road, "curb": m_curb, "walk": m_walk, "path": m_path,
		"grass": m_grass, "paint": paint_w, "paintx": paint_x,
	}

func build_sector_surfaces(sec: Vector2i) -> Dictionary:
	var sec_chains: Array = chains_by_sector.get(sec, [])
	if sec_chains.is_empty():
		return {}
	_st = {}
	for k in ["road", "curb", "walk", "path", "grass", "paint", "paintx"]:
		var st_new := SurfaceTool.new()
		st_new.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[k] = st_new
	for c: Chain in sec_chains:
		if c.type in PATH_TYPES:
			_path_ribbon(c)
		else:
			_road(c)
	for c: Chain in sec_chains:
		if c.type in PATH_TYPES:
			continue
		_paint(c)
	var out: Dictionary = {}
	for sname in ["road", "curb", "walk", "path", "grass", "paint", "paintx"]:
		var st: SurfaceTool = _st[sname]
		var probe := st.commit_to_arrays()
		if probe.is_empty() or probe[Mesh.ARRAY_VERTEX] == null or (probe[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			continue
		if sname in ["road", "curb", "walk", "path", "grass"]:
			st.generate_tangents()
			out[sname] = st.commit_to_arrays()
		else:
			out[sname] = probe
	_st = {}
	return out

func build(parent: Node3D) -> void:
	init_materials()
	_st = {}
	for k in road_mats:
		_sb(k, road_mats[k])
	for c: Chain in chains:
		if c.type in PATH_TYPES:
			_path_ribbon(c)
		else:
			_road(c)
	for c: Chain in chains:
		if c.type in PATH_TYPES:
			continue
		_paint(c)
	_medians()
	var mesh := ArrayMesh.new()
	for name in ["road", "curb", "walk", "path", "grass"]:
		var st: SurfaceTool = _st[name]
		st.generate_tangents()
		st.commit(mesh)
	for name in ["paint", "paintx"]:
		(_st[name] as SurfaceTool).commit(mesh)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

func _sp(c: Chain, i: int, s: float) -> Vector2:
	return c.P[i] + c.N[i] * s

func _road(c: Chain) -> void:
	var st_r: SurfaceTool = _st["road"]
	var st_c: SurfaceTool = _st["curb"]
	var st_w: SurfaceTool = _st["walk"]
	var n := c.P.size()
	var hw := c.hw
	var oneway_road := c.ow
	for i in range(n - 1):
		var j := i + 1
		var u0 := c.cum[i] / 10.0
		var u1 := c.cum[j] / 10.0
		var y0 := c.Y[i]
		var y1 := c.Y[j]
		var nrm := Vector3(-(y1 - y0), c.P[i].distance_to(c.P[j]), 0.0)   # placeholder, se corrige abajo
		var dseg := (c.P[j] - c.P[i]).normalized()
		var slope_n := Vector3(-dseg.x * (y1 - y0) / maxf(c.P[i].distance_to(c.P[j]), 0.1), 1.0, -dseg.y * (y1 - y0) / maxf(c.P[i].distance_to(c.P[j]), 0.1)).normalized()
		nrm = slope_n
		# calzada
		var a := _sp(c, i, -hw)
		var b := _sp(c, i, hw)
		var cc := _sp(c, j, hw)
		var d := _sp(c, j, -hw)
		var v0 := 0.0
		var v1 := hw * 2.0 / 6.4
		_quad(st_r, Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(cc.x, y1, cc.y), Vector3(d.x, y1, d.y), nrm,
			Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0))
		# bordillo y anden a cada lado (se omite cerca de uniones y donde hay separador)
		var near_j := minf(c.jd[i], c.jd[j]) < c.jr[i] + 1.4 or (c.jd[i] < 1.0 or c.jd[j] < 1.0)
		if near_j:
			continue
		for side in [-1, 1]:
			var sg := float(side)
			var n_out := Vector3(c.N[i].x * sg, 0.0, c.N[i].y * sg).normalized()
			var e0 := _sp(c, i, sg * hw)
			var e1 := _sp(c, j, sg * hw)
			var f0 := _sp(c, i, sg * (hw + CURB_W))
			var f1 := _sp(c, j, sg * (hw + CURB_W))
			# cara vertical del bordillo
			_quad(st_c, Vector3(e0.x, y0, e0.y), Vector3(e1.x, y1, e1.y), Vector3(e1.x, y1 + CURB_H, e1.y), Vector3(e0.x, y0 + CURB_H, e0.y), n_out,
				Vector2(u0 * 5.0, 0.0), Vector2(u1 * 5.0, 0.0), Vector2(u1 * 5.0, 0.12), Vector2(u0 * 5.0, 0.12))
			# tapa del bordillo
			_quad(st_c, Vector3(e0.x, y0 + CURB_H, e0.y), Vector3(e1.x, y1 + CURB_H, e1.y), Vector3(f1.x, y1 + CURB_H, f1.y), Vector3(f0.x, y0 + CURB_H, f0.y), Vector3.UP,
				Vector2(u0 * 5.0, 0.0), Vector2(u1 * 5.0, 0.0), Vector2(u1 * 5.0, 0.05), Vector2(u0 * 5.0, 0.05))
			var has_med: bool = (c.med[i] == side and c.med[j] == side)
			if has_med:
				continue
			# anden
			var g0 := _sp(c, i, sg * (hw + CURB_W + SW))
			var g1 := _sp(c, j, sg * (hw + CURB_W + SW))
			var yt0 := y0 + CURB_H
			var yt1 := y1 + CURB_H
			var uu0 := c.cum[i] / 3.0
			var uu1 := c.cum[j] / 3.0
			_quad(st_w, Vector3(f0.x, yt0, f0.y), Vector3(f1.x, yt1, f1.y), Vector3(g1.x, yt1, g1.y), Vector3(g0.x, yt0, g0.y), Vector3.UP,
				Vector2(uu0, 0.0), Vector2(uu1, 0.0), Vector2(uu1, SW / 3.0), Vector2(uu0, SW / 3.0))
			# canto exterior / faldon de contencion del anden hasta el terreno (resuelve bordes en laderas como Pandiaco)
			var gy0 := minf(yt0 - 0.24, Ground.h(g0.x, g0.y) - 0.18)
			var gy1 := minf(yt1 - 0.24, Ground.h(g1.x, g1.y) - 0.18)
			var drop_v := maxf(0.08, maxf(yt0 - gy0, yt1 - gy1) / 3.0)
			_quad(st_c, Vector3(g0.x, yt0, g0.y), Vector3(g1.x, yt1, g1.y), Vector3(g1.x, gy1, g1.y), Vector3(g0.x, gy0, g0.y), n_out,
				Vector2(uu0, 0.0), Vector2(uu1, 0.0), Vector2(uu1, drop_v), Vector2(uu0, drop_v))
	segments_add(c)

func segments_add(_c: Chain) -> void:
	pass

func _path_ribbon(c: Chain) -> void:
	var st: SurfaceTool = _st["path"]
	var hw := maxf(c.hw, 0.8)
	for i in range(c.P.size() - 1):
		var j := i + 1
		var a := _sp(c, i, -hw)
		var b := _sp(c, i, hw)
		var cc := _sp(c, j, hw)
		var d := _sp(c, j, -hw)
		var y0 := c.Y[i] + 0.03
		var y1 := c.Y[j] + 0.03
		_quad(st, Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(cc.x, y1, cc.y), Vector3(d.x, y1, d.y), Vector3.UP,
			Vector2(c.cum[i] / 3.0, 0.0), Vector2(c.cum[i] / 3.0, hw * 2.0 / 3.0), Vector2(c.cum[j] / 3.0, hw * 2.0 / 3.0), Vector2(c.cum[j] / 3.0, 0.0))
		# faldones laterales en senderos sobre pendientes fuertes
		var st_c: SurfaceTool = _st["curb"]
		var ga := Ground.h(a.x, a.y) - 0.12
		var gd := Ground.h(d.x, d.y) - 0.12
		if y0 - ga > 0.22 or y1 - gd > 0.22:
			var n_l := Vector3(-c.N[i].x, 0.0, -c.N[i].y).normalized()
			_quad(st_c, Vector3(a.x, y0, a.y), Vector3(d.x, y1, d.y), Vector3(d.x, minf(y1 - 0.15, gd), d.y), Vector3(a.x, minf(y0 - 0.15, ga), a.y), n_l,
				Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.2), Vector2(0, 0.2))
		var gb := Ground.h(b.x, b.y) - 0.12
		var gc := Ground.h(cc.x, cc.y) - 0.12
		if y0 - gb > 0.22 or y1 - gc > 0.22:
			var n_r := Vector3(c.N[i].x, 0.0, c.N[i].y).normalized()
			_quad(st_c, Vector3(b.x, y0, b.y), Vector3(cc.x, y1, cc.y), Vector3(cc.x, minf(y1 - 0.15, gc), cc.y), Vector3(b.x, minf(y0 - 0.15, gb), b.y), n_r,
				Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.2), Vector2(0, 0.2))

func _junction_disc(j: Dictionary) -> void:
	var st: SurfaceTool = _st["road"]
	var p: Vector2 = j["p"]
	var y: float = float(j["y"]) + 0.004
	var r: float = float(j["r"]) + 0.9
	var sides := 12
	for s in range(sides):
		var a0 := TAU * s / sides
		var a1 := TAU * (s + 1) / sides
		var q0 := p + Vector2(cos(a0), sin(a0)) * r
		var q1 := p + Vector2(cos(a1), sin(a1)) * r
		for q in [p, q0, q1]:
			st.set_normal(Vector3.UP)
			st.set_uv(q / 6.4)
			st.add_vertex(Vector3(q.x, y, q.y))

# ------------------------------------------------------------ separador (Cra 29, Cl 33)
func _medians() -> void:
	var st: SurfaceTool = _st["grass"]
	for c: Chain in chains:
		if not c.ow or c.type in PATH_TYPES:
			continue
		var n := c.P.size()
		var acc := 0.0
		for i in range(n - 1):
			var j := i + 1
			if c.med[i] == 0 or c.med[j] == 0:
				continue
			if c.jd[i] < c.jr[i] + 1.4 or c.jd[j] < c.jr[j] + 1.4:
				continue
			var pi := c.P[i]
			var pj := c.P[j]
			var ui := (c.medq[i] - pi).normalized()
			var uj := (c.medq[j] - pj).normalized()
			var a := pi + ui * (c.hw + CURB_W)
			var b := c.medq[i] - ui * (c.hw + CURB_W)
			var d := pj + uj * (c.hw + CURB_W)
			var e := c.medq[j] - uj * (c.hw + CURB_W)
			if a.distance_to(b) < 0.3 or d.distance_to(e) < 0.3:
				continue
			var ya := c.Y[i] + CURB_H
			var yb := c.medy[i] + CURB_H
			var yd := c.Y[j] + CURB_H
			var ye := c.medy[j] + CURB_H
			_quad(st, Vector3(a.x, ya, a.y), Vector3(b.x, yb, b.y), Vector3(e.x, ye, e.y), Vector3(d.x, yd, d.y), Vector3.UP,
				a / 4.0, b / 4.0, e / 4.0, d / 4.0)
			acc += pi.distance_to(pj)
			if acc > 9.0:
				acc = 0.0
				var mid := (a + b) * 0.5
				var mk := Vector2i(roundi(mid.x / 4.0), roundi(mid.y / 4.0))
				if not _med_seen.has(mk):
					_med_seen[mk] = true
					median_pts.append([mid, (ya + yb) * 0.5])

# ------------------------------------------------------------ pintura vial
func _rect(st: SurfaceTool, c: Vector2, dir: Vector2, half_l: float, half_w: float, y: float) -> void:
	var n := Vector2(-dir.y, dir.x)
	var a := c - dir * half_l + n * half_w
	var b := c - dir * half_l - n * half_w
	var d := c + dir * half_l - n * half_w
	var e := c + dir * half_l + n * half_w
	for q in [a, b, d, a, d, e]:
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(q.x, y, q.y))

func _tri_paint(st: SurfaceTool, p0: Vector2, p1: Vector2, p2: Vector2, y: float) -> void:
	for q in [p0, p1, p2]:
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(q.x, y, q.y))

func _pos_at(c: Chain, s: float) -> Array:
	# punto, direccion, altura a distancia s del inicio
	var n := c.P.size()
	for i in range(n - 1):
		if c.cum[i + 1] >= s:
			var l := c.cum[i + 1] - c.cum[i]
			var t := (s - c.cum[i]) / maxf(l, 0.01)
			var p := c.P[i].lerp(c.P[i + 1], t)
			var d := (c.P[i + 1] - c.P[i]).normalized()
			var y := lerpf(c.Y[i], c.Y[i + 1], t)
			var nn := c.N[i].lerp(c.N[i + 1], t)
			return [p, d, y, nn]
	return [c.P[n - 1], Vector2.RIGHT, c.Y[n - 1], c.N[n - 1]]

func _paint(c: Chain) -> void:
	var st: SurfaceTool = _st["paint"]
	var stx: SurfaceTool = _st["paintx"]
	var total: float = c.cum[c.cum.size() - 1]
	var is_major := c.type in MAJOR
	# linea central discontinua (calzada de 2 carriles) y flechas
	if is_major and c.hw >= 2.8:
		var s := 2.0
		while s < total - 2.0:
			var e := _pos_at(c, s + 1.5)
			var jdv := c.jd[mini(int(s / maxf(total, 1.0) * (c.P.size() - 1)), c.P.size() - 1)]
			if jdv > 9.0:
				var dir: Vector2 = e[1]
				_rect(st, e[0], dir, 1.5, 0.07, float(e[2]) + 0.02)
			s += 7.0
		var sa := 30.0
		while sa < total - 30.0:
			var e := _pos_at(c, sa)
			var dir: Vector2 = e[1]
			var nn: Vector2 = Vector2(-dir.y, dir.x)
			if c.ow:
				for off in [-c.hw * 0.5, c.hw * 0.5]:
					var base: Vector2 = e[0] + nn * off
					var y := float(e[2]) + 0.022
					_rect(st, base - dir * 0.6, dir, 1.0, 0.1, y)
					_tri_paint(st, base + dir * 0.4 + nn * 0.55, base + dir * 0.4 - nn * 0.55, base + dir * 1.6, y)
			sa += 70.0
	# "X" blanca desgastada antes de las uniones (calles residenciales)
	if c.type == "residential" or c.type == "unclassified":
		for ends in [0, 1]:
			var idx := 0 if ends == 0 else c.P.size() - 1
			if not junctions.has(RoadNet.key(c.P[idx])):
				continue
			if (c.id * 7 + ends * 3) % 3 == 0:
				continue
			var dist := minf(total * 0.45, 8.5 + (c.id % 3))
			var s2 := dist if ends == 0 else total - dist
			var e2 := _pos_at(c, s2)
			var ctr: Vector2 = e2[0]
			var dir2: Vector2 = e2[1]
			var nn2 := Vector2(-dir2.y, dir2.x)
			var y2 := float(e2[2]) + 0.02
			var half := minf(c.hw * 0.8, 2.4)
			var d1 := (dir2 + nn2).normalized()
			var d2 := (dir2 - nn2).normalized()
			_rect(stx, ctr, d1, half, 0.11, y2)
			_rect(stx, ctr, d2, half, 0.11, y2)
	# cebras en las uniones de vias principales
	if is_major:
		for i in range(1, c.P.size() - 1):
			if not junctions.has(RoadNet.key(c.P[i])):
				continue
			for sd in [-1, 1]:
				var o := c.P[i + sd]
				var l := c.P[i].distance_to(o)
				if l < 12.0:
					continue
				var dir3 := (o - c.P[i]) / l
				var nn3 := Vector2(-dir3.y, dir3.x)
				var ctr3 := c.P[i] + dir3 * (float((junctions[RoadNet.key(c.P[i])] as Dictionary)["r"]) + 2.4)
				var y3 := lerpf(c.Y[i], c.Y[i + sd], 0.2) + 0.02
				var x := -c.hw + 0.6
				while x < c.hw - 0.4:
					_rect(st, ctr3 + nn3 * x, dir3, 1.4, 0.2, y3)
					x += 0.85

# ------------------------------------------------------------ nombres pintados en el pavimento
func build_labels(parent: Node3D) -> void:
	var seen := {}
	for c: Chain in chains:
		if c.name == "" or c.type in PATH_TYPES:
			continue
		var total: float = c.cum[c.cum.size() - 1]
		if total < 40.0:
			continue
		var abbr := c.name.replace("Calle", "Cl.").replace("Carrera", "Cra.").replace("Avenida", "Av.").replace("Diagonal", "Dg.").replace("Transversal", "Tv.")
		var s := minf(22.0, total * 0.3)
		var step := 85.0
		while s < total - 14.0:
			var e := _pos_at(c, s)
			var jdv := c.jd[clampi(int(s / maxf(total, 1.0) * (c.P.size() - 1)), 0, c.P.size() - 1)]
			if jdv > 14.0:
				var key := abbr + str(snappedf((e[0] as Vector2).x, 30.0)) + str(snappedf((e[0] as Vector2).y, 30.0))
				if not seen.has(key):
					seen[key] = true
					_label(parent, abbr, e, c)
			s += step

func _label(parent: Node3D, text: String, e: Array, c: Chain) -> void:
	var p: Vector2 = e[0]
	var dir: Vector2 = e[1]
	var ya := float(e[2])
	var pl := p + dir * 1.5
	var yb := Ground.h(pl.x, pl.y) if false else ya
	var fwd := Vector3(dir.x, 0.0, dir.y)
	var nrm := Vector3.UP
	var ahead := _pos_at(c, minf(c.cum[c.cum.size() - 1], c.cum[0] + 1.0))
	var f3 := Vector3(dir.x, 0.0, dir.y)
	var e2 := _pos_at(c, 0.0)
	f3 = fwd
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = 96
	lb.pixel_size = 0.0155
	lb.modulate = Color(0.80, 0.80, 0.76, 0.82)
	lb.outline_size = 0
	lb.shaded = false
	lb.double_sided = true
	lb.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	lb.layers = 2
	var x_axis := fwd.normalized()
	var z_axis := nrm
	var y_axis := z_axis.cross(x_axis).normalized()
	lb.transform = Transform3D(Basis(x_axis, y_axis, z_axis), Vector3(p.x, ya + 0.045, p.y))
	var off := 0.0
	if c.ow:
		off = c.hw * 0.5
		var nn: Vector2 = e[3]
		lb.position += Vector3(nn.x * off, 0.0, nn.y * off)
	parent.add_child(lb)
