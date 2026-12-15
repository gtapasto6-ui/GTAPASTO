class_name Gang
extends RefCounted
## Una pandilla (parche) de un barrio: su identidad (nombre, color, distintivo), su esquina y la
## "mente de grupo": charla entre ellos, patrullas por su cuadra, vigilar el territorio, advertir a
## quien se queda cerca y defenderse en bloque si atacan a uno de los suyos.
## Cada integrante es un GangMember; GangManager crea las pandillas y las mantiene.

const CHAT := [
	"¿Qué más, parce?", "Ala, vea pues.", "¡Achachay, qué frío!", "Mañana hay partido en la cancha.",
	"¿Quién trae el guaro?", "Dizque van a poner más luz en la cuadra.", "Este es nuestro parche.",
	"Qué cosa tan brava, ñaño.", "Ayer sí se armó la fiesta, ve.", "¿Para dónde va a coger hoy?",
	"Hágale, no sea cansón.", "Ve, ese man sí es buena gente.", "Qué chimba de tarde.", "Pilas con el aguacero.",
	"Mijo, me debe un tinto.", "¡Ese Galeras sí está bravo hoy!", "Vamos por unas empanadas de añejo.", "Uy, qué hambre.",
]
const WARN := [
	"¿Usted qué busca por acá?", "Este es el parche del barrio, ñaño.", "Siga derecho, no se quede mirando.",
	"¿Se perdió o qué?", "Por acá no se pasa sin saludar.", "Ala, ¿y a usted quién lo invitó?",
]
const CALL_OFF := ["Listo, siga nomás.", "Así sí, ñaño.", "Tranquilo, tranquilo."]

var gang_name := ""
var barrio := ""
var kind := "esquina"             # esquina | cuadra | cancha | parque
var color := Color.RED
var accent := Color.WHITE
var style := 0                    # GangAccessories.Style
var home := Vector3.ZERO
var center2 := Vector2.ZERO
var road_dir := Vector2(0, 1)     # de su esquina hacia la calle
var node_key := Vector2i.ZERO
var members: Array = []
var rng := RandomNumberGenerator.new()
var net: RoadNet
var city: CityBuilder
var active := false

var hostile_t := 0.0              # > 0: la pandilla esta en pelea
var _speak_cd := 4.0
var _patrol_cd := 40.0
var _linger := 0.0                # cuanto lleva el jugador a pie cerca de ellos
var _warned := false
var _alerting := false

func leader() -> GangMember:
	return members[0] if not members.is_empty() else null

func set_active(on: bool) -> void:
	active = on
	for m in members:
		(m as GangMember).set_process(on)

func is_free(p: Vector2) -> bool:
	return city == null or not city.point_in_building(p)

## Punto sobre el anden al llegar al nodo b viniendo de a (igual que los peatones: semiancho + 0.7).
func sidewalk_point(a: Vector2i, b: Vector2i, side: float) -> Vector3:
	var pa := net.pos(a)
	var pb := net.pos(b)
	var d := (pb - pa).normalized()
	var hw := net.hw_of(a, b)
	var off := 0.0 if hw < 0.0 else hw + 0.7
	var right := Vector2(-d.y, d.x)
	var p := pb + right * off * side
	return Vector3(p.x, Ground.h(p.x, p.y) + 0.14, p.y)

func _build_path() -> Array:
	var pts: Array = []
	var prev := node_key
	var cur := node_key
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var total := 0.0
	for i in 10:
		var nxt := net.next_node(prev, cur, rng)
		if nxt == cur:
			break
		pts.append(sidewalk_point(cur, nxt, side))
		total += net.pos(cur).distance_to(net.pos(nxt))
		prev = cur
		cur = nxt
		if (total > 50.0 and pts.size() >= 3) or net.pos(cur).distance_to(center2) > 85.0:
			break
	return pts

func _busy_patrol() -> bool:
	for m in members:
		if (m as GangMember).patrolling():
			return true
	return false

func _chatter() -> void:
	var talkers: Array = []
	var any: Array = []
	for m in members:
		var gm := m as GangMember
		if gm._model != null and gm._mode == 0:
			any.append(gm)
			if gm._gs == "talk":
				talkers.append(gm)
	var pool: Array = talkers if not talkers.is_empty() else any
	if pool.is_empty():
		return
	(pool[rng.randi() % pool.size()] as GangMember)._say(CHAT[rng.randi() % CHAT.size()], 2.6)

func _warn() -> void:
	_warned = true
	var l := leader()
	if l != null and l._model != null and l._mode == 0:
		l._say(WARN[rng.randi() % WARN.size()], 2.8)
	var angs := [-0.8, 0.8]
	var k := 0
	for m in members:
		var gm := m as GangMember
		if k >= 2:
			break
		if gm.role == "leader" or gm._model == null or gm._mode != 0 or gm.patrolling():
			continue
		gm.start_confront(angs[k])
		k += 1

func _stand_down() -> void:
	_warned = false
	for m in members:
		var gm := m as GangMember
		if gm._gs == "confront":
			gm.go_home()
	var l := leader()
	if l != null and l._model != null and l._mode == 0 and rng.randf() < 0.6:
		l._say(CALL_OFF[rng.randi() % CALL_OFF.size()], 2.2)

## Alguien le pego a uno de los suyos (o lo provocaron): todos los que pueden pelear se vienen encima.
func alert(src: GangMember) -> void:
	if _alerting:
		return
	_alerting = true
	hostile_t = 22.0
	_linger = 0.0
	_warned = false
	for m in members:
		var gm := m as GangMember
		if gm == src or gm._model == null or gm._mode >= 3:
			continue
		if gm._fight_ok and gm.rng.randf() < 0.9:
			gm._anger()
		else:
			gm._scare()
	_alerting = false

## Se llama unas 4 veces por segundo mientras la pandilla esta cerca del jugador.
func tick(dt: float, player: Vector3, on_foot: bool) -> void:
	hostile_t = maxf(hostile_t - dt, 0.0)
	_speak_cd -= dt
	_patrol_cd -= dt
	var pd := INF
	if on_foot:
		pd = Vector2(player.x, player.z).distance_to(center2)
	if _speak_cd <= 0.0:
		_speak_cd = rng.randf_range(5.0, 12.0)
		if pd < 32.0 and hostile_t <= 0.0:
			_chatter()
	# territorio: si te quedas cerca, primero te miran, luego te advierten y al final te atacan
	if on_foot and hostile_t <= 0.0 and pd < 5.5:
		_linger += dt
	else:
		_linger = maxf(_linger - dt * 1.5, 0.0)
	if _linger > 4.0 and not _warned:
		_warn()
	if _linger > 13.0 and hostile_t <= 0.0:
		alert(leader())
	if _warned and (pd > 14.0 or not on_foot):
		_stand_down()
	# patrulla por la cuadra (solo si nadie los molesta)
	if _patrol_cd <= 0.0:
		_patrol_cd = rng.randf_range(55.0, 130.0)
		if hostile_t <= 0.0 and _linger <= 0.0 and not _busy_patrol() and members.size() >= 3:
			var path := _build_path()
			if path.size() >= 2:
				var pool: Array = []
				for m in members:
					var gm := m as GangMember
					if gm.role != "leader" and gm._mode == 0 and gm._gs in ["idle", "talk", "look"]:
						pool.append(gm)
				var n := mini(pool.size(), 3 if members.size() >= 5 else 2)
				for i in n:
					var j := rng.randi() % pool.size()
					var gm: GangMember = pool[j]
					pool.remove_at(j)
					gm.begin_patrol(path, float(i) * 1.3 + rng.randf() * 1.2, Vector3(rng.randf_range(-0.9, 0.9), 0.0, rng.randf_range(-0.9, 0.9)))
