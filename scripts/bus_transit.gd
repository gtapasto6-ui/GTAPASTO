class_name BusTransit
extends Node3D
## Transporte publico urbano simulado de GTA PASTO (Ruta Troncal T1).
## NOTA DE FIDELIDAD: Los horarios, ocupacion y codigo "Ruta T1" son simulacion ficticia del juego
## operando sobre corredores viales REALES de Pasto (OpenStreetMap / RoadNet):
##   Terminal de Transportes <-> Hospital Civil (Cra 24) <-> Plaza de Narino (Centro) <-> Pandiaco <-> Universidad de Narino (Torobajo).

const STOP_WAIT := 6.0
const BUS_SPEED := 9.2
const CAPACITY := 36

const STOPS := [
	{"name": "Terminal de Transportes", "pos": Vector2(1302.5, 1651.1)},
	{"name": "Hospital Civil (Cra 24)", "pos": Vector2(1234.2, -606.5)},
	{"name": "Centro / Plaza de Nariño", "pos": Vector2(-34.5, -17.1)},
	{"name": "Pandiaco", "pos": Vector2(-1156.0, -1204.0)},
	{"name": "Universidad de Nariño — Torobajo", "pos": Vector2(-1198.6, -1887.8)},
]

var w: Node
var buses: Array = []          # Array[Dictionary]
var total_boarded := 0
var total_alighted := 0
var stops_completed := 0
var _route_pts := PackedVector2Array()
var _stop_markers: Array = []   # Array[{"idx": int, "stop": int}]
var _rng := RandomNumberGenerator.new()

func setup(world_node: Node) -> void:
	w = world_node
	_rng.seed = 2027
	_build_route()
	if _route_pts.size() < 4:
		return
	# Crear 3 buses troncales distribuidos a lo largo del corredor real
	var count := 3
	for k in count:
		var start_idx := int(float(k) * float(_route_pts.size()) / float(count)) % _route_pts.size()
		_spawn_bus(k + 1, start_idx)

func _build_route() -> void:
	_route_pts = PackedVector2Array()
	_stop_markers.clear()
	if w == null or w.gps == null:
		return
	var g: Dictionary = w.gps._graph("veh")
	var astar: AStar2D = g["a"]
	var n: int = int(g["n"])
	if n == 0:
		return
	# Recorrido ida y vuelta Terminal -> Hospital -> Centro -> Pandiaco -> Udenar -> Pandiaco -> Centro -> Terminal
	var seq := [0, 1, 2, 3, 4, 3, 2, 1, 0]
	for si in range(seq.size() - 1):
		var p_a: Vector2 = STOPS[seq[si]]["pos"]
		var p_b: Vector2 = STOPS[seq[si + 1]]["pos"]
		var id_a := astar.get_closest_point(p_a)
		var id_b := astar.get_closest_point(p_b)
		if id_a < 0 or id_b < 0:
			continue
		var seg := astar.get_point_path(id_a, id_b)
		if seg.size() < 2:
			continue
		_stop_markers.append({"idx": _route_pts.size(), "stop": seq[si]})
		for j in range(seg.size() - 1):
			_route_pts.append(seg[j])
	if not _route_pts.is_empty():
		_stop_markers.append({"idx": _route_pts.size() - 1, "stop": seq[seq.size() - 1]})

func _spawn_bus(bus_num: int, start_idx: int) -> void:
	var root := Node3D.new()
	root.name = "BusTroncal_%d" % bus_num
	add_child(root)
	# Carroceria de bus urbano pastuso (azul institucional + techo blanco) con sombra de contacto
	var parts := CarModel.build_bus(root, Color(0.14, 0.38, 0.72))
	CarModel.add_contact_shadow(root, Vector2(1.3, 1.85))
	for g in root.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		gi.visibility_range_end = 180.0
		if GraphicsProfiles.level <= 1:
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Letrero luminoso de ruta y ocupacion
	var lbl := Label3D.new()
	lbl.font_size = 40
	lbl.outline_size = 8
	lbl.pixel_size = 0.0065
	lbl.modulate = Color(1.0, 0.92, 0.32)
	lbl.outline_modulate = Color(0.06, 0.08, 0.14)
	lbl.position = Vector3(0.0, 3.15, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.visibility_range_end = 90.0
	root.add_child(lbl)
	# Figura visible de pasajero abordando/bajando en paradero (solo visible en parada)
	var pax_fig := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.45, 1.55, 0.35)
	pax_fig.mesh = bm
	pax_fig.material_override = Tex.flat(Color(0.86, 0.42, 0.24), 0.8)
	pax_fig.position = Vector3(2.1, 0.85, -1.6)
	pax_fig.visible = false
	pax_fig.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pax_fig)

	var p0: Vector2 = _route_pts[start_idx]
	root.position = Vector3(p0.x, Ground.h(p0.x, p0.y), p0.y)
	var pax := _rng.randi_range(6, 22)
	var rec := {
		"id": bus_num, "node": root, "lbl": lbl, "pax_fig": pax_fig,
		"rolls": parts.get("roll", []),
		"idx": start_idx, "speed": 0.0, "yaw": 0.0, "wait_t": 0.0,
		"red_t": 0.0, "passengers": pax, "stop_name": "En ruta",
	}
	_update_label(rec)
	buses.append(rec)

func _update_label(b: Dictionary) -> void:
	var lbl: Label3D = b["lbl"]
	if lbl != null:
		lbl.text = "RUTA T1 (%s)\n%d/%d pax" % [String(b["stop_name"]), int(b["passengers"]), CAPACITY]

func _is_stop_index(idx: int) -> int:
	for m in _stop_markers:
		if abs(idx - int(m["idx"])) <= 1:
			return int(m["stop"])
	return -1

func _physics_process(delta: float) -> void:
	if _route_pts.size() < 4 or buses.is_empty():
		return
	var focus_p := Vector3.ZERO
	if w != null and w.focus_node != null:
		focus_p = (w.focus_node as Node3D).global_position
	for b in buses:
		var node: Node3D = b["node"]
		var pax_fig: MeshInstance3D = b["pax_fig"]
		var dist_f := node.global_position.distance_to(focus_p)
		node.visible = dist_f < 320.0

		if float(b["wait_t"]) > 0.0:
			b["wait_t"] = float(b["wait_t"]) - delta
			b["speed"] = move_toward(float(b["speed"]), 0.0, 12.0 * delta)
			pax_fig.visible = node.visible
			if float(b["wait_t"]) <= 0.0:
				pax_fig.visible = false
				b["stop_name"] = "Terminal ↔ Centro ↔ Udenar"
				_update_label(b)
			continue

		var idx: int = int(b["idx"])
		var nxt_idx := (idx + 1) % _route_pts.size()
		var cur_p := Vector2(node.position.x, node.position.z)
		var tgt_p: Vector2 = _route_pts[nxt_idx]
		var to := tgt_p - cur_p
		var d := to.length()
		if d < 2.8:
			b["idx"] = nxt_idx
			var s_idx := _is_stop_index(nxt_idx)
			if s_idx >= 0:
				b["wait_t"] = STOP_WAIT
				b["stop_name"] = "Parada: " + String(STOPS[s_idx]["name"])
				var off := _rng.randi_range(0, mini(6, int(b["passengers"])))
				var on := _rng.randi_range(1, mini(8, CAPACITY - (int(b["passengers"]) - off)))
				b["passengers"] = clampi(int(b["passengers"]) - off + on, 0, CAPACITY)
				total_alighted += off
				total_boarded += on
				stops_completed += 1
				_update_label(b)
			continue

		var dir := to / maxf(d, 0.01)
		var want_yaw := atan2(-dir.x, -dir.y)
		b["yaw"] = lerp_angle(float(b["yaw"]), want_yaw, clampf(4.0 * delta, 0.0, 1.0))
		var fwd2 := Vector2(-sin(float(b["yaw"])), -cos(float(b["yaw"])))
		var tgt_spd := BUS_SPEED
		if TrafficLights.instance != null and TrafficLights.instance.should_stop_vehicle(cur_p, fwd2) and float(b["red_t"]) < 20.0:
			tgt_spd = 0.0
			b["red_t"] = float(b["red_t"]) + delta
		else:
			b["red_t"] = maxf(float(b["red_t"]) - delta * 2.0, 0.0)
		b["speed"] = move_toward(float(b["speed"]), tgt_spd, (14.0 if tgt_spd < float(b["speed"]) else 5.0) * delta)
		var np := cur_p + fwd2 * float(b["speed"]) * delta
		node.position = Vector3(np.x, Ground.h(np.x, np.y), np.y)
		node.rotation = Vector3(0.0, float(b["yaw"]), 0.0)
		if node.visible:
			for rl in b["rolls"]:
				(rl as Node3D).rotation.x -= float(b["speed"]) * delta / 0.44
