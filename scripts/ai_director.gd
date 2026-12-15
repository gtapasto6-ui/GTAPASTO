class_name AIDirector
extends Node
## Director de Inteligencia Artificial urbana para Pasto.
## Coordina rutinas horarias (manana laboral, mediodia comercial, tarde vecinal, noche tranquila)
## y adaptacion dinamica al clima (lluvia acelera peatones y modera el trafico sobre pavimento mojado).

var w: Node
var routine_name := "Mañana en Pasto"
var ped_speed_mult := 1.0
var traffic_speed_mult := 1.0
var _tick_t := 0.0
var _prune_t := 15.0
var _ped_base_speeds: Dictionary = {}      # int (instance_id) -> float
var _traffic_base_speeds: Dictionary = {}  # int (instance_id) -> float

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

func _apply_to_agents() -> void:
	for p in Pedestrian.active:
		if not is_instance_valid(p):
			continue
		var ped := p as Pedestrian
		if ped == null or ped is GangMember:
			continue
		var id := ped.get_instance_id()
		if not _ped_base_speeds.has(id):
			_ped_base_speeds[id] = ped.speed
		ped.speed = clampf(float(_ped_base_speeds[id]) * ped_speed_mult, 0.9, 2.8)

	for t in w.traffic:
		if not is_instance_valid(t):
			continue
		var tr := t as Traffic
		var id := tr.get_instance_id()
		if not _traffic_base_speeds.has(id):
			_traffic_base_speeds[id] = tr.max_speed
		tr.max_speed = clampf(float(_traffic_base_speeds[id]) * traffic_speed_mult, 4.0, 12.0)
