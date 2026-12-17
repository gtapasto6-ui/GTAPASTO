class_name Traffic
extends AnimatableBody3D
## Carro de trafico que sigue las calles reales (carril derecho) y frena si hay algo delante.

var net: RoadNet
var prev: Vector2i
var cur: Vector2i
var nxt: Vector2i
var rng: RandomNumberGenerator
var speed := 0.0
var max_speed := 8.0
var yaw := 0.0
var obstacles: Array = []      # nodos a evitar (jugador, carro del jugador, otros carros)
var focus: Node3D              # para apagar los carros lejanos
var parts: Dictionary
var _target := Vector3.ZERO
var _horn: AudioStreamPlayer3D
var _honk_cd := 0.0
var _blocked_t := 0.0
var _reply_t := 0.0
var _hurry_t := 0.0
var _heard := false
var damage: CarDamage
var model_id := ""
var is_bus := false
var driver: Rider
var _stun := 0.0
var _wreck_t := 0.0
var _drv_cd := 0.0
var _far_cd := 0.0
var _red_wait_t := 0.0
var is_emergency := false
static var drivers_active := 0
static var glb_preloaded_count := 0
static var glb_lazy_count := 0
static var _veh_glb_frame := -1
static var _veh_glb_in_frame := 0
const MAX_VEH_GLB_PER_FRAME := 1
const DRIVER_SHOW := 62.0
const MAX_DRIVERS := 14
static var _horn_wav: AudioStreamWAV

var _pending_glb_id := ""
var _col_shape: CollisionShape3D

static func _can_spawn_veh_glb_this_frame() -> bool:
	var f := Engine.get_process_frames()
	if f != _veh_glb_frame:
		_veh_glb_frame = f
		_veh_glb_in_frame = 0
	return _veh_glb_in_frame < MAX_VEH_GLB_PER_FRAME

static func _consume_veh_glb_slot() -> void:
	var f := Engine.get_process_frames()
	if f != _veh_glb_frame:
		_veh_glb_frame = f
		_veh_glb_in_frame = 0
	_veh_glb_in_frame += 1

## Pito corto de dos tonos (se genera una sola vez y lo comparten todos los carros).
static func _make_horn() -> AudioStreamWAV:
	if _horn_wav != null:
		return _horn_wav
	var rate := 22050
	var n := int(rate * 0.5)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var tt := float(i) / rate
		var env := minf(tt / 0.02, 1.0) * clampf((0.5 - tt) / 0.08, 0.0, 1.0)
		var s := (sin(TAU * 420.0 * tt) + 0.8 * sin(TAU * 530.0 * tt) + 0.25 * sin(TAU * 840.0 * tt)) * 0.3 * env
		bytes.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 30000.0))
	var wv := AudioStreamWAV.new()
	wv.format = AudioStreamWAV.FORMAT_16_BITS
	wv.mix_rate = rate
	wv.stereo = false
	wv.data = bytes
	_horn_wav = wv
	return wv

func _honk() -> void:
	if _horn == null:
		_horn = AudioStreamPlayer3D.new()
		_horn.stream = _make_horn()
		_horn.unit_size = 10.0
		_horn.max_distance = 90.0
		_horn.volume_db = -3.0
		add_child(_horn)
	_horn.pitch_scale = rng.randf_range(0.88, 1.18)
	_horn.play()
	_honk_cd = rng.randf_range(5.0, 9.0)

func setup(net_: RoadNet, start: Vector2i, rng_: RandomNumberGenerator, col: Color, taxi: bool, bus := false, mid_ := "") -> void:
	net = net_
	rng = rng_
	cur = start
	prev = start
	nxt = net.next_node(start, start, rng)
	max_speed = rng.randf_range(5.0, 7.5) if bus else rng.randf_range(6.0, 11.0)
	sync_to_physics = false   # con true se perdia el movimiento: carros trabados y temblando
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.5, 2.4, 7.4) if bus else Vector3(2.0, 1.3, 4.3)
	cs.position.y = 1.3 if bus else 0.75
	parts = {}
	_pending_glb_id = ""
	if not bus and mid_ != "":
		if OS.has_feature("android"):
			# En Android diferimos la carga del .glb de trafico (max 1/frame al acercarse) para evitar bloqueo en 92%->100%
			_pending_glb_id = mid_
			glb_lazy_count += 1
		else:
			parts = CarModel.build_glb(self, mid_, true)
			if not parts.is_empty():
				model_id = mid_
				glb_preloaded_count += 1
				var d := VehicleModels.dims(mid_)
				box.size = Vector3(maxf(d.x, 0.9), d.y * 0.85, d.z)
				cs.position.y = 0.1 + box.size.y * 0.5
	if parts.is_empty():
		parts = CarModel.build_bus(self, col) if bus else CarModel.build(self, col, taxi, false)
	for g in find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		gi.visibility_range_end = 135.0
		if GraphicsProfiles.level <= 1:
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	CarModel.add_contact_shadow(self, Vector2(1.25, 1.65) if bus else Vector2(1.0, 1.0))
	cs.shape = box
	_col_shape = cs
	add_child(cs)
	is_bus = bus
	damage = CarDamage.new()
	add_child(damage)
	damage.setup(self, parts["body"], box.size.z)
	damage.armor = 2.2 if bus else 1.0
	damage.exploded.connect(_on_exploded)
	var p := net.pos(cur)
	var q := net.pos(nxt)
	var d := (q - p).normalized()
	yaw = atan2(-d.x, -d.y)
	rotation.y = yaw
	position = Vector3(p.x, Ground.h(p.x, p.y), p.y)
	_drv_cd = rng.randf_range(0.0, 0.6)
	_far_cd = rng.randf_range(0.0, 0.25)
	_pick_target()

func _upgrade_to_glb() -> void:
	var mid := _pending_glb_id
	_pending_glb_id = ""
	if mid == "" or is_bus:
		return
	var new_parts := CarModel.build_glb(self, mid, true)
	if new_parts.is_empty():
		return
	var old_body = parts.get("body")
	if is_instance_valid(old_body):
		(old_body as Node).queue_free()
	for r in parts.get("roll", []):
		if is_instance_valid(r):
			var p := (r as Node).get_parent()
			if is_instance_valid(p) and p != self:
				p.queue_free()
	parts = new_parts
	model_id = mid
	for g in (parts["body"] as Node).find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		gi.visibility_range_end = 135.0
		if GraphicsProfiles.level <= 1:
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _col_shape != null and _col_shape.shape is BoxShape3D:
		var d := VehicleModels.dims(mid)
		var b := _col_shape.shape as BoxShape3D
		b.size = Vector3(maxf(d.x, 0.9), d.y * 0.85, d.z)
		_col_shape.position.y = 0.1 + b.size.y * 0.5
	if damage != null:
		damage.body = parts["body"]

func _lane_point(a: Vector2i, b: Vector2i) -> Vector3:
	var pa := net.pos(a)
	var pb := net.pos(b)
	var d := (pb - pa).normalized()
	var hw := net.hw_of(a, b)
	var off := minf(maxf(hw, 1.5) * 0.5, 2.2)
	var right := Vector2(-d.y, d.x)
	var p := pb + right * off
	return Vector3(p.x, Ground.h(p.x, p.y), p.y)

func _pick_target() -> void:
	_target = _lane_point(cur, nxt)

func _physics_process(delta: float) -> void:
	if not visible and _far_cd > 0.0:
		_far_cd -= delta
		return
	var fd := 0.0
	if focus != null:
		fd = focus.global_position.distance_to(global_position)
	if fd > 450.0:
		visible = false
		_drop_driver()
		_far_cd = 0.25
		return
	visible = true
	if _pending_glb_id != "" and fd < 135.0 and _can_spawn_veh_glb_this_frame():
		_consume_veh_glb_slot()
		_upgrade_to_glb()
	_drv_cd -= delta
	if _drv_cd <= 0.0:
		_drv_cd = 0.6
		_driver_lod(fd)
	if damage.wrecked:
		speed = move_toward(speed, 0.0, 20.0 * delta)
		_wreck_t += delta
		_drop_driver()
		if _wreck_t > 50.0 and fd > 90.0:
			queue_free()
		return
	_stun = maxf(_stun - delta, 0.0)
	var to := _target - global_position
	to.y = 0.0
	if to.length() < 3.0:
		var n2 := net.next_node(cur, nxt, rng)
		prev = cur
		cur = nxt
		nxt = n2
		_pick_target()
		to = _target - global_position
		to.y = 0.0
	var want := atan2(-to.x, -to.z)
	var diff := absf(angle_difference(yaw, want))
	yaw = lerp_angle(yaw, want, clampf(3.0 * delta, 0.0, 1.0))
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var target_speed := max_speed * clampf(1.2 - diff * 1.2, 0.25, 1.0)
	# Respetar semaforos funcionales en rojo (con valvula anti-bloqueo de 20 s y prioridad emergencias)
	if not is_emergency and TrafficLights.instance != null:
		var p2 := Vector2(global_position.x, global_position.z)
		var f2 := Vector2(fwd.x, fwd.z)
		if TrafficLights.instance.should_stop_vehicle(p2, f2) and _red_wait_t < 20.0:
			target_speed = 0.0
			_red_wait_t += delta
		else:
			_red_wait_t = maxf(_red_wait_t - delta * 2.0, 0.0)
	if _stun > 0.0:
		target_speed = 0.0
	elif damage.health < 40.0:
		target_speed *= 0.5
	var blocked := false
	var pc: PlayerCar = null
	for o in obstacles:
		if o == self or not is_instance_valid(o) or not (o as Node3D).visible:
			continue
		if o is PlayerCar:
			pc = o
		var v: Vector3 = (o as Node3D).global_position - global_position
		v.y = 0.0
		var dist := v.length()
		if dist < 13.0 and dist > 0.1 and v.normalized().dot(fwd) > 0.8:
			target_speed = 0.0 if dist < 9.0 else target_speed * 0.4
			if dist < 9.0:
				blocked = true
	# peatones delante en mi carril: frena para no atropellarlos
	for pd in Pedestrian.active:
		if not is_instance_valid(pd):
			continue
		var pv: Vector3 = (pd as Node3D).global_position - global_position
		pv.y = 0.0
		var along := pv.dot(fwd)
		if along > 0.5 and along < 10.0 and (pv - fwd * along).length() < 1.7:
			target_speed = 0.0 if along < 6.0 else minf(target_speed, max_speed * 0.35)
	# reacciones al pito del jugador y al estorbo
	_honk_cd -= delta
	_blocked_t = _blocked_t + delta if blocked else maxf(_blocked_t - delta, 0.0)
	if _blocked_t > 3.0 and _honk_cd <= 0.0:
		_blocked_t = 0.0
		_honk()
	var horn_on := pc != null and pc.horn.playing and pc.global_position.distance_to(global_position) < 25.0
	if horn_on and not _heard:
		_heard = true
		if _honk_cd <= 0.0 and rng.randf() < 0.5:
			_reply_t = rng.randf_range(0.3, 0.9)             # le responde el pito
		if (pc.global_position - global_position).dot(fwd) < -1.0:
			_hurry_t = 3.0                                   # el pito viene de atras: se apura
	elif not horn_on:
		_heard = false
	if _reply_t > 0.0:
		_reply_t -= delta
		if _reply_t <= 0.0:
			_honk()
	if _hurry_t > 0.0:
		_hurry_t -= delta
		if not blocked:
			target_speed = minf(target_speed * 1.35, max_speed * 1.4)
	speed = move_toward(speed, target_speed, (14.0 if target_speed < speed else 4.0) * delta)
	var gp := global_position + fwd * speed * delta
	var hf := Ground.h(gp.x + fwd.x * 2.2, gp.z + fwd.z * 2.2)
	var hb := Ground.h(gp.x - fwd.x * 2.2, gp.z - fwd.z * 2.2)
	global_transform = Transform3D(Basis.from_euler(Vector3(atan2(hf - hb, 4.4), yaw, 0.0)), Vector3(gp.x, (hf + hb) * 0.5, gp.z))
	for r in parts["roll"]:
		(r as Node3D).rotation.x -= speed * delta / 0.34

# ---------------------------------------------------------------- choques y conductor
func take_crash(impact: float, pos: Vector3, dir_in: Vector3) -> void:
	damage.crash(pos, -dir_in, impact * 0.8)
	_stun = 2.5
	if _honk_cd <= 0.0 or true:
		_honk()

func _on_exploded(pos: Vector3) -> void:
	_drop_driver()
	speed = 0.0
	var w := get_parent()
	if w != null and w.has_method("explosion_at"):
		w.explosion_at(pos, 7.0)

func _driver_lod(fd: float) -> void:
	if is_bus or damage.wrecked or model_id == "":
		return
	if driver == null and fd < DRIVER_SHOW and drivers_active < MAX_DRIVERS:
		if not Pedestrian.can_spawn_char_this_frame():
			return
		var ids: Array = Pedestrian.MODELS
		var did: String = ids[rng.randi() % ids.size()]
		var path := "res://models/peatones/%s.glb" % did
		if not ResourceLoader.exists(path):
			return
		Pedestrian.consume_char_spawn_slot()
		driver = Rider.new()
		driver.model_path = path
		add_child(driver)
		driver.sit_static(model_id)
		drivers_active += 1
	elif driver != null and fd > DRIVER_SHOW + 25.0:
		_drop_driver()

func _drop_driver() -> void:
	if driver != null:
		driver.queue_free()
		driver = null
		drivers_active = maxi(drivers_active - 1, 0)

func _exit_tree() -> void:
	if driver != null:
		drivers_active = maxi(drivers_active - 1, 0)
