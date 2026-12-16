class_name PlayerPlane
extends CharacterBody3D
## Avioneta jugable (models/avioneta.glb). Vuelo tipo arcade:
##   Shift / Ctrl (o RePag / AvPag) = mas / menos potencia
##   W / S = bajar / subir la nariz      A / D = inclinar y girar
##   Espacio = freno de ruedas (en tierra)      E = bajar (detenida en tierra)
## Despega sola a ~100 km/h con potencia alta, o levanta la nariz con S. Si vas muy lento en el aire
## entra en perdida: la nariz cae sola hasta que recuperes velocidad.
## Choque fuerte contra una pared, el suelo o un aterrizaje brusco = se estrella.

signal crashed(impact: float)

const MODEL := "res://models/avioneta.glb"
const G := 9.8
const V_MAX := 70.0            # m/s con potencia maxima en vuelo nivelado (~250 km/h)
const THRUST := 7.0            # m/s2 con potencia maxima y poca velocidad
const STALL_LO := 17.0         # por debajo las alas no sostienen nada (perdida)
const STALL_HI := 28.0         # por encima las alas sostienen todo el peso
const ROTATE_SPEED := 21.0     # velocidad desde la que se puede levantar la nariz en pista
const PITCH_RATE := 0.6        # rad/s
const ROLL_RATE := 1.8         # rad/s
const TURN_RATE := 1.0         # rad/s de giro con 90 grados de inclinacion
const MAX_PITCH := 1.26        # 72 grados
const MAX_ROT_OFF := 0.19      # 11 grados que se puede levantar la nariz rodando
const CRASH_HIT := 11.0        # m/s contra una pared o el suelo = choque
const CRASH_LAND := 7.5        # m/s de caida al tocar pista = se estrella
const RESPAWN_AFTER := 14.0    # s hasta que la avioneta destrozada vuelve a su pista
# puntos de las ruedas (frente = -Z): nariz, izquierda, derecha
const WHEELS := [Vector3(0, 0, -1.7), Vector3(-1.25, 0, -0.2), Vector3(1.25, 0, -0.2)]

var world: Node                       # lo asigna el mundo (para avisos en pantalla)
var driving := false
var is_plane := true                  # la camara y el HUD reconocen la avioneta por esto
var speed := 0.0                      # m/s
var throttle := 0.0                   # 0..1
var on_ground := true
var wrecked := false
var stalled := false
var near_edge := false
var invert := false                   # true = S baja la nariz
var agl := 0.0                        # altura sobre el suelo (m)
var pitch := 0.0
var yaw := 0.0
var roll := 0.0
var vel := Vector3.ZERO

var home_pos := Vector3.ZERO
var home_yaw := 0.0
var col: CollisionShape3D
var visual: Node3D
var prop_pivot: Node3D
var prop_blades: Node3D
var disc_mat: StandardMaterial3D
var gear: Node3D
var wheel_pivots: Array = []
var wheel_r: Array = []
var engine: AudioStreamPlayer
var wind: AudioStreamPlayer
var beep: AudioStreamPlayer
var boom: AudioStreamPlayer
var fire: CPUParticles3D
var smoke: CPUParticles3D
var fire_light: OmniLight3D

var _pit_cmd := 0.0
var _rol_cmd := 0.0
var _rot_off := 0.0
var _air_t := 0.0
var _rpm := 0.0
var _gear_t := 1.0
var _wreck_t := 0.0
var _edge_msg := 0.0

func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	max_slides = 6
	col = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 1.45, 5.9)
	col.shape = box
	col.position = Vector3(0, 1.425, 0.6)
	add_child(col)
	_build_visual()
	_build_extras()

# ---------------------------------------------------------------- modelo
func _mat(c: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func _build_visual() -> void:
	# el GLB trae la nariz hacia +Z: se gira 180 grados para que el frente sea -Z (como los carros)
	# y se sube 1.25 m para que el fondo de las ruedas quede en y = 0
	visual = Node3D.new()
	visual.position.y = 1.25
	visual.rotation.y = PI
	add_child(visual)
	var inst: Node3D = (load(MODEL) as PackedScene).instantiate()
	visual.add_child(inst)
	# helice: se saca a un pivote en el centro del buje para poder girarla
	prop_pivot = Node3D.new()
	prop_pivot.position = Vector3(0.0, -0.326, 2.269)
	visual.add_child(prop_pivot)
	var prop := inst.find_child("Cylinder_003", true, false) as Node3D
	if prop != null:
		prop.reparent(prop_pivot, true)
		prop_blades = prop
	# disco translucido: la helice a todo gas se ve como un circulo borroso
	disc_mat = _mat(Color(0.95, 0.95, 0.95, 0.0), 1.0)
	disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.56
	cm.bottom_radius = 0.56
	cm.height = 0.01
	cm.radial_segments = 20
	cm.rings = 1
	cm.material = disc_mat
	disc.mesh = cm
	disc.rotation_degrees.x = 90.0
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	prop_pivot.add_child(disc)
	# tren de aterrizaje (el modelo no trae): una pata y rueda en la nariz y dos principales
	gear = Node3D.new()
	gear.position = Vector3(0, -0.5, 0)       # pivote: fondo del fuselaje
	visual.add_child(gear)
	var tire := _mat(Color(0.06, 0.06, 0.07), 0.95)
	var steel := _mat(Color(0.6, 0.62, 0.66), 0.4, 0.5)
	for spec in [[Vector3(0, 0, 1.7), 0.25, 0.5], [Vector3(-1.25, 0, 0.2), 0.3, 0.45], [Vector3(1.25, 0, 0.2), 0.3, 0.45]]:
		var base: Vector3 = spec[0]
		var r: float = spec[1]
		var drop: float = spec[2]
		var strut := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.07, drop, 0.07)
		sb.material = steel
		strut.mesh = sb
		strut.position = base + Vector3(0, -drop * 0.5, 0)
		gear.add_child(strut)
		var piv := Node3D.new()
		piv.position = base + Vector3(0, -drop, 0)
		gear.add_child(piv)
		var wm := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = r
		cyl.bottom_radius = r
		cyl.height = 0.17
		cyl.radial_segments = 14
		cyl.rings = 1
		cyl.material = tire
		wm.mesh = cyl
		wm.rotation_degrees.z = 90.0
		piv.add_child(wm)
		wheel_pivots.append(piv)
		wheel_r.append(r)
	# luces de navegacion en las puntas de las alas (rojo izquierda, verde derecha; el modelo va girado)
	for side in [[1.0, Color(1.0, 0.1, 0.05)], [-1.0, Color(0.1, 1.0, 0.2)]]:
		var m := _mat(side[1], 0.5)
		m.emission_enabled = true
		m.emission = side[1]
		m.emission_energy_multiplier = 1.6
		var lm := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.08
		sm.height = 0.16
		sm.radial_segments = 8
		sm.rings = 4
		sm.material = m
		lm.mesh = sm
		lm.position = Vector3(side[0] * 3.86, -0.3, 0.1)
		lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.add_child(lm)

func _build_extras() -> void:
	for x in [-0.9, 0.9]:
		var sp := SpotLight3D.new()
		sp.position = Vector3(x, 1.0, -1.2)
		sp.spot_range = 70.0
		sp.spot_angle = 26.0
		sp.light_energy = 3.0
		sp.visible = false
		sp.add_to_group("headlights")
		add_child(sp)
	engine = AudioStreamPlayer.new()
	engine.stream = _tone([48.0, 96.0, 144.0, 192.0, 288.0], [1.0, 0.7, 0.45, 0.3, 0.15], 0.3, true)
	engine.volume_db = -14.0
	add_child(engine)
	wind = AudioStreamPlayer.new()
	wind.stream = _wind()
	wind.volume_db = -40.0
	add_child(wind)
	beep = AudioStreamPlayer.new()
	beep.stream = _beep()
	beep.volume_db = -9.0
	add_child(beep)
	boom = AudioStreamPlayer.new()
	boom.stream = _boom()
	boom.volume_db = -2.0
	add_child(boom)
	# fuego y humo del choque
	fire = _particles(Color(1.0, 0.55, 0.1, 0.9), 0.9, 36, 0.4, true)
	fire.position = Vector3(0, 1.4, 0)
	add_child(fire)
	smoke = _particles(Color(0.12, 0.12, 0.12, 0.7), 3.2, 28, 0.8, false)
	smoke.position = Vector3(0, 1.8, 0)
	add_child(smoke)
	fire_light = OmniLight3D.new()
	fire_light.position = Vector3(0, 2.0, 0)
	fire_light.light_color = Color(1.0, 0.55, 0.2)
	fire_light.omni_range = 18.0
	fire_light.visible = false
	add_child(fire_light)

func _particles(c: Color, life: float, amount: int, size: float, glow: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.emitting = false
	p.direction = Vector3(0, 1, 0)
	p.spread = 28.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 4.5
	p.gravity = Vector3(0, 1.5, 0)
	p.scale_amount_min = size
	p.scale_amount_max = size * 2.2
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 6
	sm.rings = 3
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if glow:
		m.emission_enabled = true
		m.emission = Color(1.0, 0.4, 0.05)
	sm.material = m
	p.mesh = sm
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.0)])
	p.color_ramp = g
	return p

# ---------------------------------------------------------------- sonidos
func _wav(data: PackedByteArray, loop: bool, rate: int) -> AudioStreamWAV:
	var n := data.size() / 2
	var padded := data.duplicate()
	padded.resize((n + 32) * 2)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = padded
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = maxi(1, n - 4)
	return w

func _tone(freqs: Array, amps: Array, gain: float, noisy: bool) -> AudioStreamWAV:
	var rate := 22050
	var bytes := PackedByteArray()
	bytes.resize(rate * 2)
	for i in rate:
		var t := float(i) / rate
		var s := 0.0
		for k in freqs.size():
			s += sin(TAU * freqs[k] * t) * amps[k]
		if noisy:
			s += (randf() - 0.5) * 0.3
		bytes.encode_s16(i * 2, int(clampf(s * gain, -1.0, 1.0) * 32000.0))
	return _wav(bytes, true, rate)

func _wind() -> AudioStreamWAV:
	var rate := 22050
	var n := rate * 2
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	var lp := 0.0
	for i in n:
		lp += ((randf() * 2.0 - 1.0) - lp) * 0.14
		bytes.encode_s16(i * 2, int(clampf(lp * 1.6, -1.0, 1.0) * 30000.0))
	return _wav(bytes, true, rate)

func _beep() -> AudioStreamWAV:
	var rate := 22050
	var n := rate / 2
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var s := sin(TAU * 880.0 * t) * 0.5 if t < 0.16 else 0.0
		bytes.encode_s16(i * 2, int(s * 30000.0))
	return _wav(bytes, true, rate)

func _boom() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 1.6)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	var lp := 0.0
	for i in n:
		var t := float(i) / rate
		lp += ((randf() * 2.0 - 1.0) - lp) * 0.25
		var s := lp * exp(-t * 2.6) * 1.8
		bytes.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32000.0))
	return _wav(bytes, false, rate)

# ---------------------------------------------------------------- estado
func _say(t: String) -> void:
	if world != null and world.has_method("_show_toast"):
		world._show_toast(t)

## Pone la avioneta en una pista (pos = punto del suelo, yaw en radianes; el frente mira a -Z con yaw = 0).
func place(pos: Vector3, yaw_rad: float) -> void:
	home_pos = pos
	home_yaw = yaw_rad
	reset_home()

func reset_home() -> void:
	wrecked = false
	_wreck_t = 0.0
	global_position = home_pos
	yaw = home_yaw
	pitch = 0.0
	roll = 0.0
	vel = Vector3.ZERO
	velocity = Vector3.ZERO
	speed = 0.0
	throttle = 0.0
	on_ground = true
	stalled = false
	_rot_off = 0.0
	_air_t = 0.0
	_gear_t = 1.0
	basis = Basis.from_euler(Vector3(pitch, yaw, roll))
	if col != null:
		col.set_deferred("disabled", false)
	if fire != null:
		fire.emitting = false
		smoke.emitting = false
		fire_light.visible = false
	if visual != null:
		for mi in visual.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_overlay = null

func set_driving(on: bool) -> void:
	driving = on
	if on:
		engine.play()
		wind.play()
	else:
		throttle = 0.0
		engine.stop()
		wind.stop()
		beep.stop()

func kmh() -> int:
	return int(speed * 3.6)

func altitude() -> float:
	return global_position.y - Ground.h(global_position.x, global_position.z)

func crash(impact: float) -> void:
	if wrecked:
		return
	wrecked = true
	_wreck_t = 0.0
	vel = Vector3(vel.x * 0.15, minf(vel.y, 0.0) * 0.2, vel.z * 0.15)
	speed = 0.0
	stalled = false
	engine.stop()
	wind.stop()
	beep.stop()
	boom.play()
	fire.emitting = true
	smoke.emitting = true
	fire_light.visible = true
	col.set_deferred("disabled", true)
	var burnt := _mat(Color(0.03, 0.03, 0.03, 0.78), 1.0)
	burnt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for mi in visual.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = burnt
	driving = false
	crashed.emit(impact)

# ---------------------------------------------------------------- fisica
## Lanza rayos hacia abajo desde cada rueda: altura libre, y la inclinacion del suelo bajo la avioneta.
func _probe() -> Dictionary:
	var space := get_world_3d().direct_space_state
	var gt := global_transform
	var hs: Array = []
	var minc := 999.0
	var hits := 0
	for p in WHEELS:
		var wp: Vector3 = gt * p
		var q := PhysicsRayQueryParameters3D.create(wp + Vector3(0, 1.5, 0), wp + Vector3(0, -60.0, 0))
		q.exclude = [get_rid()]
		var r := space.intersect_ray(q)
		if r.is_empty():
			hs.append(0.0)
			continue
		var hy: float = (r["position"] as Vector3).y
		hs.append(hy)
		hits += 1
		minc = minf(minc, wp.y - hy)
	var out := {"any": hits > 0, "all": hits == 3, "clear": minc if hits > 0 else 999.0, "pitch": 0.0, "roll": 0.0}
	if hits == 3:
		out["pitch"] = atan2(float(hs[0]) - (float(hs[1]) + float(hs[2])) * 0.5, 1.5)
		out["roll"] = atan2(float(hs[2]) - float(hs[1]), 2.5)
	return out

func _physics_process(delta: float) -> void:
	if wrecked:
		_wreck_tick(delta)
		return
	var dt := minf(delta, 0.05)
	var pit_in := 0.0
	var rol_in := 0.0
	var brake := true
	if driving:
		throttle = clampf(throttle + Input.get_axis("throttle_down", "throttle_up") * 0.5 * dt, 0.0, 1.0)
		pit_in = Input.get_axis("forward", "back") * (-1.0 if invert else 1.0)    # W = nariz abajo, S = nariz arriba
		rol_in = Input.get_axis("right", "left")                                    # A = izquierda
		brake = Input.is_action_pressed("jump")
	else:
		throttle = 0.0
	_pit_cmd = lerpf(_pit_cmd, pit_in, 1.0 - exp(-9.0 * dt))
	_rol_cmd = lerpf(_rol_cmd, rol_in, 1.0 - exp(-9.0 * dt))
	if not driving and on_ground and speed < 0.15:
		speed = 0.0
		vel = Vector3.ZERO
		return
	var lf := smoothstep(STALL_LO, STALL_HI, speed)
	var ceil_f := 1.0 - smoothstep(1100.0, 1500.0, global_position.y)
	var pr := _probe()
	var clear: float = pr["clear"]
	agl = clear if bool(pr["any"]) else altitude()
	_air_t += dt
	if not on_ground and bool(pr["any"]) and clear <= 0.05 and vel.y <= 0.8 and _air_t > 0.35:
		if not _touchdown():
			return
	if on_ground:
		_tick_ground(dt, pr, lf, ceil_f, brake)
	else:
		_tick_air(dt, lf, ceil_f)
	_bounds(dt)
	basis = Basis.from_euler(Vector3(pitch, yaw, roll))
	velocity = vel
	var before := vel
	move_and_slide()
	if _hit_check(before):
		return
	vel = velocity
	speed = Vector2(vel.x, vel.z).length() if on_ground else vel.length()

func _tick_ground(dt: float, pr: Dictionary, lf: float, ceil_f: float, brake: bool) -> void:
	var all: bool = pr["all"]
	var pg: float = pr["pitch"] if all else 0.0
	var rg: float = pr["roll"] if all else 0.0
	var a := THRUST * throttle * ceil_f - (THRUST * pow(speed / V_MAX, 2.0) + 0.9) - G * sin(pg) * 0.9
	if brake:
		a -= 13.0
	speed = maxf(speed + a * dt, 0.0)
	# volante de la rueda de nariz: solo gira si va rodando
	yaw += _rol_cmd * clampf(speed / 4.0, 0.0, 1.0) * 0.95 / (1.0 + speed / 12.0) * dt
	# levantar la nariz para despegar
	var auth := smoothstep(ROTATE_SPEED - 5.0, ROTATE_SPEED + 3.0, speed)
	if driving:
		_rot_off += _pit_cmd * PITCH_RATE * 0.7 * auth * dt
		if absf(_pit_cmd) < 0.1:
			if lf > 0.95 and throttle > 0.5:
				_rot_off = move_toward(_rot_off, clampf(0.12 - pg, 0.0, MAX_ROT_OFF), 0.3 * dt)      # a buena velocidad despega sola (nariz ~7 grados sobre el horizonte)
			else:
				_rot_off = move_toward(_rot_off, 0.0, 0.8 * dt)
	_rot_off = clampf(_rot_off, 0.0, MAX_ROT_OFF)
	pitch = lerpf(pitch, pg + _rot_off, 1.0 - exp(-10.0 * dt))
	roll = lerpf(roll, rg, 1.0 - exp(-8.0 * dt))
	if driving and _rot_off > 0.03 and pitch > 0.06 and lf > 0.55:
		# despegue
		on_ground = false
		_air_t = 0.0
		_rot_off = 0.0
		vel = -Basis.from_euler(Vector3(pitch, yaw, roll)).z * speed
		return
	vel = Vector3(-sin(yaw), 0.0, -cos(yaw)) * speed
	var clear: float = pr["clear"]
	if bool(pr["any"]) and absf(clear) < 3.0:
		global_position.y -= clear          # pegada al suelo, sigue la ladera
	elif not bool(pr["any"]):
		on_ground = false
		_air_t = 0.0

func _tick_air(dt: float, lf: float, ceil_f: float) -> void:
	var ap := smoothstep(6.0, 24.0, speed)
	pitch += _pit_cmd * PITCH_RATE * (0.25 + 0.75 * ap) * dt
	roll += _rol_cmd * ROLL_RATE * (0.3 + 0.7 * ap) * dt
	roll = wrapf(roll, -PI, PI)
	if absf(_rol_cmd) < 0.05:
		roll = move_toward(roll, 0.0, 0.9 * dt)         # sin tocar nada, se nivela solo
	# giro coordinado: inclinada, la avioneta gira hacia ese lado
	yaw += sin(roll) * TURN_RATE * clampf(38.0 / maxf(speed, 20.0), 0.5, 1.3) * (0.3 + 0.7 * lf) * dt
	# perdida: la nariz cae sola
	if lf < 0.7 and pitch > -0.66:
		pitch = move_toward(pitch, -0.66, (0.7 - lf) * 1.1 * dt)
	# sin potencia la nariz baja un poco sola: planeo hacia la pista
	if throttle < 0.2 and lf > 0.7 and absf(_pit_cmd) < 0.1 and pitch > -0.1:
		pitch = move_toward(pitch, -0.1, (0.2 - throttle) * 0.5 * dt)
	pitch = clampf(pitch, -MAX_PITCH, MAX_PITCH)
	stalled = lf < 0.55 and agl > 4.0
	var fwd := -Basis.from_euler(Vector3(pitch, yaw, roll)).z
	var sp := vel.length()
	vel += Vector3.DOWN * G * (1.0 - lf) * dt           # sin sustentacion, cae
	sp = vel.length()
	var vdir := vel / sp if sp > 0.001 else fwd
	sp += (THRUST * throttle * ceil_f - THRUST * pow(sp / V_MAX, 2.0) - G * vdir.y * lf) * dt
	sp = maxf(sp, 0.0)
	var k := 1.0 - exp(-(0.5 + 3.0 * lf) * dt)           # la trayectoria sigue a la nariz
	if vdir.dot(fwd) > -0.97:
		vdir = vdir.slerp(fwd, k)
	else:
		vdir = vdir.lerp(fwd, k).normalized()
	vel = vdir * sp

## Toca la pista. Devuelve false si se estrello.
func _touchdown() -> bool:
	var vs := maxf(-vel.y, 0.0)
	if vs > CRASH_LAND or absf(roll) > 0.66 or pitch < -0.25 or pitch > 0.6:
		crash(maxf(vs, 6.0 + speed * 0.25))
		return false
	if vs > 4.5:
		_say("¡Aterrizaje duro!")
	on_ground = true
	_rot_off = 0.0
	speed = Vector2(vel.x, vel.z).length()
	vel = Vector3(vel.x, 0.0, vel.z)
	return true

func _hit_check(before: Vector3) -> bool:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var o := c.get_collider()
		if o is Node and (o as Node).is_in_group("map_wall"):
			continue
		var impact := -before.dot(c.get_normal())
		if impact > CRASH_HIT:
			crash(impact)
			return true
	return false

## El mapa tiene bordes (paredes invisibles): antes de llegar, la avioneta gira sola hacia el centro.
func _bounds(dt: float) -> void:
	if not Ground.loaded:
		return
	var mn := Vector2(Ground.x0 + 70.0, Ground.z0 + 70.0)
	var mx := Vector2(Ground.x0 + (Ground.nx - 1) * Ground.cell - 70.0, Ground.z0 + (Ground.nz - 1) * Ground.cell - 70.0)
	var p := Vector2(global_position.x, global_position.z)
	var ed := minf(minf(p.x - mn.x, mx.x - p.x), minf(p.y - mn.y, mx.y - p.y))
	near_edge = ed < 220.0
	if near_edge and not on_ground:
		var to := ((mn + mx) * 0.5 - p).normalized()
		if Vector2(-sin(yaw), -cos(yaw)).dot(to) < 0.6:
			var want := atan2(-to.x, -to.y)
			var d := angle_difference(yaw, want)
			var k := clampf(1.0 - ed / 220.0, 0.1, 1.0)
			yaw += clampf(d, -1.0, 1.0) * 1.1 * k * dt
			roll = lerpf(roll, clampf(d * 0.6, -0.6, 0.6), clampf(2.0 * k * dt, 0.0, 1.0))
		_edge_msg -= dt
		if _edge_msg <= 0.0:
			_edge_msg = 6.0
			_say("Fin del mapa: la avioneta da la vuelta")
	var cx := clampf(global_position.x, mn.x, mx.x)
	var cz := clampf(global_position.z, mn.y, mx.y)
	if cx != global_position.x:
		vel.x = 0.0
	if cz != global_position.z:
		vel.z = 0.0
	global_position.x = cx
	global_position.z = cz

func _wreck_tick(delta: float) -> void:
	_wreck_t += delta
	var gh := Ground.h(global_position.x, global_position.z) + 0.05
	if global_position.y > gh + 0.02:
		vel.y -= G * delta
		global_position.y = maxf(global_position.y + vel.y * delta, gh)
	else:
		vel = Vector3.ZERO
	fire_light.light_energy = 2.2 + sin(_wreck_t * 23.0) * 0.9 + randf() * 0.6
	if _wreck_t > RESPAWN_AFTER:
		reset_home()

# ---------------------------------------------------------------- imagen y sonido
func _process(delta: float) -> void:
	var target := 0.0
	if driving:
		target = lerpf(16.0, 100.0, clampf(throttle * 0.85 + speed / V_MAX * 0.15, 0.0, 1.0))
	_rpm = lerpf(_rpm, target, 1.0 - exp(-2.2 * delta))
	if prop_pivot != null:
		prop_pivot.rotation.z += _rpm * delta
		if prop_blades != null:
			prop_blades.visible = _rpm < 42.0
		disc_mat.albedo_color.a = smoothstep(22.0, 60.0, _rpm) * 0.28
	if on_ground:
		for i in wheel_pivots.size():
			(wheel_pivots[i] as Node3D).rotation.x += speed * delta / float(wheel_r[i])
	# el tren se recoge en el aire
	var want := 1.0 if (on_ground or agl < 10.0 or speed < 26.0) else 0.0
	_gear_t = move_toward(_gear_t, want, 2.0 * delta)
	gear.scale.y = maxf(_gear_t, 0.01)
	gear.visible = _gear_t > 0.05
	if driving:
		engine.pitch_scale = 0.55 + _rpm / 100.0 * 1.5
		engine.volume_db = lerpf(-20.0, -9.0, clampf(_rpm / 100.0, 0.0, 1.0))
		wind.volume_db = linear_to_db(clampf(speed / V_MAX, 0.0, 1.0) * 0.5 + 0.001)
		wind.pitch_scale = 0.8 + clampf(speed / V_MAX, 0.0, 1.0) * 0.6
		if stalled and not beep.playing:
			beep.play()
		elif not stalled and beep.playing:
			beep.stop()
