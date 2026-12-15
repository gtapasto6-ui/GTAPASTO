class_name PlayerChar
extends CharacterBody3D
## Gilberto a pie. Clic derecho: modo pelea / guardia (mira al frente y bloquea). Clic izquierdo: golpe. F: burlarse.
## Tiene vida (health). Los peatones le pegan; si llega a 0 muere y el mundo lo manda al Hospital Civil.

signal damaged(amount: float)
signal died

const WALK := 2.4
const RUN := 6.5
const JUMP := 6.5
const GRAVITY := 20.0
# velocidad (m/s) a la que cada animacion se ve natural
const NATURAL := {"walk": 1.0, "run": 4.3, "back": 0.9, "left": 1.3, "right": 1.3, "guard": 1.0}
const LOOPS := ["idle", "walk", "run", "back", "left", "right", "guard"]

# --- combate ---
const MAX_HEALTH := 100.0
const BOX_SPEED := 1.8        # velocidad de la animacion de golpe
const BOX_HIT_T := 0.95       # segundo de la animacion "box" en que el puno conecta
const BOX_END_T := 1.75       # se corta el golpe aqui (la animacion completa dura 3.5 s)
const PUNCH_REACH := 2.0
const REGEN_DELAY := 7.0      # sin recibir golpes durante esto, la vida se recupera sola...
const REGEN_CAP := 0.5        # ...hasta la mitad (como GTA)
const REGEN_RATE := 3.0       # puntos por segundo

var health := MAX_HEALTH
var dead := false
var guarding := false
var hurt_t := 0.0
var model: Node3D
var anim: AnimationPlayer
var current := ""
var action := ""
var _hit_done := false
var _since_hit := 99.0
var _combo := 0
var _combo_t := 0.0
var _fall_tween: Tween

func _ready() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	model = Node3D.new()
	add_child(model)
	var g: Node3D = load("res://models/gilberto.glb").instantiate()
	g.rotation.y = PI
	model.add_child(g)
	PedMaterials.solidify(g)                            # cuerpo opaco, pelo recortado (sin transparencias)
	anim = g.find_children("*", "AnimationPlayer", true, false)[0]
	for n in anim.get_animation_list():
		anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR if n in LOOPS else Animation.LOOP_NONE
	var skels := g.find_children("*", "Skeleton3D", true, false)
	if not skels.is_empty():
		FightAnims.attach(anim, skels[0], "idle")      # agrega "fight/hit", etc.
	anim.animation_finished.connect(func(_n): action = ""; current = "")
	_play("idle")

func _play(n: String, speed := 1.0, from := 0.0) -> void:
	if current != n:
		current = n
		anim.play(n, 0.18)
		if from > 0.0:
			anim.seek(from)
	anim.speed_scale = speed

func facing() -> Vector3:
	return Vector3(-sin(model.rotation.y), 0.0, -cos(model.rotation.y))

# ---------------------------------------------------------------- combate
## Un peaton (o lo que sea) le pega a Gilberto.
func take_damage(amount: float, from_pos: Vector3) -> void:
	if dead:
		return
	var dmg := amount
	var to := from_pos - global_position
	to.y = 0.0
	if guarding and to.length() > 0.05 and facing().dot(to.normalized()) > 0.25:
		dmg *= 0.3                                  # guardia arriba: bloquea casi todo
	health = maxf(health - dmg, 0.0)
	_since_hit = 0.0
	damaged.emit(dmg)
	if health <= 0.0:
		_die()
		return
	if dmg >= 3.0:
		hurt_t = 0.45
		action = ""

func _die() -> void:
	dead = true
	action = ""
	hurt_t = 0.0
	anim.play("fight/hit", 0.1)
	anim.seek(0.9, true)
	anim.speed_scale = 0.0
	current = "fight/hit"
	if _fall_tween:
		_fall_tween.kill()
	_fall_tween = create_tween().set_parallel(true)
	_fall_tween.tween_property(model, "rotation:x", PI * 0.5, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_fall_tween.tween_property(model, "position:y", 0.16, 0.45)
	died.emit()

## Despierta en el hospital con la vida completa.
func revive() -> void:
	if _fall_tween:
		_fall_tween.kill()
	dead = false
	health = MAX_HEALTH
	hurt_t = 0.0
	action = ""
	model.rotation.x = 0.0
	model.position.y = 0.0
	current = ""
	_play("idle")

func _punch() -> void:
	var best: Pedestrian = null
	var bd := PUNCH_REACH
	var fwd := facing()
	for p in Pedestrian.active:
		var ped := p as Pedestrian
		if ped == null or not ped.can_be_hit():
			continue
		var to := ped.global_position - global_position
		to.y = 0.0
		var d := to.length()
		if d < bd and (d < 0.7 or to.normalized().dot(fwd) > 0.3):
			bd = d
			best = ped
	if best == null:
		return
	_combo = _combo + 1 if _combo_t > 0.0 else 1
	_combo_t = 1.6
	best.take_hit(randf_range(13.0, 19.0), global_position, _combo % 3 == 0)

func _autoface() -> void:
	var p := Pedestrian.nearest(global_position, 2.4)
	if p != null:
		var to := p.global_position - global_position
		model.rotation.y = atan2(-to.x, -to.z)

func _physics_process(delta: float) -> void:
	if dead:
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
		move_and_slide()
		return
	hurt_t = maxf(hurt_t - delta, 0.0)
	_combo_t = maxf(_combo_t - delta, 0.0)
	_since_hit += delta
	if _since_hit > REGEN_DELAY and health < MAX_HEALTH * REGEN_CAP:
		health = minf(health + REGEN_RATE * delta, MAX_HEALTH * REGEN_CAP)
	var yaw := 0.0
	var rig = get_parent().get("rig")
	if rig != null:
		yaw = rig.yaw
	var input := Input.get_vector("left", "right", "forward", "back")
	var dir := Basis(Vector3.UP, yaw) * Vector3(input.x, 0, input.y)
	var fighting := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	guarding = fighting
	var running := Input.is_action_pressed("run") and not fighting
	var speed := RUN if running else WALK
	if hurt_t > 0.0:
		speed *= 0.5
	if is_on_floor() and hurt_t <= 0.0:
		if action == "" and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			action = "box"
			_hit_done = false
			if not fighting:
				_autoface()
		elif action == "" and Input.is_physical_key_pressed(KEY_F):
			action = "taunt"
			Pedestrian.provoke_near(global_position, 5.0)     # burlarse enoja (o asusta) a los de al lado
	if action != "" and input != Vector2.ZERO:
		action = ""
	if action == "box" and current == "box":
		var t := anim.current_animation_position
		if not _hit_done and t >= BOX_HIT_T:
			_hit_done = true
			_punch()
		if t >= BOX_END_T:
			action = ""
			current = ""
	velocity.x = lerpf(velocity.x, dir.x * speed, 14.0 * delta)
	velocity.z = lerpf(velocity.z, dir.z * speed, 14.0 * delta)
	if is_on_floor():
		velocity.y = 0.0
		if Input.is_action_just_pressed("jump"):
			velocity.y = JUMP
			action = ""
	else:
		velocity.y -= GRAVITY * delta
	if fighting:
		model.rotation.y = lerp_angle(model.rotation.y, yaw, 12.0 * delta)
	elif dir.length() > 0.1:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-dir.x, -dir.z), 12.0 * delta)
	move_and_slide()
	var hs := Vector2(velocity.x, velocity.z).length()
	if hurt_t > 0.0 and is_on_floor():
		_play("fight/hit", 2.0, 0.2)
	elif not is_on_floor() and absf(velocity.y) > 1.5:
		_play("jump", 2.2, 2.8)
	elif action != "":
		_play(action, BOX_SPEED if action == "box" else 1.0)
	elif hs < 0.2:
		_play("guard" if fighting else "idle", 0.0 if fighting else 1.0)
	else:
		var n := "run" if running else "walk"
		if fighting:
			if absf(input.x) > absf(input.y):
				n = "left" if input.x < 0.0 else "right"
			else:
				n = "back" if input.y > 0.0 else "guard"
		_play(n, hs / NATURAL[n])
