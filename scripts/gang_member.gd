class_name GangMember
extends Pedestrian
## Integrante de una pandilla. Reusa TODO lo de Pedestrian (modelo, peleas, golpes, reacciones al
## carro) y solo cambia lo que hace cuando nadie lo molesta: en vez de caminar por los andenes se
## queda en su esquina (de pie, charlando, vigilando), da una vuelta corta, o sale de patrulla.
## Roles: leader (centro del corrillo), lookout (mira hacia la calle), wanderer (se mueve mas), member.

const SHOW_DIST := 95.0
const STARE_DIST := 14.0
static var _model_exists_cache: Dictionary = {}

var gang: Gang
var role := "member"
var home := Vector3.ZERO
var home_yaw := 0.0
var wear := true                       # lleva el distintivo de la pandilla
var curious := true                    # se queda mirando al jugador que pasa
var _gs := "idle"
var _gs_t := 0.0
var _goal := Vector3.ZERO
var _path: Array = []
var _pi := 0
var _poff := Vector3.ZERO
var _conf_ang := 0.0
var _want := "gang/g_idle"
var _want_spd := 1.0

func setup_gang(g: Gang, role_: String, model_id: String, pos: Vector3, yaw_: float, seed_: int, focus_: Node3D, net_: RoadNet) -> void:
	gang = g
	role = role_
	_is_gang = true
	net = net_
	focus = focus_
	rng = RandomNumberGenerator.new()
	rng.seed = seed_
	_model_id = model_id
	if not _model_exists_cache.has(_model_id):
		_model_exists_cache[_model_id] = ResourceLoader.exists("res://models/peatones/%s.glb" % _model_id)
	_use_models = bool(_model_exists_cache[_model_id])
	home = pos
	home_yaw = yaw_
	yaw = yaw_
	rotation.y = yaw_
	position = pos
	speed = 1.25 * rng.randf_range(0.92, 1.1)
	max_hp = rng.randf_range(95.0, 125.0) * (1.25 if role == "leader" else 1.0)
	hp = max_hp
	aggr = rng.randf_range(0.75, 0.98)
	curious = role == "lookout" or role == "leader" or rng.randf() < 0.6
	_gs_t = rng.randf_range(0.5, 5.0)
	if not _use_models:
		_build_procedural()

# ---------------------------------------------------------------- ganchos de Pedestrian
func _show_dist() -> float:
	return SHOW_DIST

func _slot_free() -> bool:
	return _active_gang < MAX_GANG_ACTIVE

func _resume_anim() -> void:
	_apply_want(true)

func _on_model_built() -> void:
	var sks := _model.find_children("*", "Skeleton3D", true, false)
	if not sks.is_empty():
		var sk: Skeleton3D = sks[0]
		GangAnims.attach(_anim, sk)
		_dress(sk)
	_model.scale = Vector3.ONE * rng.randf_range(0.96, 1.05) * (1.03 if role == "leader" else 1.0)
	_apply_want(true)

func _set_anim_speed(s: float) -> void:
	if s > 0.05:
		_play("walk", s)
	else:
		_play("gang/g_idle", 1.0)

func _end_reaction() -> void:
	_mode = 0
	go_home()

func _anger() -> void:
	super._anger()
	if gang != null:
		gang.alert(self)

func take_hit(dmg: float, from: Vector3, heavy := false) -> void:
	var ok := can_be_hit()
	super.take_hit(dmg, from, heavy)
	if ok and gang != null:
		gang.alert(self)

# ---------------------------------------------------------------- animacion
func _play(nm: String, spd := 1.0) -> void:
	_want = nm
	_want_spd = spd
	_apply_want(false)

func _apply_want(force: bool) -> void:
	if _anim == null or not _anim_on:
		return
	var nm := _want
	if not _anim.has_animation(nm):
		nm = "walk"
	if force or _anim.current_animation != nm or not _anim.is_playing():
		_anim.play(nm, 0.25)
		if force and nm.begins_with("gang/"):
			_anim.seek(rng.randf() * GangAnims.LEN, true)
	_anim.speed_scale = _want_spd

func _dress(sk: Skeleton3D) -> void:
	if not wear or gang == null:
		return
	var head := sk.get_bone_name(0).replace("Hips", "Head")
	if sk.find_bone(head) < 0:
		return
	var att := BoneAttachment3D.new()
	att.bone_name = head
	sk.add_child(att)
	att.add_child(GangAccessories.make(gang.style, gang.color, gang.accent))
	if role == "leader" and gang.style != GangAccessories.Style.PANOLETA:
		att.add_child(GangAccessories.make(GangAccessories.Style.PANOLETA, gang.accent, gang.color))

# ---------------------------------------------------------------- comportamiento
func patrolling() -> bool:
	return _gs.begins_with("patrol")

func go_home() -> void:
	var d := Vector2(home.x - global_position.x, home.z - global_position.z).length()
	if d > 0.7:
		_gs = "goto_home"
		_play("walk", speed / 1.1)
	else:
		_enter_stand("idle")

func begin_patrol(path: Array, delay: float, off: Vector3) -> void:
	_path = path
	_pi = 0
	_poff = off
	_gs = "patrol_ready"
	_gs_t = delay
	_play("gang/g_idle")

func start_confront(ang: float) -> void:
	_conf_ang = ang
	_gs = "confront"
	_play("walk", speed * 1.1 / 1.1)

func _enter_stand(gs: String) -> void:
	_gs = gs
	match gs:
		"talk":
			_play("gang/g_talk")
			_gs_t = rng.randf_range(4.0, 9.0)
		"look":
			_play("gang/g_look")
			_gs_t = rng.randf_range(4.0, 7.0)
		_:
			_gs = "idle"
			_play("gang/g_idle")
			_gs_t = rng.randf_range(3.0, 8.0)

func _next_stand() -> void:
	var r := rng.randf() * 100.0
	var w_idle := 35.0
	var w_talk := 40.0
	var w_look := 15.0
	var w_wander := 10.0
	match role:
		"leader":
			w_idle = 30.0; w_talk = 55.0; w_look = 15.0; w_wander = 0.0
		"lookout":
			w_idle = 30.0; w_talk = 10.0; w_look = 60.0; w_wander = 0.0
		"wanderer":
			w_idle = 20.0; w_talk = 25.0; w_look = 10.0; w_wander = 45.0
	r *= (w_idle + w_talk + w_look + w_wander) / 100.0
	if r < w_idle:
		_enter_stand("idle")
	elif r < w_idle + w_talk:
		_enter_stand("talk")
	elif r < w_idle + w_talk + w_look:
		_enter_stand("look")
	else:
		_start_wander()

func _start_wander() -> void:
	for i in 6:
		var a := rng.randf() * TAU
		var r := rng.randf_range(2.5, 5.0)
		var p := Vector2(home.x + cos(a) * r, home.z + sin(a) * r)
		if gang.is_free(p) and gang.is_free(p.lerp(Vector2(home.x, home.z), 0.5)):
			_goal = Vector3(p.x, Ground.h(p.x, p.y) + 0.14, p.y)
			_gs = "wander_out"
			_play("walk", speed * 0.7 / 1.1)
			return
	_enter_stand("idle")

func _walk_to(goal: Vector3, spd: float, delta: float) -> bool:
	var to := goal - global_position
	to.y = 0.0
	var d := to.length()
	if d < 0.45:
		return true
	_face(to, delta, 7.0)
	global_position += _forward() * minf(spd * delta, d)
	_ground()
	return false

func _player_dist(pl: PlayerChar) -> float:
	return Vector2(pl.global_position.x - global_position.x, pl.global_position.z - global_position.z).length()

## Pedestrian la llama cuando nada mas lo controla (reaccion o pelea).
func _walk(delta: float) -> void:
	var pl: PlayerChar = world_ref.player if world_ref != null else null
	var pdist := 999.0
	if pl != null and not pl.dead and not world_ref.in_veh():
		pdist = _player_dist(pl)
	else:
		pl = null
	_gs_t -= delta
	match _gs:
		"idle", "talk", "look":
			_tick_stand(delta, pdist, pl)
		"wander_out":
			if _walk_to(_goal, speed * 0.7, delta):
				_gs = "wander_wait"
				_gs_t = rng.randf_range(3.0, 7.0)
				_play("gang/g_talk" if rng.randf() < 0.5 else "gang/g_idle")
		"wander_wait":
			if _gs_t <= 0.0:
				_gs = "goto_home"
				_play("walk", speed * 0.7 / 1.1)
		"goto_home":
			if _walk_to(home, speed * 0.9, delta):
				_enter_stand("idle")
		"patrol_ready":
			if _gs_t <= 0.0:
				_gs = "patrol_out"
				_pi = 0
				_play("walk", speed / 1.1)
		"patrol_out":
			if _walk_to(_path[_pi] + _poff, speed, delta):
				_pi += 1
				if _pi >= _path.size():
					_pi = _path.size() - 1
					_gs = "patrol_wait"
					_gs_t = rng.randf_range(6.0, 12.0)
					_play("gang/g_talk" if rng.randf() < 0.6 else "gang/g_idle")
		"patrol_wait":
			if _gs_t <= 0.0:
				_gs = "patrol_back"
				_play("walk", speed / 1.1)
		"patrol_back":
			if _walk_to(_path[_pi] + _poff, speed, delta):
				_pi -= 1
				if _pi < 0:
					_gs = "goto_home"
		"confront":
			_tick_confront(delta, pdist, pl)
		_:
			_enter_stand("idle")

func _tick_stand(delta: float, pdist: float, pl: PlayerChar) -> void:
	var want := home_yaw
	if pl != null and pdist < STARE_DIST and curious:
		var to := pl.global_position - global_position
		want = atan2(-to.x, -to.z)                    # te mira
	yaw = lerp_angle(yaw, want, clampf(3.5 * delta, 0.0, 1.0))
	rotation.y = yaw
	if _gs_t <= 0.0:
		_next_stand()

func _tick_confront(delta: float, pdist: float, pl: PlayerChar) -> void:
	if pl == null or pdist > 13.0:
		go_home()
		return
	var away := Vector2(home.x - pl.global_position.x, home.z - pl.global_position.z)
	if away.length() < 0.1:
		away = Vector2(0, 1)
	away = away.normalized().rotated(_conf_ang)
	var goal := pl.global_position + Vector3(away.x, 0.0, away.y) * 2.3
	goal.y = Ground.h(goal.x, goal.z) + 0.14
	var to := pl.global_position - global_position
	if to.length() > 2.6 and not _walk_to(goal, speed * 1.1, delta):
		_play("walk", speed * 1.1 / 1.1)
		return
	_face(to, delta, 8.0)                             # se planta frente a ti en guardia
	_play("fight/fight_b" if _fight_ok else "gang/g_idle", 0.0 if _fight_ok else 1.0)
