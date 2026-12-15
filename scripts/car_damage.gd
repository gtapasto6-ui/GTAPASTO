class_name CarDamage
extends Node3D
## Salud y dano de un vehiculo (jugador, trafico, patrullas).
##  - Cada golpe ABOLLA de verdad la lamina (shader shaders/car_dent.gdshader) y la raspa/oscurece.
##  - Con poca vida sale humo, luego fuego, y al llegar a 0 el carro EXPLOTA y queda destruido (negro y humeando).
##  - Los vidrios se rayan con los golpes fuertes.
## Se agrega como hijo del vehiculo:  var cd := CarDamage.new(); veh.add_child(cd); cd.setup(veh, body_node, largo)
## Solo los modelos .glb se abollan (el carro de cajas y el bus sufren el dano de vida pero no la abolladura).

signal exploded(pos: Vector3)
signal hurt(amount: float)

const MAX_DENTS := 6
const SMOKE_AT := 65.0
const HEAVY_AT := 35.0
const FIRE_AT := 14.0
const EXPLODE_DELAY := 2.2          # desde que arde hasta que explota, si nadie lo apaga (segundos)

static var _shader_opaque: Shader
static var _shader_blend: Shader
static var _snd_crash: AudioStreamWAV
static var _snd_boom: AudioStreamWAV
static var _smoke_mesh: SphereMesh
static var _fire_mesh: SphereMesh
static var _fire_mat: StandardMaterial3D

var health := 100.0
var max_health := 100.0
var wrecked := false
var vehicle: Node3D
var body: Node3D
var length := 4.0
var armor := 1.0                    # >1 = aguanta mas (buses, patrullas)

var _pairs: Array = []              # [MeshInstance3D, ShaderMaterial]
var _converted := false
var _dent_n := 0
var _dent_pos: Array = []           # Vector4 por golpe (espacio de cada malla: se recalcula por par)
var _smoke: CPUParticles3D
var _fire: CPUParticles3D
var _light: OmniLight3D
var _audio: AudioStreamPlayer3D
var _burn_t := 0.0
var _burn := 0.0
var _cracks := 0.0
var _t := 0.0
var _cool := 0.0
var _boom_in := -1.0

# ---------------------------------------------------------------- arranque
func setup(veh: Node3D, body_node: Node3D, len_z: float) -> void:
	vehicle = veh
	body = body_node
	length = len_z
	_ensure_statics()
	_audio = AudioStreamPlayer3D.new()
	_audio.unit_size = 14.0
	_audio.max_distance = 120.0
	add_child(_audio)

## Cambia la carroceria (V = otro vehiculo): se pierde la abolladura y se vuelve a empezar.
func rebind(body_node: Node3D, len_z: float) -> void:
	body = body_node
	length = len_z
	_pairs.clear()
	_converted = false
	_dent_n = 0
	_dent_pos.clear()
	if wrecked or health < max_health:
		repair()

static func _ensure_statics() -> void:
	if _shader_opaque != null:
		return
	var src := FileAccess.get_file_as_string("res://shaders/car_dent.gdshader")
	_shader_opaque = Shader.new()
	_shader_opaque.code = src.replace("//@ALPHA ", "// ")
	_shader_blend = Shader.new()
	_shader_blend.code = src.replace("//@ALPHA ", "")
	_smoke_mesh = SphereMesh.new()
	_smoke_mesh.radius = 0.4
	_smoke_mesh.height = 0.8
	_smoke_mesh.radial_segments = 6
	_smoke_mesh.rings = 3
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.25, 0.25, 0.26, 0.5)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.vertex_color_use_as_albedo = true
	_smoke_mesh.material = sm
	_fire_mesh = SphereMesh.new()
	_fire_mesh.radius = 0.22
	_fire_mesh.height = 0.44
	_fire_mesh.radial_segments = 6
	_fire_mesh.rings = 3
	_fire_mat = StandardMaterial3D.new()
	_fire_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fire_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_fire_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fire_mat.vertex_color_use_as_albedo = true
	_fire_mat.albedo_color = Color(1.0, 0.55, 0.15, 0.8)
	_fire_mesh.material = _fire_mat
	_snd_crash = _noise_burst(0.38, 520.0, 14.0, 0.9)
	_snd_boom = _noise_burst(1.6, 110.0, 2.6, 1.0)

static func _noise_burst(dur: float, lp_hz: float, decay: float, gain: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * dur)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	var lp := 0.0
	var k := clampf(lp_hz / rate * 6.2832, 0.02, 0.95)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in n:
		var t := float(i) / rate
		lp += (rng.randf_range(-1.0, 1.0) - lp) * k
		var s := lp * exp(-decay * t) * gain * 2.4 + sin(TAU * 52.0 * t) * exp(-decay * 0.6 * t) * 0.35 * gain
		bytes.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	return w

# ---------------------------------------------------------------- conversion de materiales (una vez)
func _convert() -> void:
	if _converted or body == null or not is_instance_valid(body):
		return
	_converted = true
	_pairs.clear()
	for n in body.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i) as BaseMaterial3D
			if src == null:
				continue
			var blend := src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and src.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			var sm := ShaderMaterial.new()
			sm.shader = _shader_blend if (blend or src.albedo_color.a < 0.99) else _shader_opaque
			sm.set_shader_parameter("albedo", src.albedo_color)
			if src.albedo_texture != null:
				sm.set_shader_parameter("tex", src.albedo_texture)
				sm.set_shader_parameter("use_tex", true)
			sm.set_shader_parameter("metallic", src.metallic)
			sm.set_shader_parameter("roughness", src.roughness)
			if src.emission_enabled:
				sm.set_shader_parameter("emission", src.emission)
				sm.set_shader_parameter("emission_energy", src.emission_energy_multiplier)
			var is_glass := blend and src.albedo_color.a < 0.9
			sm.set_shader_parameter("glass", 1.0 if is_glass else 0.0)
			var zero := PackedColorArray()
			zero.resize(MAX_DENTS)
			sm.set_shader_parameter("dent_pos", zero)
			sm.set_shader_parameter("dent_off", zero)
			if src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				sm.render_priority = src.render_priority
			mi.set_surface_override_material(i, sm)
			_pairs.append([mi, sm])
	_dent_n = 0

## Prepara los materiales antes del primer golpe (evita el tironcito al chocar por primera vez).
func prewarm() -> void:
	_convert()

# ---------------------------------------------------------------- golpes
## world_dir = hacia donde se hunde la lamina (hacia adentro del carro). strength ~ m/s de impacto.
func dent(world_pos: Vector3, world_dir: Vector3, strength: float) -> void:
	_convert()
	if _pairs.is_empty():
		return
	var radius := clampf(0.45 + strength * 0.055, 0.5, 1.25)
	var depth := clampf(strength * 0.014, 0.03, 0.30)
	var d := world_dir.normalized() * depth
	var slot := _dent_n % MAX_DENTS
	_dent_n += 1
	for pr in _pairs:
		var mi: MeshInstance3D = pr[0]
		if not is_instance_valid(mi):
			continue
		var sm: ShaderMaterial = pr[1]
		var inv := mi.global_transform.affine_inverse()
		var lp: Vector3 = inv * world_pos
		var ld: Vector3 = inv.basis * d
		var pa: PackedColorArray = sm.get_shader_parameter("dent_pos")
		var oa: PackedColorArray = sm.get_shader_parameter("dent_off")
		pa[slot] = Color(lp.x, lp.y, lp.z, radius)
		oa[slot] = Color(ld.x, ld.y, ld.z, 0.0)
		sm.set_shader_parameter("dent_pos", pa)
		sm.set_shader_parameter("dent_off", oa)
	if strength > 9.0:
		_cracks = minf(_cracks + 0.25, 1.0)
		_set_all("cracks", _cracks)

func _set_all(param: String, v: Variant) -> void:
	for pr in _pairs:
		(pr[1] as ShaderMaterial).set_shader_parameter(param, v)

## Choque: `impact` = velocidad que se perdio contra el obstaculo (m/s). Devuelve el dano aplicado.
func crash(world_pos: Vector3, world_normal: Vector3, impact: float) -> float:
	if wrecked or impact < 3.5 or _cool > 0.0:
		return 0.0
	_cool = 0.18
	var dmg := (impact - 3.0) * 2.4 / armor
	dent(world_pos, -world_normal, impact)
	_play(_snd_crash, clampf(-14.0 + impact * 0.9, -14.0, 3.0), 1.0 + randf_range(-0.12, 0.12))
	damage(dmg)
	return dmg

func damage(amount: float) -> void:
	if wrecked or amount <= 0.0:
		return
	health = maxf(health - amount, 0.0)
	hurt.emit(amount)
	_update_fx()
	if health <= 0.0 and _boom_in < 0.0:
		_boom_in = EXPLODE_DELAY

func repair() -> void:
	health = max_health
	wrecked = false
	_boom_in = -1.0
	_burn = 0.0
	_cracks = 0.0
	_dent_n = 0
	if _converted:
		var zero := PackedColorArray()
		zero.resize(MAX_DENTS)
		for pr in _pairs:
			var sm: ShaderMaterial = pr[1]
			sm.set_shader_parameter("dent_pos", zero)
			sm.set_shader_parameter("dent_off", zero)
		_set_all("burn", 0.0)
		_set_all("cracks", 0.0)
	_update_fx()

func fraction() -> float:
	return clampf(health / max_health, 0.0, 1.0)

func _play(snd: AudioStreamWAV, vol: float, pitch := 1.0) -> void:
	if _audio == null or snd == null:
		return
	_audio.stream = snd
	_audio.volume_db = vol
	_audio.pitch_scale = pitch
	_audio.play()

# ---------------------------------------------------------------- humo y fuego
func _hood_pos() -> Vector3:
	return Vector3(0.0, 0.85, -length * 0.30)

func _ensure_smoke() -> void:
	if _smoke != null:
		return
	_smoke = CPUParticles3D.new()
	_smoke.mesh = _smoke_mesh
	_smoke.amount = 18
	_smoke.lifetime = 1.8
	_smoke.direction = Vector3(0, 1, 0.2)
	_smoke.spread = 22.0
	_smoke.initial_velocity_min = 1.0
	_smoke.initial_velocity_max = 2.4
	_smoke.gravity = Vector3(0, 0.8, 0)
	_smoke.scale_amount_min = 0.5
	_smoke.scale_amount_max = 1.9
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.35, 0.35, 0.36, 0.55), Color(0.2, 0.2, 0.2, 0.0)])
	_smoke.color_ramp = g
	_smoke.position = _hood_pos()
	_smoke.emitting = false
	add_child(_smoke)

func _ensure_fire() -> void:
	if _fire != null:
		return
	_fire = CPUParticles3D.new()
	_fire.mesh = _fire_mesh
	_fire.amount = 22
	_fire.lifetime = 0.7
	_fire.direction = Vector3(0, 1, 0)
	_fire.spread = 28.0
	_fire.initial_velocity_min = 1.2
	_fire.initial_velocity_max = 2.8
	_fire.gravity = Vector3(0, 1.5, 0)
	_fire.scale_amount_min = 0.6
	_fire.scale_amount_max = 1.5
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1.0, 0.85, 0.3, 0.9), Color(1.0, 0.25, 0.05, 0.0)])
	_fire.color_ramp = g
	_fire.position = _hood_pos() + Vector3(0, 0.1, 0.2)
	_fire.emitting = false
	add_child(_fire)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.55, 0.2)
	_light.omni_range = 9.0
	_light.light_energy = 0.0
	_light.position = _hood_pos() + Vector3(0, 0.8, 0)
	add_child(_light)

func _update_fx() -> void:
	var f := health
	if f < SMOKE_AT:
		_ensure_smoke()
		_smoke.emitting = true
		_smoke.amount = 14 if f > HEAVY_AT else 26
		var dark := 0.35 if f > HEAVY_AT else 0.08
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(dark + 0.22, dark + 0.22, dark + 0.23, 0.6), Color(dark, dark, dark, 0.0)])
		_smoke.color_ramp = g
	elif _smoke != null:
		_smoke.emitting = false
	if f < FIRE_AT:
		_ensure_fire()
		_fire.emitting = true
	elif _fire != null:
		_fire.emitting = false
		_light.light_energy = 0.0

func _process(delta: float) -> void:
	_t += delta
	_cool = maxf(_cool - delta, 0.0)
	if _light != null and _fire != null and _fire.emitting:
		_light.light_energy = 2.2 + sin(_t * 31.0) * 0.8 + sin(_t * 17.0) * 0.5
	if _boom_in >= 0.0:
		_boom_in -= delta
		if _boom_in < 0.0 and not wrecked:
			_explode()
	if wrecked and _burn < 1.0:
		_burn = minf(_burn + delta * 0.8, 1.0)
		_set_all("burn", _burn)

func _explode() -> void:
	wrecked = true
	health = 0.0
	var pos := global_position + Vector3(0, 0.8, 0)
	_play(_snd_boom, 6.0, randf_range(0.9, 1.05))
	_boom_flash(pos)
	_cracks = 1.0
	_set_all("cracks", 1.0)
	if _smoke != null:
		_smoke.emitting = true
		_smoke.amount = 30
	exploded.emit(pos)

func _boom_flash(pos: Vector3) -> void:
	var ball := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 1.0
	sp.height = 2.0
	sp.radial_segments = 12
	sp.rings = 6
	ball.mesh = sp
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.6, 0.2, 0.9)
	ball.material_override = m
	var root: Node = get_tree().root
	root.add_child(ball)
	ball.global_position = pos
	ball.scale = Vector3.ONE * 0.6
	var lt := OmniLight3D.new()
	lt.light_color = Color(1.0, 0.65, 0.3)
	lt.omni_range = 28.0
	lt.light_energy = 7.0
	ball.add_child(lt)
	var tw := ball.create_tween().set_parallel(true)
	tw.tween_property(ball, "scale", Vector3.ONE * 4.2, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.7)
	tw.tween_property(lt, "light_energy", 0.0, 0.7)
	tw.chain().tween_callback(ball.queue_free)
