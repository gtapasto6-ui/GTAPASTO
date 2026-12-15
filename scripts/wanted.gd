class_name Wanted
extends Node
## Nivel de busqueda (estrellas) estilo GTA.
##  - Los delitos que ve la policia (o un testigo) suben el "calor": golpear gente, noquear, atropellar,
##    chocar carros, pegarle a un policia o dispararle a un carro patrulla.
##  - 1 estrella: los policias a pie que te ven te persiguen y te quieren detener.
##  - 2+ estrellas: llegan patrullas desde lejos (hasta 4) y, desde 3, los policias disparan.
##  - Si te pierden de vista, las estrellas parpadean y se apagan solas. Si te alcanzan quietos: ARRESTADO.
## Ajustes: constantes de abajo.

static var inst: Wanted

signal changed(level: int, seen: bool)

const HEAT_AT := [8.0, 28.0, 50.0, 72.0, 92.0]     # calor para llegar a 1, 2, 3, 4, 5 estrellas
const SEE_FOOT := 36.0           # a esta distancia un policia a pie te ve
const SEE_CAR := 70.0            # una patrulla te ve desde aqui
const ARREST_TIME := 2.4         # segundos pegado a ti para detenerte
const COOL_BASE := 12.0          # segundos sin que te vean antes de que baje el calor
const COOL_RATE := 7.0           # calor por segundo que baja una vez perdido
const CARS_BY_LEVEL := [0, 0, 1, 2, 3, 4]
const CRIME_HEAT := {"punch": 4.0, "ko": 9.0, "run_over": 13.0, "hit_cop": 24.0, "crash": 3.5, "hit_patrol": 14.0,
	"shoot_cop": 30.0, "cop_run_over": 26.0, "wreck": 10.0}

var w: Node
var level := 0
var heat := 0.0
var seen := false
var search_t := 0.0
var arrest := 0.0
var cars: Array = []
var rng := RandomNumberGenerator.new()
var _graph := AStar2D.new()
var _ids: Dictionary = {}
var _spawn_cd := 2.0
var _idle_t := 0.0
var _recent: Dictionary = {}       # delito -> segundos desde el ultimo (evita sumar 60 veces por un mismo golpe)
var _arrested := false

func setup(world: Node) -> void:
	w = world
	inst = self
	rng.seed = 9091
	_build_graph()

func _exit_tree() -> void:
	if inst == self:
		inst = null

# ---------------------------------------------------------------- grafo de calles para las patrullas
func _build_graph() -> void:
	var net: RoadNet = w.net_veh
	var i := 0
	for k in net.nodes:
		_ids[k] = i
		_graph.add_point(i, net.pos(k))
		i += 1
	for k in net.nodes:
		for n in net.nodes[k]["n"]:
			if _ids.has(n) and not _graph.are_points_connected(_ids[k], _ids[n]):
				_graph.connect_points(_ids[k], _ids[n])

func path(from: Vector2, to: Vector2) -> PackedVector2Array:
	if _graph.get_point_count() == 0:
		return PackedVector2Array()
	return _graph.get_point_path(_graph.get_closest_point(from), _graph.get_closest_point(to))

func nearest_node(p: Vector2) -> Vector2:
	return _graph.get_point_position(_graph.get_closest_point(p))

# ---------------------------------------------------------------- delitos
## Un delito del jugador en `pos`. victim = peaton golpeado (para saber si era policia o pandillero).
static func report(kind: String, pos: Vector3, victim: Node = null) -> void:
	if inst != null:
		inst._report(kind, pos, victim)

func _report(kind: String, pos: Vector3, victim: Node) -> void:
	if _arrested:
		return
	var cop_victim := victim is Pedestrian and (victim as Pedestrian).is_cop()
	var gang_victim := victim is GangMember
	var witnessed := cop_victim
	if not witnessed:
		for p in Pedestrian.active:
			var ped := p as Pedestrian
			if ped == null or ped == victim or ped._model == null or ped._mode == 5:
				continue
			var d := ped.global_position.distance_to(pos)
			if ped.is_cop() and d < SEE_FOOT * 1.8:
				witnessed = true
				break
			if not gang_victim and not (ped is GangMember) and d < 22.0:
				witnessed = true
		if not witnessed:
			for c in cars:
				if is_instance_valid(c) and (c as Node3D).global_position.distance_to(pos) < SEE_CAR:
					witnessed = true
					break
	if not witnessed:
		return
	if _recent.get(kind, 99.0) < 0.6 and kind in ["punch", "crash"]:
		return
	_recent[kind] = 0.0
	var add: float = CRIME_HEAT.get(kind, 4.0)
	var floor_heat := 0.0
	if cop_victim:
		floor_heat = HEAT_AT[1]            # pegarle a un policia: minimo 2 estrellas
	if w != null and w.reputation != null:
		var barrio: String = w.sectors.current_barrio if w.sectors != null else ""
		w.reputation.record_crime(barrio, add * 0.5)
	add_heat(add, floor_heat)

func add_heat(v: float, at_least := 0.0) -> void:
	var was := level
	heat = clampf(maxf(heat + v, at_least), 0.0, 100.0)
	search_t = 0.0
	_recompute()
	if level > was and was == 0:
		w._show_toast("¡La policía te está buscando!")

func _recompute() -> void:
	var l := 0
	for i in HEAT_AT.size():
		if heat >= float(HEAT_AT[i]):
			l = i + 1
	if l != level:
		var prev := level
		level = l
		changed.emit(level, seen)
		if level == 0 and prev > 0:
			w._show_toast("Perdiste a la policía.  Ya no te buscan.")

func clear() -> void:
	heat = 0.0
	arrest = 0.0
	search_t = 0.0
	seen = false
	_recompute()
	for c in cars:
		if is_instance_valid(c):
			(c as PoliceCar).stand_down()
	cars.clear()
	for p in Pedestrian.active:
		var ped := p as Pedestrian
		if ped != null and ped._mode == 6:
			ped._calm()

# ---------------------------------------------------------------- bucle
func _process(delta: float) -> void:
	if w == null or w.player == null:
		return
	for k in _recent:
		_recent[k] += delta
	var me: Node3D = w.actor()
	var mp := me.global_position
	seen = false
	if level > 0:
		for p in Pedestrian.active:
			var ped := p as Pedestrian
			if ped != null and ped._model != null and ped.is_cop() and ped._mode != 5 and ped.global_position.distance_to(mp) < SEE_FOOT:
				seen = true
				break
		if not seen:
			for c in cars:
				if is_instance_valid(c) and (c as Node3D).global_position.distance_to(mp) < SEE_CAR:
					seen = true
					break
	if level > 0:
		if seen:
			search_t = 0.0
		else:
			search_t += delta
			if search_t > COOL_BASE + level * 4.0:
				heat = maxf(heat - COOL_RATE * delta, 0.0)
				_recompute()
	_arrest_tick(delta, me)
	_cars_tick(delta, mp)

func _arrest_tick(delta: float, me: Node3D) -> void:
	if level == 0 or w.player.dead or _arrested:
		arrest = maxf(arrest - delta * 2.0, 0.0)
		return
	var on_foot: bool = not w.in_veh()
	var spd: float = 0.0
	if w.in_plane:
		spd = 99.0
	elif w.in_car:
		spd = absf(w.car.speed)
	else:
		spd = Vector2(w.player.velocity.x, w.player.velocity.z).length()
	var holders := 0
	if (on_foot and spd < 4.5) or (w.in_car and spd < 2.2):
		var reach := 1.9 if on_foot else 3.2
		for p in Pedestrian.active:
			var ped := p as Pedestrian
			if ped != null and ped._model != null and ped._mode == 6 and ped.global_position.distance_to(me.global_position) < reach:
				holders += 1
		if w.in_car:
			for c in cars:
				if is_instance_valid(c) and (c as Node3D).global_position.distance_to(me.global_position) < 6.5 and (c as PoliceCar).speed < 2.0:
					holders += 1
	if holders > 0:
		arrest += delta / ARREST_TIME * (1.0 + 0.35 * float(mini(holders - 1, 2)))
		if arrest >= 1.0:
			_arrested = true
			arrest = 0.0
			w.arrest_player()
	else:
		arrest = maxf(arrest - delta * 0.7, 0.0)

func finished_arrest() -> void:
	_arrested = false
	clear()

# ---------------------------------------------------------------- patrullas
func _cars_tick(delta: float, mp: Vector3) -> void:
	for i in range(cars.size() - 1, -1, -1):
		if not is_instance_valid(cars[i]):
			cars.remove_at(i)
	_spawn_cd -= delta
	var want: int = CARS_BY_LEVEL[level]
	if level == 0:
		_idle_t += delta
		return
	_idle_t = 0.0
	if cars.size() < want and _spawn_cd <= 0.0:
		_spawn_cd = 4.5
		_spawn_car(mp)

func _spawn_car(mp: Vector3) -> void:
	var net: RoadNet = w.net_veh
	var cam: Camera3D = w.rig.cam
	for t in 60:
		var k := net.random_key(rng)
		var p := net.pos(k)
		var d := p.distance_to(Vector2(mp.x, mp.z))
		if d < 130.0 or d > 300.0:
			continue
		var v := Vector3(p.x, mp.y, p.y)
		if not cam.is_position_behind(v) and d < 190.0:       # no aparece a la vista
			continue
		var c := PoliceCar.new()
		w.add_child(c)
		c.setup_police(w, self, k)
		cars.append(c)
		return
