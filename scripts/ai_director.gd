class_name AIDirector
extends Node
## Director de Inteligencia Artificial urbana para Pasto.
## Coordina rutinas horarias (manana laboral, mediodia comercial, tarde vecinal, noche tranquila)
## y adaptacion dinamica al clima (lluvia acelera peatones y modera el trafico sobre pavimento mojado).

var w: Node
var routine_name := "Mañana en Pasto"
var ped_speed_mult := 1.0
var traffic_speed_mult := 1.0
var desired_ped_cap := 30
var tier_counts := {"near": 0, "mid": 0, "far": 0}
var _tick_t := 0.0
var _prune_t := 15.0
var _ped_base_speeds: Dictionary = {}      # int (instance_id) -> float
var _traffic_base_speeds: Dictionary = {}  # int (instance_id) -> float

static func tier_for_distance(dist: float) -> int:
	if dist < 65.0:
		return 0   # Cerca: percepcion completa (semaforos, dialogo, reacciones)
	if dist < 140.0:
		return 1   # Media distancia: rutina de caminata
	return 2       # Lejos: abstraccion por sector

func compute_density_cap(barrio: String, hour: float) -> int:
	var b_up := barrio.to_upper()
	var is_center := b_up.contains("CENTRO") or b_up.contains("SANTIAGO") or b_up.contains("SAN ANDRES") or b_up.contains("UNIVERSITARIO")
	var base := 36 if is_center else 22
	if hour >= 10.0 and hour < 18.0:
		return base
	if hour >= 6.0 and hour < 10.0:
		return int(round(float(base) * 0.85))
	if hour >= 18.0 and hour < 21.5:
		return int(round(float(base) * 0.65))
	return maxi(10, int(round(float(base) * 0.35)))

func setup(world: Node) -> void:
	w = world

func _process(delta: float) -> void:
	if w == null or not w.listo:
		return
	_prune_t -= delta
	if _prune_t <= 0.0:
		_prune_t = 15.0
		_prune_dead_ids()
	_tick_t -= delta
	if _tick_t > 0.0:
		return
	_tick_t = 1.5
	_evaluate_city_state()
	_apply_to_agents()

func _prune_dead_ids() -> void:
	for id in _ped_base_speeds.keys():
		if not is_instance_id_valid(int(id)):
			_ped_base_speeds.erase(id)
	for id in _traffic_base_speeds.keys():
		if not is_instance_id_valid(int(id)):
			_traffic_base_speeds.erase(id)

func _evaluate_city_state() -> void:
	var h: float = w.daynight.hour if w.daynight != null else 10.0
	var rain: float = w.weather.rain if w.weather != null else 0.0
	var fog: float = w.weather.fog if w.weather != null else 0.0

	if h >= 6.0 and h < 9.5:
		routine_name = "Hora pico matutina"
		ped_speed_mult = 1.12
		traffic_speed_mult = 0.92
	elif h >= 9.5 and h < 14.0:
		routine_name = "Actividad comercial"
		ped_speed_mult = 1.0
		traffic_speed_mult = 1.0
	elif h >= 14.0 and h < 19.0:
		routine_name = "Tarde de barrio"
		ped_speed_mult = 0.96
		traffic_speed_mult = 0.95
	else:
		routine_name = "Noche andina"
		ped_speed_mult = 0.88
		traffic_speed_mult = 1.08

	# Adaptacion climatica real (Pasto llueve con frecuencia y se forma neblina)
	if rain > 0.25:
		ped_speed_mult *= lerpf(1.0, 1.35, rain)       # la gente camina mas rapido bajo la lluvia
		traffic_speed_mult *= lerpf(1.0, 0.72, rain)   # el trafico modera velocidad en pavimento mojado
	if fog > 0.005:
		traffic_speed_mult *= 0.82

	var cur_barrio := "CENTRO"
	if w.sectors != null and String(w.sectors.current_barrio) != "":
		cur_barrio = String(w.sectors.current_barrio)
	desired_ped_cap = compute_density_cap(cur_barrio, h)
	Pedestrian.dynamic_max_active = desired_ped_cap

func _apply_to_agents() -> void:
	var focus_p := Vector3.ZERO
	if w.focus_node != null:
		focus_p = (w.focus_node as Node3D).global_position
	var c_near := 0
	var c_mid := 0
	var c_far := 0
	for p in w.peds:
		if not is_instance_valid(p):
			continue
		var ped := p as Pedestrian
		if ped == null or ped is GangMember:
			continue
		var tier := tier_for_distance(ped.global_position.distance_to(focus_p))
		if tier == 0:
			c_near += 1
		elif tier == 1:
			c_mid += 1
		else:
			c_far += 1
		if tier < 2:
			var id := ped.get_instance_id()
			if not _ped_base_speeds.has(id):
				_ped_base_speeds[id] = ped.speed
			ped.speed = clampf(float(_ped_base_speeds[id]) * ped_speed_mult, 0.9, 2.8)
	tier_counts = {"near": c_near, "mid": c_mid, "far": c_far}

	for t in w.traffic:
		if not is_instance_valid(t):
			continue
		var tr := t as Traffic
		var id := tr.get_instance_id()
		if not _traffic_base_speeds.has(id):
			_traffic_base_speeds[id] = tr.max_speed
		tr.max_speed = clampf(float(_traffic_base_speeds[id]) * traffic_speed_mult, 4.0, 12.0)
