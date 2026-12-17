class_name PlayerCar
extends CharacterBody3D
## Taxi jugable. W/S acelerar-frenar, A/D girar, Espacio freno de mano (derrape), H pito.

const MAX_SPEED := 32.0     # ~115 km/h
const MAX_REVERSE := 9.0
const ACCEL := 7.0
const BRAKE := 34.0
const TURN := 2.2
const GRAVITY := 22.0

var driving := false
var speed := 0.0
var vel := Vector3.ZERO
var parts: Dictionary
var steer_vis := 0.0
var engine: AudioStreamPlayer
var horn: AudioStreamPlayer
var smoke: CPUParticles3D
var damage: CarDamage
var _ko_imp := 0.0
var _ko_n := Vector3.ZERO
var _ko_p := Vector3.ZERO

var _last_speed := 0.0
var _acc := 0.0
var model_id := "taxi_spark"
var rider: Rider
var col_shape: CollisionShape3D
var lights: Array = []
var visual: Array = []
var half := Vector2(1.0, 2.15)     # medio ancho y medio largo, para no meterse en paredes

func _ready() -> void:
	# pegado al suelo: sube bordillos y cuestas sin brincar ni quedarse trabado
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	floor_snap_length = 0.7
	floor_max_angle = deg_to_rad(52.0)
	floor_stop_on_slope = false
	floor_constant_speed = false
	floor_block_on_wall = false
	max_slides = 6
	col_shape = CollisionShape3D.new()
	col_shape.shape = _hull(2.0, 1.3, 4.3)
	add_child(col_shape)
	for x in [-0.65, 0.65]:
		var sp := SpotLight3D.new()
		sp.position = Vector3(x, 0.75, -2.2)
		sp.spot_range = 45.0
		sp.spot_angle = 32.0
		sp.light_energy = 3.0
		sp.visible = false
		sp.add_to_group("headlights")
		add_child(sp)
		lights.append(sp)
	engine = AudioStreamPlayer.new()
	engine.stream = _tone([55.0, 110.0, 165.0, 220.0, 330.0], [1.0, 0.5, 0.33, 0.25, 0.15], 0.35, true)
	engine.volume_db = -12.0
	add_child(engine)
	horn = AudioStreamPlayer.new()
	horn.stream = _tone([440.0, 554.0], [1.0, 0.8], 0.3, false)
	horn.volume_db = -6.0
	add_child(horn)
	smoke = CPUParticles3D.new()
	smoke.position = Vector3(0, 0.3, 2.0)
	smoke.amount = 24
	smoke.lifetime = 1.0
	smoke.emitting = false
	smoke.direction = Vector3(0, 1, 0.5)
	smoke.spread = 40.0
	smoke.initial_velocity_min = 1.0
	smoke.initial_velocity_max = 2.5
	smoke.gravity = Vector3(0, 0.5, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.35
	sm.height = 0.7
	sm.radial_segments = 6
	sm.rings = 3
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.85, 0.85, 0.85, 0.35)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = smat
	smoke.mesh = sm
	smoke.scale_amount_max = 2.2
	add_child(smoke)
	rider = Rider.new()
	add_child(rider)
	damage = CarDamage.new()
	add_child(damage)
	_apply_model(model_id)

## Cambia el vehiculo del jugador (id del catalogo VehicleModels).
func set_model(id: String) -> void:
	_apply_model(id)
	if driving:
		rider.sit(model_id)

func _apply_model(id: String) -> void:
	for n in visual:
		if is_instance_valid(n):
			n.queue_free()
	visual.clear()
	var before := get_children()
	parts = {}
	var len_z := 4.3
	var wid := 2.0
	var hgt := 1.0
	if VehicleModels.available(id):
		parts = CarModel.build_glb(self, id, false)
	if parts.is_empty():
		model_id = "procedural"
		parts = CarModel.build(self, Color(0.97, 0.78, 0.08), true, true)
		col_shape.shape = _hull(2.0, 1.3, 4.3)
		col_shape.position.y = 0.0
	else:
		model_id = id
		var d := VehicleModels.dims(id)
		len_z = d.z
		wid = d.x
		hgt = d.y
		col_shape.shape = _hull(maxf(wid, 0.9), hgt, len_z)
		col_shape.position.y = 0.0
	half = Vector2(maxf(wid, 0.9) * 0.5, len_z * 0.5)
	for c in get_children():
		if not (c in before):
			visual.append(c)
	for i in lights.size():
		(lights[i] as Node3D).position = Vector3((-1.0 if i == 0 else 1.0) * wid * 0.32, hgt * 0.5, -len_z * 0.5 - 0.05)
	if smoke != null:
		smoke.position = Vector3(0, 0.3, len_z * 0.5 - 0.1)
	if damage.vehicle == null:
		damage.setup(self, parts["body"], len_z)
	else:
		damage.rebind(parts["body"], len_z)
	if model_id != "procedural":
		damage.prewarm()

## Colision en forma de casco con esquinas biseladas abajo (como la trompa de un carro):
## sube bordillos y lomos del terreno sin engancharse como lo hacia la caja plana.
func _hull(wid: float, hgt: float, len_z: float) -> ConvexPolygonShape3D:
	var hx := wid * 0.5 * 0.97
	var hz := len_z * 0.5
	var top := maxf(hgt * 0.92, 1.0)
	var pts := PackedVector3Array()
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			pts.append(Vector3(sx * (hx - 0.18), 0.04, sz * (hz - 0.55)))
			pts.append(Vector3(sx * hx, 0.45, sz * hz))
			pts.append(Vector3(sx * hx, top * 0.7, sz * hz))
			pts.append(Vector3(sx * hx * 0.92, top, sz * (hz - 0.45)))
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	return sh

func _tone(freqs: Array, amps: Array, gain: float, noisy: bool) -> AudioStreamWAV:
	var rate := 22050
	var n := rate
	var bytes := PackedByteArray()
	bytes.resize((n + 32) * 2)
	for i in n:
		var t := float(i) / rate
		var s := 0.0
		for k in freqs.size():
			s += sin(TAU * freqs[k] * t) * amps[k]
		if noisy:
			s += (randf() - 0.5) * 0.25
		s = clampf(s * gain, -1.0, 1.0)
		bytes.encode_s16(i * 2, int(s * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = maxi(1, n - 4)
	return w

func set_driving(on: bool) -> void:
	driving = on
	if on:
		rider.sit(model_id)
	else:
		rider.hide_rider()
	if on:
		engine.play()
	else:
		engine.stop()
		horn.stop()

## Lanza rayos del centro al contorno del carro: si una pared quedo por dentro, lo saca.
## Asi no se mete en las casas al girar pegado a ellas ni queda trabado.
func _keep_out(flat: Vector3, delta: float) -> void:
	var space := get_world_3d().direct_space_state
	var hit_n := Vector3.ZERO
	for p in [Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(0, 1), Vector2(1, 1)]:
		var from := global_position + Vector3(0, 0.7, 0)
		var b := global_transform.basis
		var to: Vector3 = from + b.x * (p.x * (half.x + 0.05)) + b.z * (p.y * (half.y + 0.05))
		var q := PhysicsRayQueryParameters3D.create(from, to)
		q.exclude = [get_rid()]
		var r := space.intersect_ray(q)
		if r.is_empty() or not (r["collider"] is StaticBody3D):
			continue
		var n: Vector3 = r["normal"]
		if absf(n.y) > 0.5:
			continue
		n = Vector3(n.x, 0.0, n.z).normalized()
		var hp: Vector3 = r["position"]
		if n.dot(from - hp) < 0.0:
			n = -n
		var depth := (hp - to).dot(n)
		if depth > 0.0:
			global_position += n * (depth + 0.01)
			hit_n = n
	if hit_n == Vector3.ZERO:
		return
	var impact := -vel.dot(hit_n)
	if impact > _ko_imp:
		_ko_imp = impact
		_ko_n = hit_n
		_ko_p = global_position + hit_n * -half.y * 0.8
	if impact > 0.0:
		vel += hit_n * (impact + minf(impact * 0.2, 2.5))    # rebote suave
	# de refilon: el carro se acomoda solo siguiendo la pared
	if absf(flat.dot(hit_n)) < 0.75 and absf(speed) > 1.0:
		var t := (flat - hit_n * flat.dot(hit_n)).normalized()
		rotation.y = lerp_angle(rotation.y, atan2(-t.x, -t.z), 1.0 - exp(-5.0 * delta))

func _physics_process(delta: float) -> void:
	var fwd := -global_transform.basis.z
	var handbrake := driving and Input.is_action_pressed("jump")
	var thr := Input.get_axis("back", "forward") if driving else 0.0
	var power := clampf(0.45 + damage.health / 45.0 * 0.55, 0.45, 1.0)
	if damage.wrecked:
		thr = 0.0
		handbrake = false
		power = 0.0
	var braking := false
	if driving:
		if handbrake:
			speed = move_toward(speed, 0.0, 9.0 * delta)
			braking = true
		elif thr > 0.0:
			if speed < -0.5:
				speed = move_toward(speed, 0.0, BRAKE * delta)
				braking = true
			else:
				speed = move_toward(speed, MAX_SPEED * power, ACCEL * power * (1.2 - speed / MAX_SPEED) * delta)
		elif thr < 0.0:
			if speed > 0.5:
				speed = move_toward(speed, 0.0, BRAKE * delta)
				braking = true
			else:
				speed = move_toward(speed, -MAX_REVERSE, ACCEL * delta)
		else:
			speed = move_toward(speed, 0.0, 5.0 * delta)
		var steer := Input.get_axis("right", "left")
		steer_vis = lerpf(steer_vis, steer, 10.0 * delta)
		var rate := TURN * clampf(absf(speed) / 5.0, 0.0, 1.0) / (1.0 + absf(speed) / 45.0)
		if handbrake:
			rate *= 1.5
		# a mas velocidad el volante abre menos (no se vuelca ni trompea)
		var lim := 1.0 - 0.4 * clampf(absf(speed) / MAX_SPEED, 0.0, 1.0)
		rotation.y += steer_vis * lim * rate * signf(speed) * delta
		if Input.is_action_just_pressed("horn"):
			horn.play()
		if Input.is_action_just_released("horn"):
			horn.stop()
		engine.pitch_scale = 0.7 + absf(speed) / MAX_SPEED * 1.9 + maxf(thr, 0.0) * 0.15
	else:
		speed = move_toward(speed, 0.0, BRAKE * delta)
		steer_vis = lerpf(steer_vis, 0.0, 8.0 * delta)
	# El agarre solo frena el deslizamiento LATERAL; la velocidad hacia adelante va completa.
	# (Antes se mezclaba todo el vector y el carro no pasaba de ~9 km/h.)
	fwd = -global_transform.basis.z
	var flat := Vector3(fwd.x, 0.0, fwd.z).normalized()
	var side := vel - flat * vel.dot(flat)
	side *= exp(-(2.5 if handbrake else 11.0) * delta)
	vel = flat * speed + side
	var pre := vel
	_ko_imp = 0.0
	if is_on_floor():
		# sigue la pendiente sin perder velocidad horizontal
		var n := get_floor_normal()
		velocity = Vector3(vel.x, -(n.x * vel.x + n.z * vel.z) / n.y, vel.z)
	else:
		velocity = Vector3(vel.x, velocity.y - GRAVITY * delta, vel.z)
	move_and_slide()
	var hit_col: Object = null
	for i in get_slide_collision_count():
		var sc := get_slide_collision(i)
		var sn := sc.get_normal()
		if sn.y < 0.5:
			var hh := Vector3(sn.x, 0.0, sn.z).normalized()
			var im := -pre.dot(hh)
			if im > _ko_imp:
				_ko_imp = im
				_ko_n = hh
				_ko_p = sc.get_position()
				hit_col = sc.get_collider()
	_keep_out(flat, delta)
	_handle_impact(hit_col)
	_run_over()
	# solo los muros quitan velocidad
	for i in get_slide_collision_count():
		var wn := get_slide_collision(i).get_normal()
		if wn.y < 0.5:
			var h := Vector3(wn.x, 0.0, wn.z).normalized()
			if vel.dot(h) < 0.0:
				vel = vel.slide(h)
	speed = vel.dot(flat)
	# visual
	for s in parts["steer"]:
		(s as Node3D).rotation.y = steer_vis * 0.45
	for r in parts["roll"]:
		(r as Node3D).rotation.x -= speed * delta / 0.34
	var body: Node3D = parts["body"]
	var gp := global_position
	var hf := Ground.h(gp.x + fwd.x * 2.0, gp.z + fwd.z * 2.0)
	var hb := Ground.h(gp.x - fwd.x * 2.0, gp.z - fwd.z * 2.0)
	_acc = lerpf(_acc, (speed - _last_speed) / maxf(delta, 0.0001), 6.0 * delta)
	_last_speed = speed
	# cabeceo: pendiente + aceleracion (la trompa sube al acelerar y baja al frenar)
	var pitch := atan2(hf - hb, 4.0) + clampf(_acc * 0.0035, -0.05, 0.05)
	body.rotation.x = lerpf(body.rotation.x, pitch, 7.0 * delta)
	body.rotation.z = lerpf(body.rotation.z, -steer_vis * clampf(speed / MAX_SPEED, -1.0, 1.0) * 0.07, 5.0 * delta)
	var tm: StandardMaterial3D = parts["tail_mat"]
	tm.emission_energy_multiplier = 3.0 if (braking or (driving and absf(speed) < 0.3)) else 0.5
	var side_slip := absf(vel.cross(fwd).y)
	smoke.emitting = driving and side_slip > 5.0
	rider.rotation = Vector3(body.rotation.x, 0.0, body.rotation.z)   # se inclina con la carroceria

# ---------------------------------------------------------------- choques y atropellos
func _handle_impact(col: Object) -> void:
	var imp := _ko_imp
	if imp < 3.5:
		return
	_ko_imp = 0.0
	if col is Traffic or col is PoliceCar:
		var other: Node = col
		var dmg_self := 0.75
		if other is Traffic:
			(other as Traffic).take_crash(imp, _ko_p, -_ko_n)
			Wanted.report("crash", _ko_p)
		else:
			Wanted.report("hit_patrol", _ko_p)
			(other as PoliceCar).damage.crash(_ko_p, -_ko_n, imp * 0.6)
		damage.crash(_ko_p, _ko_n, imp * dmg_self)
	else:
		damage.crash(_ko_p, _ko_n, imp)
	var w: Node = get_parent()
	if driving and model_id == "moto" and imp > 8.0 and w.has_method("moto_crash"):
		w.moto_crash(imp)

func _run_over() -> void:
	if absf(speed) < 3.0 or not driving:
		return
	var inv := global_transform.affine_inverse()
	var dir := signf(speed)
	for p in Pedestrian.active:
		var ped := p as Pedestrian
		if ped == null or not ped.can_be_hit():
			continue
		var l: Vector3 = inv * ped.global_position
		var ahead := -l.z * dir
		if absf(l.x) < half.x + 0.3 and ahead > 0.0 and ahead < half.y + 0.45 and absf(l.y) < 2.2:
			ped.hit_by_car(vel, absf(speed))
			damage.dent(ped.global_position + Vector3(0, 0.7, 0), -global_transform.basis.z * dir, absf(speed) * 0.45)
			damage.damage(absf(speed) * 0.09)
			damage._play(CarDamage._snd_crash, -6.0, 0.7)
