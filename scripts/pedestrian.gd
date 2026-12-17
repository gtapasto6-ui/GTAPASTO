class_name Pedestrian
extends Human
## Peaton que camina por los andenes de las calles reales.

var net: RoadNet
var prev: Vector2i
var cur: Vector2i
var nxt: Vector2i
var rng: RandomNumberGenerator
var focus: Node3D
var yaw := 0.0
var speed := 1.4
var side := 1.0
var _target := Vector3.ZERO

# --- modelos reales (models/peatones/) ---
const MODELS := ["ped_p4", "ped_p5", "ped_p6", "ped_p7", "ped_p8", "ped_p9", "ped_p10", "ped_p11"]
const CUY := "ped_cuy"          # el cuy sale poco
# uniformados: solo como peatones (las pandillas usan su propia lista en gang_manager.gd)
const POLICIA := "ped_policia"
const TRANSITO := "ped_transito"
const POLICIA_PROB := 0.25     # 25 % policia
const TRANSITO_PROB := 0.15    # 15 % transito
const ANIM_DIST := 90.0         # mas cerca que esto se anima; mas lejos va "congelado"
const HIDE_DIST := 140.0        # mas lejos que esto no se dibuja
static var _scenes: Dictionary = {}
static var _spawn_frame := -1
static var _spawns_in_frame := 0
const MAX_CHAR_SPAWNS_PER_FRAME := 1

static func can_spawn_char_this_frame() -> bool:
	var f := Engine.get_process_frames()
	if f != _spawn_frame:
		_spawn_frame = f
		_spawns_in_frame = 0
	return _spawns_in_frame < MAX_CHAR_SPAWNS_PER_FRAME

static func consume_char_spawn_slot() -> void:
	var f := Engine.get_process_frames()
	if f != _spawn_frame:
		_spawn_frame = f
		_spawns_in_frame = 0
	_spawns_in_frame += 1

static func preload_scenes() -> void:
	for id in MODELS:
		_warm_scene(id)
	for extra in [CUY, POLICIA, TRANSITO]:
		_warm_scene(extra)

static func _warm_scene(id: String) -> void:
	var ps := _scene(id)
	if ps == null:
		return
	var tmp := ps.instantiate()
	if tmp == null:
		return
	PedMaterials.solidify(tmp)
	var aps := tmp.find_children("*", "AnimationPlayer", true, false)
	var sks := tmp.find_children("*", "Skeleton3D", true, false)
	if not aps.is_empty() and not sks.is_empty() and id != CUY:
		var ap := aps[0] as AnimationPlayer
		var sk := sks[0] as Skeleton3D
		if ap.has_animation("walk"):
			FightAnims.attach(ap, sk, "walk")
			GangAnims.attach(ap, sk)
	tmp.free()
var _model: Node3D
var _anim: AnimationPlayer
var _anim_on := true
var _mesh_nodes: Array = []
var _use_models := false
var _model_id := ""

# Cada modelo trae ~6 mallas con esqueleto; cada una gasta buffers de GPU.
# Con 260 peatones a la vez se agotan los objetos de Vulkan (VkResult -10),
# asi que solo los peatones CERCANOS tienen modelo; los demas son invisibles.
const MAX_ACTIVE := 40
static var dynamic_max_active := 36     # ajustado dinamicamente por AIDirector segun hora y barrio
const MAX_GANG_ACTIVE := 24             # cupo aparte para los pandilleros (GangMember), asi no le quitan modelos a la gente
static var _active := 0
static var _active_gang := 0
static var _active_unit := 0            # policias que bajan de las patrullas (cupo aparte)
const MAX_UNIT_ACTIVE := 12
var _is_gang := false
var _is_unit := false
var _cop_gun := false                   # dispara en vez de perseguir (3+ estrellas)
var _cop_cd := 1.0
var _cop_off := 0.0                     # tiempo que lleva sin poder alcanzarte
var _arrest_pose := false
var _gun: Node3D
static var active: Array = []          # peatones con modelo (cerca): el trafico los esquiva
static var car_ref: PlayerCar
static var world_ref: Node

# --- reacciones al jugador ---
const FLEE_SPEED := 4.6
var _mode := 0                          # 0 normal, 1 huyendo, 2 mirando
var _mode_t := 0.0
var _react_cd := 0.0
var _flee_dir := Vector3.ZERO
var _look_at := Vector3.ZERO

# --- pelea: los peatones sienten (se enojan, se asustan, sienten dolor) y le pegan a Gilberto ---
const ENGAGE := 1.3                     # distancia a la que se paran a pegar
const REACH := 1.75                     # alcance real del punetazo
const CHASE_SPEED := 3.4
const MAX_ATTACKERS := 2                # solo 2 pegan a la vez; los demas esperan en guardia
const GIVE_UP_DIST := 38.0
const ATK_SPEED := 1.15
const ANGRY_SAYS := ["¡Ala, qué le pasa!", "¡Venga pues, hágale!", "¡Me va a respetar!", "¡Ahora sí se le dañó!", "¡Quién se cree!"]
const HURT_SAYS := ["¡Ay!", "¡Auch!", "¡Ala!", "¡Uy, qué golpe!"]
const SCARED_SAYS := ["¡Auxilio!", "¡No me pegue!", "¡Ay, no!", "¡Policía!", "¡Qué pena, ya me voy!"]
const SHOCK_SAYS := ["¡Uy!", "¿Qué pasó?", "¡Se están pegando!", "¡Ala, qué es eso!"]
static var attackers := 0
static var _witness_next := 0
var hp := 100.0
var max_hp := 100.0
var aggr := 0.6                         # que tan peleador es (0 cobarde .. 1 busca pelea)
var _fight_ok := false
var _fs := ""
var _fs_t := 0.0
var _atk_name := ""
var _atk_clock := 0.0
var _atk_done := 0
var _has_token := false
var _kb := Vector3.ZERO
var _lift := 0.0
var _bubble: Label3D
var _bubble_t := 0.0
var _ko_tween: Tween
var _far_acc := 0.0

static func _scene(id: String) -> PackedScene:
	if not _scenes.has(id):
		var path := "res://models/peatones/%s.glb" % id
		_scenes[id] = load(path) if ResourceLoader.exists(path) else null
	return _scenes[id]

func _build_model() -> bool:
	var ps := _scene(_model_id)
	if ps == null:
		return false
	_model = ps.instantiate()
	_model.rotation.y = PI                      # los modelos miran hacia +Z
	var aps := _model.find_children("*", "AnimationPlayer", true, false)
	if aps.is_empty() or not (aps[0] as AnimationPlayer).has_animation("walk"):
		_model.free()
		_model = null
		return false
	add_child(_model)
	PedMaterials.solidify(_model)               # cuerpo y ropa 100 % solidos (ver ped_materials.gd)
	if _is_gang:
		_active_gang += 1
	elif _is_unit:
		_active_unit += 1
	else:
		_active += 1
	active.append(self)
	_anim = aps[0]
	_anim_on = true
	var sks := _model.find_children("*", "Skeleton3D", true, false)
	_fight_ok = _model_id != CUY and not sks.is_empty() and FightAnims.attach(_anim, sks[0], "walk")
	hp = max_hp
	_anim.get_animation("walk").loop_mode = Animation.LOOP_LINEAR
	if is_cop() and not sks.is_empty():
		for n in ["walk_free", "stand", "aim"]:
			if _anim.has_animation(n):
				_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		_attach_gun(sks[0] as Skeleton3D)
	_anim.play("walk")
	_anim.seek(rng.randf() * _anim.get_animation("walk").length, true)   # que no caminen todos al mismo paso
	_anim.speed_scale = speed / 1.1
	for m in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		mi.visibility_range_end = HIDE_DIST
		mi.extra_cull_margin = 1.0   # la malla con huesos puede salirse de su caja
		if GraphicsProfiles.level <= 1:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_on_model_built()
	return true

func _free_model() -> void:
	if _model == null:
		return
	_free_token()
	if _ko_tween:
		_ko_tween.kill()
	rotation.x = 0.0
	_lift = 0.0
	_kb = Vector3.ZERO
	_fs = ""
	if _bubble != null:
		_bubble.visible = false
	_model.queue_free()
	_model = null
	_anim = null
	_mode = 0
	active.erase(self)
	if _is_gang:
		_active_gang = maxi(_active_gang - 1, 0)
	elif _is_unit:
		_active_unit = maxi(_active_unit - 1, 0)
	else:
		_active = maxi(_active - 1, 0)

func _exit_tree() -> void:
	_free_model()

func setup(net_: RoadNet, start: Vector2i, rng_: RandomNumberGenerator) -> void:
	net = net_
	rng = rng_
	cur = start
	prev = start
	nxt = net.next_node(start, start, rng)
	speed = rng.randf_range(1.1, 1.7)
	max_hp = rng.randf_range(70.0, 110.0)
	hp = max_hp
	aggr = rng.randf_range(0.3, 0.95)
	side = 1.0 if rng.randf() < 0.5 else -1.0
	_model_id = CUY if rng.randf() < 0.04 else MODELS[rng.randi() % MODELS.size()]
	var u := rng.randf()
	if u < POLICIA_PROB + TRANSITO_PROB:
		_model_id = POLICIA if u < POLICIA_PROB else TRANSITO
	if _model_id == POLICIA:
		aggr = rng.randf_range(0.8, 0.98)      # si le pegas, responde
	_use_models = ResourceLoader.exists("res://models/peatones/%s.glb" % _model_id)
	if _use_models:
		var p0 := net.pos(cur)
		position = Vector3(p0.x, Ground.h(p0.x, p0.y) + 0.14, p0.y)
		_pick_target()
		return
	_build_procedural()
	var p := net.pos(cur)
	position = Vector3(p.x, Ground.h(p.x, p.y) + 0.14, p.y)
	_pick_target()

## Policia que baja de una patrulla (ya viene persiguiendote).
func setup_cop(net_: RoadNet, at: Vector3, rng_: RandomNumberGenerator) -> void:
	net = net_
	rng = rng_
	var best := Vector2i.ZERO
	var bd := 1e9
	var me := Vector2(at.x, at.z)
	for k in net.nodes:
		var d := (net.pos(k) as Vector2).distance_to(me)
		if d < bd:
			bd = d
			best = k
	cur = best
	prev = best
	nxt = net.next_node(best, best, rng)
	speed = 1.4
	max_hp = rng.randf_range(110.0, 140.0)
	hp = max_hp
	aggr = 0.95
	_model_id = POLICIA
	_is_unit = true
	_use_models = ResourceLoader.exists("res://models/peatones/%s.glb" % _model_id)
	position = Vector3(at.x, Ground.h(at.x, at.z) + 0.14, at.z)
	_pick_target()
	_cop_gun = rng.randf() < 0.55

func is_cop() -> bool:
	return _model_id == POLICIA

# ---------------------------------------------------------------- policia: persecucion (modo 6)
const COP_RADIUS := [0.0, 42.0, 80.0, 120.0, 140.0, 140.0]

func _cop_should_engage(dist: float) -> bool:
	var wn := Wanted.inst
	if wn == null or wn.level <= 0 or world_ref == null or world_ref.player.dead:
		return false
	return dist < COP_RADIUS[wn.level] or _is_unit

func _attach_gun(sk: Skeleton3D) -> void:
	var hand := -1
	var finger := -1
	for i in sk.get_bone_count():
		var bn := sk.get_bone_name(i)
		if bn.ends_with("RightHand"):
			hand = i
		elif bn.ends_with("RightHandMiddle1"):
			finger = i
	if hand < 0:
		return
	var ba := BoneAttachment3D.new()
	ba.bone_name = sk.get_bone_name(hand)
	sk.add_child(ba)
	var axis := Vector3(0, 1, 0)
	if finger >= 0:
		axis = sk.get_bone_rest(finger).origin.normalized()
	_gun = Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.06, 0.06, 0.07)
	mat.metallic = 0.6
	mat.roughness = 0.4
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.035, 0.05, 0.14)
	body.mesh = bm
	body.material_override = mat
	body.position = Vector3(0, 0, 0.09)
	_gun.add_child(body)
	var grip := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.03, 0.09, 0.04)
	grip.mesh = gm
	grip.material_override = mat
	grip.position = Vector3(0, -0.06, 0.04)
	_gun.add_child(grip)
	_gun.basis = Basis(Quaternion(Vector3(0, 0, 1), axis))
	_gun.position = axis * 0.03 / maxf(sk.global_transform.basis.get_scale().x, 0.01)
	ba.add_child(_gun)
	_gun.visible = false

func _cop_anim(nm: String, spd: float) -> void:
	if _anim == null:
		return
	if _gun != null:
		_gun.visible = (nm == "aim")
	var n := nm if _anim.has_animation(nm) else "walk"
	if _anim.current_animation != n or not _anim.is_playing():
		_anim.play(n, 0.2)
	_anim.speed_scale = spd

func _cop_begin() -> void:
	_mode = 6
	_fs = "cop"
	_cop_off = 0.0
	_cop_gun = Wanted.inst.level >= 3 and rng.randf() < 0.55
	if _bubble_t <= 0.0:
		_say(["¡Alto ahí!", "¡Deténgase!", "¡Quieto, ciudadano!", "¡Policía, no se mueva!"][rng.randi() % 4])

func _cop_tick(delta: float) -> bool:
	var wn := Wanted.inst
	if wn == null or wn.level <= 0 or world_ref.player.dead:
		_calm()
		return false
	var tgt: Node3D = world_ref.actor()
	var to := tgt.global_position - global_position
	to.y = 0.0
	var d := to.length()
	if d > 160.0 or (not _is_unit and d > COP_RADIUS[wn.level] * 1.7):
		_calm()
		return false
	if _kb.length() > 0.05:
		global_position += _kb * delta
		_kb = _kb.lerp(Vector3.ZERO, clampf(8.0 * delta, 0.0, 1.0))
		_ground()
	_face(to, delta, 10.0)
	var fast_car: bool = world_ref.in_car and absf(world_ref.car.speed) > 7.0 or world_ref.in_plane
	_cop_cd -= delta
	if _cop_gun and wn.level >= 3 and d > 7.0 and d < 42.0:
		_cop_anim("aim", 1.0)
		if _cop_cd <= 0.0:
			_cop_cd = rng.randf_range(0.9, 1.6)
			var from := global_position + Vector3(0, 1.4, 0) + _forward() * 0.6
			var aim := tgt.global_position + Vector3(rng.randf_range(-1.0, 1.0), 1.0, rng.randf_range(-1.0, 1.0))
			Gunfire.shoot(world_ref, from, aim)
			var p := clampf(0.5 - d * 0.011, 0.08, 0.45)
			if rng.randf() < p:
				if world_ref.in_car:
					world_ref.car.damage.damage(rng.randf_range(2.0, 3.5))
				elif not world_ref.in_veh():
					world_ref.player.take_damage(rng.randf_range(4.0, 7.0), global_position)
		return true
	var reach := 1.4
	if d > reach:
		var run := 4.4 + 0.35 * wn.level
		_cop_anim("walk_free", run / 1.7)
		var step := minf(run * delta, maxf(d - reach * 0.9, 0.0))
		global_position += _forward() * step
		_ground()
		if fast_car:
			_cop_off += delta
			if _cop_off > 7.0:
				_calm()
				return false
		else:
			_cop_off = maxf(_cop_off - delta, 0.0)
	else:
		# pegado a ti: te sujeta (mientras la barra de arresto se llena, ver Wanted)
		_cop_anim("fight/fight_b", 0.0) if _anim.has_animation("fight/fight_b") else _cop_anim("walk", 0.0)
	return true

## Un carro del jugador lo atropella.
func hit_by_car(car_vel: Vector3, strength: float, by_player := true) -> void:
	if _model == null or _mode == 5:
		return
	var dir := car_vel
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.1 else -_forward()
	hp -= strength * 7.0
	_free_token()
	_start_ko(dir)
	_kb = dir * clampf(strength * 0.55, 1.5, 7.0)
	_say(HURT_SAYS[rng.randi() % HURT_SAYS.size()], 1.2)
	_witness(self)
	if by_player:
		Wanted.report("cop_run_over" if is_cop() else "run_over", global_position, self)

func _build_procedural() -> void:
	var shirts := [Color(0.85, 0.2, 0.2), Color(0.2, 0.45, 0.8), Color(0.9, 0.8, 0.25), Color(0.3, 0.65, 0.4),
		Color(0.9, 0.9, 0.9), Color(0.15, 0.15, 0.18), Color(0.8, 0.45, 0.2), Color(0.55, 0.3, 0.6)]
	var pants := [Color(0.18, 0.26, 0.45), Color(0.12, 0.12, 0.14), Color(0.45, 0.4, 0.32), Color(0.3, 0.3, 0.34)]
	var skins := [Color(0.83, 0.62, 0.47), Color(0.72, 0.52, 0.38), Color(0.9, 0.72, 0.58), Color(0.6, 0.42, 0.3)]
	var hairs := [Color(0.08, 0.06, 0.05), Color(0.2, 0.12, 0.08), Color(0.35, 0.25, 0.15), Color(0.5, 0.5, 0.5)]
	build(shirts[rng.randi() % shirts.size()], pants[rng.randi() % pants.size()],
		skins[rng.randi() % skins.size()], hairs[rng.randi() % hairs.size()], Color(0, 0, 0, 0), rng.randf() < 0.2)

func _pick_target() -> void:
	var pa := net.pos(cur)
	var pb := net.pos(nxt)
	var d := (pb - pa).normalized()
	var hw := net.hw_of(cur, nxt)
	var off := 0.0 if hw < 0.0 else hw + 0.7
	var right := Vector2(-d.y, d.x)
	var p := pb + right * off * side
	_target = Vector3(p.x, Ground.h(p.x, p.y) + 0.14, p.y)

func _process(delta: float) -> void:
	if _use_models and _model == null:
		_far_acc += delta
		if _far_acc < 0.25:
			return
		var dt_far := _far_acc
		_far_acc = 0.0
		var d_far := focus.global_position.distance_to(global_position) if focus != null else 0.0
		if d_far < _show_dist() and _slot_free() and can_spawn_char_this_frame():
			consume_char_spawn_slot()
			if not _build_model():
				_use_models = false
				_build_procedural()
		if _model == null:
			visible = false
			_walk(dt_far)          # camina escalonado (4 Hz) cuando es invisible/lejano
			return
	var dist := 0.0
	if focus != null:
		dist = focus.global_position.distance_to(global_position)
	if _use_models:
		if dist > _show_dist() + 40.0:
			_free_model()
			visible = false
			return
	elif focus != null and dist > 260.0:
		visible = false
		return
	visible = true
	if _anim != null:
		var near := dist < ANIM_DIST
		if near and not _anim_on:
			_anim_on = true
			_resume_anim()
		elif not near and _anim_on:
			_anim.pause()
			_anim_on = false
	if _model != null and _bubble_t > 0.0:
		_bubble_t -= delta
		if _bubble_t <= 0.0 and _bubble != null:
			_bubble.visible = false
	if _model != null and _mode == 6:
		if _cop_tick(delta):
			return
	elif _model != null and is_cop() and _mode < 3 and _cop_should_engage(dist):
		_cop_begin()
		return
	if _model != null and _mode >= 3 and _mode != 6 and _fight_tick(delta):
		return
	if _model != null and dist < 40.0 and _react(delta):
		return
	if _model != null and _mode == 0 and dist < 65.0 and TrafficLights.instance != null:
		var d2 := Vector2(_target.x - global_position.x, _target.z - global_position.z)
		if d2.length_squared() > 0.25 and TrafficLights.instance.should_stop_pedestrian(Vector2(global_position.x, global_position.z), d2):
			_set_anim_speed(0.0)
			return
		elif _anim != null and _anim.speed_scale < 0.05:
			_set_anim_speed(speed / 1.1)
	_walk(delta)
	if not _use_models:
		animate(delta, speed / 2.6)

# ---------------------------------------------------------------- ganchos (los usa GangMember)
func _show_dist() -> float:
	return HIDE_DIST - 10.0

func _slot_free() -> bool:
	if _is_unit:
		return _active_unit < MAX_UNIT_ACTIVE
	return _active < mini(MAX_ACTIVE, dynamic_max_active)

func _resume_anim() -> void:
	_anim.play("walk")

func _on_model_built() -> void:
	pass

# ---------------------------------------------------------------- reacciones
func _set_anim_speed(s: float) -> void:
	if _anim != null:
		_anim.speed_scale = s

func _end_reaction() -> void:
	_mode = 0
	_set_anim_speed(speed / 1.1)
	_pick_target()

## Devuelve true si la reaccion controla el movimiento este cuadro.
func _react(delta: float) -> bool:
	_react_cd -= delta
	if _mode == 1:                                  # huye del carro
		_mode_t -= delta
		if _mode_t <= 0.0:
			_end_reaction()
			return false
		yaw = lerp_angle(yaw, atan2(-_flee_dir.x, -_flee_dir.z), clampf(10.0 * delta, 0.0, 1.0))
		rotation.y = yaw
		global_position += Vector3(-sin(yaw), 0.0, -cos(yaw)) * FLEE_SPEED * delta
		global_position.y = Ground.h(global_position.x, global_position.z) + 0.14
		return true
	if _mode == 2:                                  # se queda quieto mirando
		_mode_t -= delta
		if _mode_t <= 0.0:
			_end_reaction()
			return false
		var dv := _look_at - global_position
		yaw = lerp_angle(yaw, atan2(-dv.x, -dv.z), clampf(8.0 * delta, 0.0, 1.0))
		rotation.y = yaw
		return true
	var car := car_ref
	if car != null and is_instance_valid(car) and _react_cd <= 0.0:
		var cp := car.global_position
		var to_me := global_position - cp
		to_me.y = 0.0
		var d := to_me.length()
		if d < 20.0:
			var sp := car.vel.length()
			if sp > 3.0:
				var heading: Vector3 = car.vel / sp
				var ahead := to_me.dot(heading)
				if ahead > -1.5 and ahead < 6.0 + sp * 0.9:
					var lateral := to_me - heading * ahead
					var lat := lateral.length()
					if lat < 3.2:
						var sd := lateral / lat if lat > 0.2 else Vector3(-heading.z, 0.0, heading.x) * (1.0 if rng.randf() < 0.5 else -1.0)
						_flee_dir = (sd + heading * 0.25).normalized()
						_mode = 1
						_mode_t = rng.randf_range(1.0, 1.7)
						_react_cd = 3.0
						_set_anim_speed(3.2)
						return true
			if car.horn.playing and d < 15.0 and rng.randf() < 0.08:     # pito: se sobresalta y mira
				_look_at = cp
				_mode = 2
				_mode_t = rng.randf_range(1.0, 1.9)
				_react_cd = 4.0
				_set_anim_speed(0.0)
				return true
	if _react_cd <= 0.0 and world_ref != null and not world_ref.in_veh():      # chocar corriendo con alguien
		var rp: PlayerChar = world_ref.player
		if rp != null and not rp.dead and rp.velocity.length() > 4.0 and rp.global_position.distance_to(global_position) < 0.95:
			_react_cd = 8.0
			_say("¡Ey, fíjese!")
			if _fight_ok and rng.randf() < aggr * 0.5:
				_anger()
			else:
				_gawk(rp.global_position)
			return true
	if _react_cd <= 0.0 and world_ref != null and not world_ref.in_veh():      # saludo al jugador a pie
		var pl: Node3D = world_ref.player
		if pl != null and pl.global_position.distance_to(global_position) < 2.4 and rng.randf() < 0.02:
			_look_at = pl.global_position
			_mode = 2
			_mode_t = rng.randf_range(0.9, 1.8)
			_react_cd = 10.0
			_set_anim_speed(0.0)
			return true
	return false

func _walk(delta: float) -> void:
	var to := _target - global_position
	to.y = 0.0
	if to.length() < 0.8:
		var n2 := net.next_node(cur, nxt, rng)
		prev = cur
		cur = nxt
		nxt = n2
		_pick_target()
		to = _target - global_position
		to.y = 0.0
	var want := atan2(-to.x, -to.z)
	yaw = lerp_angle(yaw, want, clampf(6.0 * delta, 0.0, 1.0))
	rotation.y = yaw
	global_position += Vector3(-sin(yaw), 0.0, -cos(yaw)) * speed * delta
	global_position.y = Ground.h(global_position.x, global_position.z) + 0.14

# ================================================================ PELEA
func can_be_hit() -> bool:
	return _model != null and _mode != 5

## Gilberto (o quien sea) le pega al peaton.
func take_hit(dmg: float, from: Vector3, heavy := false) -> void:
	if not can_be_hit():
		return
	var away := global_position - from
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else Vector3(-sin(yaw), 0.0, -cos(yaw)) * -1.0
	hp -= dmg * (1.5 if heavy else 1.0)
	_kb = away * (3.2 if heavy else 1.8)
	_free_token()
	Wanted.report("hit_cop" if is_cop() else "punch", global_position, self)
	if hp <= 0.0:
		Wanted.report("ko", global_position, self)
		_start_ko(away)
		_witness(self)
		return
	if _mode == 3 and hp < max_hp * 0.3 and rng.randf() < 0.7:
		_mode = 4                                   # ya no aguanta: se asusta
	elif is_cop():
		_mode = 3
	elif _mode != 3 and _mode != 4:
		if _fight_ok and hp >= max_hp * 0.3 and rng.randf() < aggr:
			_mode = 3
		else:
			_mode = 4
	_enter("hurt", 0.55)
	if _mode == 3:
		_say(ANGRY_SAYS[rng.randi() % ANGRY_SAYS.size()] if rng.randf() < 0.6 else HURT_SAYS[rng.randi() % HURT_SAYS.size()])
	else:
		_say(HURT_SAYS[rng.randi() % HURT_SAYS.size()] if rng.randf() < 0.5 else SCARED_SAYS[rng.randi() % SCARED_SAYS.size()])
	_witness(self)

static func nearest(pos: Vector3, radius: float) -> Pedestrian:
	var best: Pedestrian = null
	var bd := radius
	for p in active:
		var ped := p as Pedestrian
		if ped == null or not ped.can_be_hit():
			continue
		var d := ped.global_position.distance_to(pos)
		if d < bd:
			bd = d
			best = ped
	return best

## Burlarse cerca de alguien: se enoja (segun su caracter) o se queda mirando.
static func provoke_near(pos: Vector3, radius: float) -> void:
	for p in active:
		var ped := p as Pedestrian
		if ped == null or ped._model == null or (ped._mode != 0 and ped._mode != 2):
			continue
		if ped.global_position.distance_to(pos) > radius:
			continue
		if ped._fight_ok and ped.rng.randf() < ped.aggr:
			ped._anger()
		else:
			ped._gawk(pos)

## Cuando Gilberto muere o se sube al carro, se acaba la pelea.
static func calm_all() -> void:
	for p in active:
		var ped := p as Pedestrian
		if ped != null and ped._mode >= 3:
			ped._calm()

static func _witness(src: Pedestrian) -> void:
	var now := Time.get_ticks_msec()
	if now < _witness_next:
		return
	_witness_next = now + 2500
	for p in active:
		var o := p as Pedestrian
		if o == null or o == src or o._model == null or (o._mode != 0 and o._mode != 2):
			continue
		if o.global_position.distance_to(src.global_position) > 14.0:
			continue
		var r := o.rng.randf()
		if r < 0.2 * o.aggr and o._fight_ok:
			o._anger()
		elif r < 0.6:
			o._scare()
		else:
			o._gawk(src.global_position)

func _anger() -> void:
	_mode = 3
	_say(ANGRY_SAYS[rng.randi() % ANGRY_SAYS.size()])
	_enter("chase", 0.0)

func _scare() -> void:
	_mode = 4
	_say(SCARED_SAYS[rng.randi() % SCARED_SAYS.size()])
	_enter("run", rng.randf_range(3.0, 5.0))

func _gawk(at: Vector3) -> void:
	_look_at = at
	_mode = 2
	_mode_t = rng.randf_range(1.2, 2.4)
	_react_cd = 4.0
	_set_anim_speed(0.0)
	if rng.randf() < 0.4:
		_say(SHOCK_SAYS[rng.randi() % SHOCK_SAYS.size()])

func _calm() -> void:
	if _gun != null:
		_gun.visible = false
	_free_token()
	if _ko_tween:
		_ko_tween.kill()
	rotation.x = 0.0
	_lift = 0.0
	_kb = Vector3.ZERO
	_fs = ""
	if _anim != null:
		_anim.play("walk", 0.25)
	_end_reaction()

func _free_token() -> void:
	if _has_token:
		_has_token = false
		attackers = maxi(attackers - 1, 0)

func _say(txt: String, dur := 1.9) -> void:
	if _model == null:
		return
	if _bubble == null:
		_bubble = Label3D.new()
		_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_bubble.pixel_size = 0.0045
		_bubble.font_size = 44
		_bubble.outline_size = 12
		_bubble.modulate = Color(1.0, 0.95, 0.7)
		_bubble.outline_modulate = Color(0, 0, 0, 0.95)
		_bubble.position = Vector3(0, 2.3, 0)
		_bubble.visibility_range_end = 28.0
		add_child(_bubble)
	_bubble.text = txt
	_bubble.visible = true
	_bubble_t = dur

## Cambia de sub-estado de la pelea y pone la animacion que le toca.
func _enter(fs: String, t: float) -> void:
	_fs = fs
	_fs_t = t
	if _anim == null:
		return
	match fs:
		"chase":
			_anim.play("walk", 0.2, 2.6)
		"run":
			_anim.play("walk", 0.2, 3.2)
		"wait", "recover":
			_anim.play("fight/fight_b", 0.2, 0.0)        # postura de guardia (congelada)
		"hurt":
			_anim.play("fight/hit", 0.05, 2.0)
			_anim.seek(0.2, true)

func _ground(extra := 0.0) -> void:
	global_position.y = Ground.h(global_position.x, global_position.z) + 0.14 + _lift + extra

func _face(to: Vector3, delta: float, rate := 9.0) -> void:
	yaw = lerp_angle(yaw, atan2(-to.x, -to.z), clampf(rate * delta, 0.0, 1.0))
	rotation.y = yaw

func _forward() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))

## true = la pelea controla el movimiento este cuadro.
func _fight_tick(delta: float) -> bool:
	if _kb.length() > 0.05:                                 # empujon del golpe
		global_position += _kb * delta
		_kb = _kb.lerp(Vector3.ZERO, clampf(8.0 * delta, 0.0, 1.0))
		_ground()
	var pl: PlayerChar = world_ref.player if world_ref != null else null
	if _mode == 5:
		return _tick_down(delta)
	if pl == null or pl.dead or world_ref.in_veh():
		_calm()
		return false
	if _mode == 4:
		return _tick_scared(delta, pl)
	return _tick_fight(delta, pl)

func _tick_fight(delta: float, pl: PlayerChar) -> bool:
	var to := pl.global_position - global_position
	to.y = 0.0
	var d := to.length()
	if d > GIVE_UP_DIST:
		_calm()
		return false
	_fs_t -= delta
	if _fs != "hurt":
		_face(to, delta)
	match _fs:
		"hurt":
			if _fs_t <= 0.0:
				_enter("chase", 0.0)
		"chase":
			if d > ENGAGE:
				if not _has_token and attackers >= MAX_ATTACKERS and d < 3.2:
					_enter("wait", rng.randf_range(0.6, 1.4))
				else:
					global_position += _forward() * minf(CHASE_SPEED * delta, maxf(d - ENGAGE * 0.9, 0.0))
					_ground()
			elif _has_token or attackers < MAX_ATTACKERS:
				_start_attack()
			else:
				_enter("wait", rng.randf_range(0.6, 1.4))
		"wait":
			if _fs_t <= 0.0 or attackers < MAX_ATTACKERS:
				_enter("chase", 0.0)
		"recover":
			if _fs_t <= 0.0:
				_enter("chase", 0.0)
		"attack":
			_atk_clock += delta * ATK_SPEED
			var def: Dictionary = FightAnims.ATTACKS[_atk_name]
			var hits: Array = def["hits"]
			if d > ENGAGE and _atk_clock < float(hits[0]):      # pequeño paso para alcanzarlo
				global_position += _forward() * 1.6 * delta
				_ground()
			while _atk_done < hits.size() and _atk_clock >= float(hits[_atk_done]):
				_atk_done += 1
				_land_hit(pl, d, def)
			if _atk_clock >= float(def["to"]):
				_free_token()
				_enter("recover", rng.randf_range(0.5, 1.2))
	return true

func _start_attack() -> void:
	if not _has_token:
		_has_token = true
		attackers += 1
	_atk_name = "fight_a" if rng.randf() < 0.6 else "fight_b"
	var def: Dictionary = FightAnims.ATTACKS[_atk_name]
	_atk_clock = float(def["from"])
	_atk_done = 0
	_enter("attack", 99.0)
	_anim.play("fight/" + _atk_name, 0.1, ATK_SPEED)
	_anim.seek(_atk_clock, true)

func _land_hit(pl: PlayerChar, d: float, def: Dictionary) -> void:
	var to := pl.global_position - global_position
	to.y = 0.0
	if d > REACH or to.length() < 0.01 or _forward().dot(to.normalized()) < 0.5:
		return                                              # fallo: Gilberto se movio
	var dm: Array = def["dmg"]
	pl.take_damage(rng.randf_range(float(dm[0]), float(dm[1])), global_position)

func _tick_scared(delta: float, pl: PlayerChar) -> bool:
	_fs_t -= delta
	if _fs == "hurt":
		if _fs_t <= 0.0:
			_enter("run", rng.randf_range(3.0, 5.0))
		return true
	var away := global_position - pl.global_position
	away.y = 0.0
	if away.length() < 0.1:
		away = _forward()
	_face(away, delta, 10.0)
	global_position += _forward() * FLEE_SPEED * delta
	_ground()
	if _fs_t <= 0.0 or away.length() > 30.0:
		_calm()
		return false
	return true

# --- noqueado: sale girando, cae, se queda tirado unos segundos y se levanta asustado ---
func _start_ko(away: Vector3) -> void:
	_mode = 5
	_free_token()
	_kb = Vector3.ZERO
	yaw = atan2(-away.x, -away.z)                           # el empujon lo lanza alejandose de Gilberto
	rotation.y = yaw
	_fs = "spin"
	_fs_t = 1.25
	_anim.play("fight/shove", 0.08, 1.4)
	if rng.randf() < 0.7:
		_say(HURT_SAYS[rng.randi() % HURT_SAYS.size()], 1.4)

func _tick_down(delta: float) -> bool:
	_fs_t -= delta
	match _fs:
		"spin":
			if _fs_t <= 0.0:
				var a: Animation = _anim.get_animation("fight/shove")
				var ti := -1
				for i in a.get_track_count():
					if a.track_get_type(i) == Animation.TYPE_POSITION_3D and String(a.track_get_path(i)).ends_with("Hips"):
						ti = i
						break
				if ti >= 0:                                 # el modelo avanzo ~2 m girando: se queda donde termino
					var dd := a.position_track_interpolate(ti, 1.75) - a.position_track_interpolate(ti, 0.0)
					global_position += global_transform.basis * Vector3(-dd.x, 0.0, -dd.z)
				_ground()
				_anim.play("fight/hit", 0.15, 0.0)
				_anim.seek(0.9, true)
				_fs = "down"
				_fs_t = rng.randf_range(6.0, 9.0)
				if _ko_tween:
					_ko_tween.kill()
				_ko_tween = create_tween().set_parallel(true)
				_ko_tween.tween_property(self, "rotation:x", PI * 0.5, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				_ko_tween.tween_property(self, "_lift", 0.17, 0.3)
		"down":
			_ground()
			if _fs_t <= 0.0:
				_fs = "rise"
				_fs_t = 0.7
				if _ko_tween:
					_ko_tween.kill()
				_ko_tween = create_tween().set_parallel(true)
				_ko_tween.tween_property(self, "rotation:x", 0.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				_ko_tween.tween_property(self, "_lift", 0.0, 0.6)
		"rise":
			_ground()
			if _fs_t <= 0.0:
				hp = max_hp * 0.5
				_mode = 4                                   # se levanta y sale corriendo
				_say(SCARED_SAYS[rng.randi() % SCARED_SAYS.size()])
				_enter("run", rng.randf_range(3.5, 5.0))
	return true
