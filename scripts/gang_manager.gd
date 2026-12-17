class_name GangManager
extends Node
## Reparte las pandillas por TODOS los barrios (al menos una por barrio, hasta tres en los grandes)
## usando los peatones/modelos que ya estan en el proyecto, y las mantiene (solo se simulan las que
## estan cerca del jugador para no gastar rendimiento).
##   Sitios: esquinas, cuadras, canchas y parques; siempre en anden/zonas libres (nunca dentro de casas).
##   Cada pandilla: nombre, color, distintivo (bandana/gorra/gorro/panoleta), marca pintada en el piso.

const ACTIVE_R := 165.0
const MIN_SEP_SAME := 55.0
const MIN_SEP_ANY := 38.0
const MAX_R := 330.0
const NAMES := ["Los Zorros", "Los Cuyes", "Los Halcones", "Los Carnavaleros", "Los Galeras", "Los Duendes", "Los Chivos",
	"Los Lobos", "Los Tigres", "Los Frailejones", "Los Barnices", "Los Mochileros", "Los Atriceños", "Los Morasurco",
	"Los Pumas", "Los Cóndores", "Los Osos", "Los Venados", "Los Búhos", "Los Tucanes", "Los Chaparros", "Los Diablitos",
	"Los Guaneros", "Los Azules", "Los Cafeteros", "Los Truenos"]
const COLORS := [
	[Color(0.86, 0.12, 0.12), Color(1, 1, 1)], [Color(0.12, 0.33, 0.86), Color(0.98, 0.85, 0.15)],
	[Color(0.97, 0.80, 0.10), Color(0.08, 0.08, 0.1)], [Color(0.10, 0.62, 0.28), Color(1, 1, 1)],
	[Color(0.95, 0.50, 0.08), Color(0.08, 0.08, 0.1)], [Color(0.52, 0.20, 0.72), Color(1, 1, 1)],
	[Color(0.10, 0.10, 0.12), Color(0.86, 0.12, 0.12)], [Color(0.08, 0.62, 0.66), Color(1, 1, 1)]]
const MODELS := ["ped_p4", "ped_p5", "ped_p6", "ped_p7", "ped_p8", "ped_p9", "ped_p10", "ped_p11"]
const LEADERS := ["ped_p7", "ped_p9", "ped_p10", "ped_p11", "ped_p6"]
const RUNWAY_A := Vector2(922.0, -1720.0)
const RUNWAY_B := Vector2(827.0, -1372.0)

var w: Node
var gangs: Array = []
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _taken: Array = []
var _color_i := 0

func setup(world: Node) -> void:
	w = world
	_rng.seed = 91827
	_color_i = _rng.randi() % COLORS.size()
	build()

var _bgrid: Dictionary = {}

func _index_barrios(bpos: Array) -> void:
	_bgrid.clear()
	for i in bpos.size():
		var p: Vector2 = bpos[i]
		var ck := Vector2i(floori(p.x / 250.0), floori(p.y / 250.0))
		if not _bgrid.has(ck):
			_bgrid[ck] = []
		(_bgrid[ck] as Array).append(i)

func _nearest(pts: Array, p: Vector2) -> int:
	if not _bgrid.is_empty():
		var ck := Vector2i(floori(p.x / 250.0), floori(p.y / 250.0))
		var bi := -1
		var bd := INF
		for dx in range(-2, 3):
			for dy in range(-2, 3):
				var cell := Vector2i(ck.x + dx, ck.y + dy)
				if not _bgrid.has(cell):
					continue
				for i in _bgrid[cell]:
					var d: float = p.distance_squared_to(pts[i])
					if d < bd:
						bd = d
						bi = i
		if bi >= 0:
			return bi
	var bi2 := 0
	var bd2 := INF
	for i in pts.size():
		var d: float = p.distance_squared_to(pts[i])
		if d < bd2:
			bd2 = d
			bi2 = i
	return bi2

func _ok_spot(c: Vector2, bi_same: Array) -> bool:
	for q in _taken:
		var d: float = c.distance_to(q[0])
		if d < MIN_SEP_ANY or (d < MIN_SEP_SAME and q[1] == bi_same[0]):
			return false
	var ru := RUNWAY_B - RUNWAY_A
	var rl := ru.length()
	var ru_n := ru / rl
	var seg_end := RUNWAY_A + ru_n * 760.0
	if Geometry2D.get_closest_point_to_segment(c, RUNWAY_A, seg_end).distance_to(c) < 24.0:
		return false
	if w.stations.size() > 0:
		var s0: Dictionary = w.stations[0]
		if c.distance_to(Vector2(float(s0["x"]), float(s0["z"]))) < 35.0:
			return false
	var car_p := Vector2(w.car.position.x, w.car.position.z)
	return c.distance_to(car_p) > 20.0

func _cluster_ok(c: Vector2, city: CityBuilder) -> bool:
	if city.point_in_building(c):
		return false
	for i in 8:
		var a := TAU * float(i) / 8.0
		if city.point_in_building(c + Vector2(cos(a), sin(a)) * 2.2):
			return false
	return true

func build() -> void:
	var net: RoadNet = w.net_walk
	var city: CityBuilder = w.city
	var barrios: Array = w.data["barrios"]
	var bpos: Array = []
	for b in barrios:
		bpos.append(Vector2(b["p"][0], b["p"][1]))
	_index_barrios(bpos)
	var lists: Array = []
	var area_lists: Array = []
	for i in barrios.size():
		lists.append([])
		area_lists.append([])
	for k in net.nodes:
		var p: Vector2 = net.pos(k)
		var bi := _nearest(bpos, p)
		if p.distance_to(bpos[bi]) <= MAX_R:
			lists[bi].append(k)
	for a in w.data["areas"]:
		if a["kind"] != "pitch" and a["kind"] != "park":
			continue
		var poly := PackedVector2Array()
		var c := Vector2.ZERO
		for q in a["pts"]:
			var v := Vector2(q[0], q[1])
			poly.append(v)
			c += v
		if poly.size() < 3:
			continue
		c /= float(poly.size())
		if Geometry2D.is_point_in_polygon(c, poly):
			area_lists[_nearest(bpos, c)].append({"c": c, "kind": "cancha" if a["kind"] == "pitch" else "parque"})
	var counter := 0
	var large_map := barrios.size() > 60
	var barrio_order: Array = []
	for bi in barrios.size():
		barrio_order.append(bi)
	if OS.has_feature("android") and barrio_order.size() > 64:
		var spawn_p := Vector2(w.car.position.x, w.car.position.z)
		barrio_order.sort_custom(func(a: int, b: int) -> bool:
			return bpos[a].distance_squared_to(spawn_p) < bpos[b].distance_squared_to(spawn_p)
		)
		barrio_order.resize(64)
	for bi in barrio_order:
		var nl: Array = lists[bi]
		if nl.is_empty():
			if large_map:
				continue                                   # en mapa de 48 km2 omitir sectores perifericos sin vias
			var best: Array = []
			for k in net.nodes:
				best.append([net.pos(k).distance_squared_to(bpos[bi]), k])
			best.sort_custom(func(a, b): return a[0] < b[0])
			for j in mini(40, best.size()):
				nl.append(best[j][1])
		var want := 1 if large_map else clampi(roundi(sqrt(float(nl.size())) / 6.5), 1, 3)
		var made := 0
		var al: Array = area_lists[bi]
		if not al.is_empty() and _rng.randf() < 0.7:
			var ar: Dictionary = al[_rng.randi() % al.size()]
			var c2: Vector2 = ar["c"]
			if _ok_spot(c2, [bi]) and _cluster_ok(c2, city):
				_make_gang(bi, barrios[bi]["name"], c2, bpos[bi] - c2, ar["kind"], Vector2i(0, 0), nl, counter)
				counter += 1
				made += 1
		var tries := 0
		while made < want and tries < 120:
			tries += 1
			var k: Vector2i = nl[_rng.randi() % nl.size()]
			var nb: Array = net.nodes[k]["n"]
			var acc := 0.9 if nb.size() >= 3 else (0.5 if nb.size() == 2 else 0.8)
			if _rng.randf() > acc:
				continue
			var p: Vector2 = net.pos(k)
			var d := Vector2(1, 0)
			var hw := 3.0
			if nb.size() > 0:
				var q: Vector2i = nb[_rng.randi() % nb.size()]
				d = (net.pos(q) - p).normalized()
				hw = net.hw_of(k, q)
			var right := Vector2(-d.y, d.x)
			var off := hw + 1.5 if hw >= 0.0 else 0.0
			var sgn := 1.0 if _rng.randf() < 0.5 else -1.0
			for s in [sgn, -sgn]:
				var c3: Vector2 = p + right * off * s
				if _ok_spot(c3, [bi]) and _cluster_ok(c3, city):
					_make_gang(bi, barrios[bi]["name"], c3, p - c3, "esquina" if nb.size() >= 3 else "cuadra", k, nl, counter)
					counter += 1
					made += 1
					break
	for g in gangs:
		(g as Gang).set_active(false)
	print("[pandillas] %d pandillas / %d integrantes en %d barrios" % [gangs.size(), _count_members(), barrios.size()])

func _count_members() -> int:
	var n := 0
	for g in gangs:
		n += (g as Gang).members.size()
	return n

func _make_gang(bi: int, barrio: String, c: Vector2, to_road: Vector2, kind: String, node_k: Vector2i, nl: Array, idx: int) -> void:
	var net: RoadNet = w.net_walk
	var density := nl.size()
	var g := Gang.new()
	g.rng.seed = 5000 + idx * 17
	g.net = net
	g.city = w.city
	g.barrio = barrio
	g.kind = kind
	g.gang_name = NAMES[(idx * 7 + bi) % NAMES.size()]
	var col: Array = COLORS[_color_i % COLORS.size()]
	_color_i += 1 + (idx % 2)
	g.color = col[0]
	g.accent = col[1]
	g.style = _rng.randi() % 4
	g.center2 = c
	g.home = Vector3(c.x, Ground.h(c.x, c.y) + 0.14, c.y)
	g.road_dir = to_road.normalized() if to_road.length() > 0.1 else Vector2(0, 1)
	if node_k == Vector2i(0, 0):                              # cancha/parque: usa el nodo de calle mas cercano para patrullar
		var bd := INF
		var cand: Array = nl if not nl.is_empty() else net.nodes.keys()
		for k in cand:
			var d := net.pos(k).distance_squared_to(c)
			if d < bd:
				bd = d
				node_k = k
	g.node_key = node_k
	var small := density < 40
	var n := 4
	match kind:
		"cancha": n = _rng.randi_range(5, 7)
		"parque": n = _rng.randi_range(4, 6)
		"esquina": n = _rng.randi_range(4, 6)
		_: n = _rng.randi_range(3, 5)
	if small:
		n = mini(n, 4)
	# modelos: el jefe es uno de los mas "duros"; el resto, todos distintos entre si
	var pool: Array = MODELS.duplicate()
	var lead: String = LEADERS[_rng.randi() % LEADERS.size()]
	pool.erase(lead)
	for i in range(pool.size() - 1, 0, -1):
		var j := _rng.randi() % (i + 1)
		var tmp = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	var ring_r := 1.15 + 0.13 * float(n)
	var road_ang := atan2(g.road_dir.y, g.road_dir.x)
	for i in n:
		var mid: String = lead if i == 0 else pool[(i - 1) % pool.size()]
		var role := "member"
		if i == 0:
			role = "leader"
		elif i == 1:
			role = "lookout"
		elif i <= (1 if n < 5 else 2) + 1 and n >= 4:
			role = "wanderer"
		var pos2 := c
		var face := Vector2.ZERO
		if i == 0:
			pos2 = c + Vector2(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.3, 0.3))
			face = g.road_dir.rotated(_rng.randf_range(-0.8, 0.8))
		else:
			var a := road_ang if role == "lookout" else (TAU * float(i) / float(n) + _rng.randf_range(-0.25, 0.25))
			var r := ring_r + _rng.randf_range(-0.25, 0.25)
			pos2 = c + Vector2(cos(a), sin(a)) * r
			if not g.is_free(pos2):
				pos2 = c + Vector2(cos(a), sin(a)) * 0.9
				if not g.is_free(pos2):
					pos2 = c + Vector2(_rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.5, 0.5))
			face = g.road_dir if role == "lookout" else (c - pos2).rotated(_rng.randf_range(-0.5, 0.5))
		var yaw := atan2(-face.x, -face.y)
		var m := GangMember.new()
		add_child(m)
		m.setup_gang(g, role, mid, Vector3(pos2.x, Ground.h(pos2.x, pos2.y) + 0.14, pos2.y), yaw, 9000 + idx * 31 + i, w.focus_node, net)
		m.wear = mid != "ped_p6" and (role == "leader" or _rng.randf() < 0.8)
		g.members.append(m)
	# marca de la pandilla pintada en el anden
	var tag := Label3D.new()
	tag.text = g.gang_name.to_upper()
	tag.font_size = 90
	tag.pixel_size = 0.0045
	tag.modulate = Color(g.color.r, g.color.g, g.color.b, 0.82)
	tag.outline_size = 0
	tag.shaded = false
	tag.double_sided = true
	tag.rotation = Vector3(-PI * 0.5, atan2(-g.road_dir.x, -g.road_dir.y) + PI * 0.5, 0.0)
	tag.position = Vector3(c.x, Ground.h(c.x, c.y) + 0.2, c.y)
	tag.visibility_range_end = 48.0
	add_child(tag)
	_taken.append([c, bi])
	gangs.append(g)

func _process(delta: float) -> void:
	_t += delta
	if _t < 0.25 or w == null or w.player == null:
		return
	var dt := _t
	_t = 0.0
	var f: Vector3 = w.actor().global_position
	var f2 := Vector2(f.x, f.z)
	var on_foot: bool = not w.in_veh() and not w.player.dead
	var act_r2 := ACTIVE_R * ACTIVE_R
	for g in gangs:
		var gg := g as Gang
		var near := f2.distance_squared_to(gg.center2) < act_r2
		if near != gg.active:
			gg.set_active(near)
		if near:
			gg.tick(dt, w.player.global_position, on_foot)
