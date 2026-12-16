class_name PoliceCar
extends AnimatableBody3D
## Patrulla: sale de lejos, sigue las calles (A*) hasta ti, te embiste, te cierra el paso y baja a 2 policias.
## Desde 3 estrellas los de adentro disparan. Luces rojo/azul y sirena.

const MODEL := "mazda_demio"
const SPEED_BY_LEVEL := [10.0, 12.0, 15.0, 18.0, 21.0, 24.0]

static var _siren: AudioStreamWAV

var w: Node
var wanted: Wanted
var speed := 0.0
var yaw := 0.0
var mode := "chase"            # chase | away
var damage: CarDamage
var parts: Dictionary
var _path := PackedVector2Array()
var _pi := 0
var _repath := 0.0
var _bar: Array = []
var _lights: Array = []
var _t := 0.0
var _deployed := false
var _shoot_cd := 2.0
var _away_t := 0.0
var _stuck_t := 0.0
var _audio: AudioStreamPlayer3D
var _hit_cd := 0.0

static func _siren_wav() -> AudioStreamWAV:
	if _siren != null:
		return _siren
	var rate := 22050
	var n := rate * 2
	var bytes := PackedByteArray()
	bytes.resize((n + 32) * 2)
	var ph := 0.0
	for i in n:
		var t := float(i) / rate
		var f := 700.0 + 450.0 * (0.5 - 0.5 * cos(TAU * t))      # sube y baja cada 2 s... (wail)
		ph += TAU * f / rate
		bytes.encode_s16(i * 2, int(clampf(sin(ph) * 0.35 + sin(ph * 2.0) * 0.1, -1.0, 1.0) * 26000.0))
	_siren = AudioStreamWAV.new()
	_siren.format = AudioStreamWAV.FORMAT_16_BITS
	_siren.mix_rate = rate
	_siren.stereo = false
	_siren.data = bytes
	_siren.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_siren.loop_begin = 0
	_siren.loop_end = maxi(1, n - 4)
	return _siren

func setup_police(world: Node, wn: Wanted, start: Vector2i) -> void:
	w = world
	wanted = wn
	sync_to_physics = false
	collision_layer = 1
	parts = CarModel.build_glb(self, MODEL, true)
	var box := BoxShape3D.new()
	var d := VehicleModels.dims(MODEL)
	box.size = Vector3(d.x, d.y * 0.85, d.z)
	var cs := CollisionShape3D.new()
	cs.shape = box
	cs.position.y = 0.1 + box.size.y * 0.5
	add_child(cs)
	_paint_police()
	damage = CarDamage.new()
	add_child(damage)
	damage.setup(self, parts["body"], d.z)
	damage.armor = 1.6
	damage.exploded.connect(func(_p): mode = "away"; speed = 0.0)
	_light_bar(d)
	var p: Vector2 = w.net_veh.pos(start)
	var nxt: Vector2i = w.net_veh.next_node(start, start, wanted.rng)
	var q: Vector2 = w.net_veh.pos(nxt)
	var dir := (q - p).normalized()
	yaw = atan2(-dir.x, -dir.y)
	rotation.y = yaw
	position = Vector3(p.x, Ground.h(p.x, p.y), p.y)
	_audio = AudioStreamPlayer3D.new()
	_audio.stream = _siren_wav()
	_audio.unit_size = 22.0
	_audio.max_distance = 170.0
	_audio.volume_db = -8.0
	add_child(_audio)
	_audio.play()

func _paint_police() -> void:
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.93, 0.94, 0.95)
	white.metallic = 0.2
	white.roughness = 0.3
	for n in (parts["body"] as Node3D).find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as BaseMaterial3D
			if m != null and (m.resource_name in ["body", "CarPaint"]):
				mi.set_surface_override_material(i, white)
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.05, 0.38, 0.16)
	green.roughness = 0.5
	var dm := VehicleModels.dims(MODEL)
	for sx in [-1.0, 1.0]:                       # franja verde en los costados
		var s := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.03, 0.2, dm.z * 0.62)
		s.mesh = bm
		s.material_override = green
		s.position = Vector3(sx * (dm.x * 0.5 - 0.005), 0.72, 0.0)
		add_child(s)

func _light_bar(d: Vector3) -> void:
	var base := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(0.9, 0.08, 0.28)
	base.mesh = bb
	var dk := StandardMaterial3D.new()
	dk.albedo_color = Color(0.05, 0.05, 0.06)
	base.material_override = dk
	base.position = Vector3(0, d.y + 0.04, -0.1)
	add_child(base)
	for i in 2:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1, 0.1, 0.1) if i == 0 else Color(0.1, 0.25, 1.0)
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 2.0
		var b := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(0.42, 0.12, 0.24)
		b.mesh = bx
		b.material_override = m
		b.position = Vector3((-0.23 if i == 0 else 0.23), d.y + 0.12, -0.1)
		add_child(b)
		_bar.append(m)
		var l := OmniLight3D.new()
		l.light_color = m.albedo_color
		l.omni_range = 12.0
		l.light_energy = 0.0
		l.position = b.position + Vector3(0, 0.5, 0)
		l.shadow_enabled = false
		add_child(l)
		_lights.append(l)

func stand_down() -> void:
	mode = "away"
	_away_t = 0.0

func _target_pos() -> Vector3:
	return (w.actor() as Node3D).global_position

func _physics_process(delta: float) -> void:
	_t += delta
	_hit_cd = maxf(_hit_cd - delta, 0.0)
	var on := int(_t * 7.0) % 2 == 0
	(_bar[0] as StandardMaterial3D).emission_energy_multiplier = 3.0 if on else 0.1
	(_bar[1] as StandardMaterial3D).emission_energy_multiplier = 0.1 if on else 3.0
	(_lights[0] as OmniLight3D).light_energy = 3.0 if on else 0.0
	(_lights[1] as OmniLight3D).light_energy = 0.0 if on else 3.0
	_audio.volume_db = -8.0 if mode == "chase" else -22.0
	if damage.wrecked:
		speed = move_toward(speed, 0.0, 16.0 * delta)
		_audio.stop()
		for l in _lights:
			l.light_energy = 0.0
		_away_t += delta
		if _away_t > 40.0 and global_position.distance_to(_target_pos()) > 70.0:
			queue_free()
		return
	var me := _target_pos()
	var mp := Vector2(me.x, me.z)
	var gp := Vector2(global_position.x, global_position.z)
	var dist := gp.distance_to(mp)
	var tgt_speed: float = SPEED_BY_LEVEL[wanted.level] if mode == "chase" else 9.0
	var steer_to := Vector2.ZERO
	if mode == "away":
		_away_t += delta
		if _away_t > 18.0 and dist > 110.0:
			queue_free()
			return
		_repath -= delta
		if _repath <= 0.0 or _path.is_empty():
			_repath = 6.0
			var far := wanted.nearest_node(gp + Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized() * 400.0)
			_path = wanted.path(gp, far)
			_pi = 1
	else:
		_repath -= delta
		if _repath <= 0.0 and dist > 22.0:
			_repath = 1.2
			_path = wanted.path(gp, mp)
			_pi = 1
	if dist < 22.0 and mode == "chase":
		steer_to = mp
		_path = PackedVector2Array()
	elif _pi < _path.size():
		steer_to = _path[_pi]
		if gp.distance_to(steer_to) < 4.5:
			_pi += 1
	else:
		steer_to = mp
	var to := steer_to - gp
	var want := atan2(-to.x, -to.y)
	var diff := absf(angle_difference(yaw, want))
	yaw = lerp_angle(yaw, want, clampf(3.2 * delta, 0.0, 1.0))
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	tgt_speed *= clampf(1.25 - diff * 1.1, 0.3, 1.0)
	# Patrulla fuera de persecucion respeta semaforos reales; en persecucion (chase) tiene prioridad de emergencia
	if mode != "chase" and TrafficLights.instance != null:
		if TrafficLights.instance.should_stop_vehicle(gp, Vector2(fwd.x, fwd.z)):
			tgt_speed = 0.0
	# frenar: cerca del jugador (se queda a 6 m, no lo atraviesa) y ante otros carros
	if mode == "chase":
		var in_car: bool = w.in_car
		var psp: float = absf(w.car.speed) if in_car else 0.0
		if dist < 9.0 and psp < 5.0:
			tgt_speed = 0.0
		elif dist < 22.0 and in_car:
			tgt_speed = maxf(psp * 1.1, 6.0)           # lo acompana y lo roza
		elif dist < 14.0 and not in_car:
			tgt_speed = 0.0
	for t in w.traffic:
		if not is_instance_valid(t):
			continue
		var v: Vector3 = (t as Node3D).global_position - global_position
		v.y = 0.0
		var dd := v.length()
		if dd < 10.0 and dd > 0.1 and v.normalized().dot(fwd) > 0.85:
			tgt_speed = minf(tgt_speed, 0.0 if dd < 6.5 else 4.0)
	speed = move_toward(speed, tgt_speed, (16.0 if tgt_speed < speed else 6.0) * delta)
	# atascado: se endereza hacia el jugador y avanza un poco a campo traves
	_stuck_t = _stuck_t + delta if (tgt_speed > 3.0 and speed < 0.5) else 0.0
	if _stuck_t > 4.0:
		_stuck_t = 0.0
		_repath = 0.0
	var np := global_position + fwd * speed * delta
	var hf := Ground.h(np.x + fwd.x * 2.0, np.z + fwd.z * 2.0)
	var hb := Ground.h(np.x - fwd.x * 2.0, np.z - fwd.z * 2.0)
	global_transform = Transform3D(Basis.from_euler(Vector3(atan2(hf - hb, 4.0), yaw, 0.0)), Vector3(np.x, (hf + hb) * 0.5, np.z))
	if mode == "chase":
		_contact(me, fwd)
		_deploy_and_shoot(delta, me, dist)

## Roce/choque con el carro del jugador.
func _contact(me: Vector3, fwd: Vector3) -> void:
	if not w.in_car or _hit_cd > 0.0:
		return
	var car: PlayerCar = w.car
	var rel := car.global_position - global_position
	rel.y = 0.0
	var d := rel.length()
	if d < 3.6:
		var rv := (car.vel - fwd * speed).length()
		if rv > 4.5:
			_hit_cd = 0.7
			var n := rel.normalized()
			car.damage.crash(car.global_position - n * 1.0, n, rv * 0.8)
			damage.crash(global_position + n * 1.0, -n, rv * 0.5)
			car.vel += n * minf(rv * 0.5, 5.0)
			Wanted.report("hit_patrol", global_position)

func _deploy_and_shoot(delta: float, me: Vector3, dist: float) -> void:
	if not _deployed and speed < 1.0 and dist < 18.0 and not w.in_veh():
		_deployed = true
		for i in 2:
			var ped := Pedestrian.new()
			ped.focus = w.focus_node
			w.add_child(ped)
			var off := global_transform.basis * Vector3((-2.0 if i == 0 else 2.0), 0.0, 0.5)
			ped.setup_cop(w.net_walk, global_position + off, wanted.rng)
	if wanted.level < 3 or dist > 45.0 or dist < 5.0:
		return
	_shoot_cd -= delta
	if _shoot_cd > 0.0:
		return
	_shoot_cd = randf_range(1.1, 1.8)
	var from := global_position + Vector3(0, 1.2, 0) + global_transform.basis * Vector3(-0.6, 0, -0.4)
	var to := me + Vector3(randf_range(-1.2, 1.2), 1.0, randf_range(-1.2, 1.2))
	Gunfire.shoot(w, from, to)
	if w.in_car and randf() < 0.4:
		w.car.damage.damage(randf_range(2.0, 4.0))
	elif not w.in_veh() and randf() < 0.22:
		w.player.take_damage(randf_range(4.0, 7.0), global_position)
