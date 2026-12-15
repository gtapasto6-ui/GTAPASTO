class_name WeatherSystem
extends Node
## Clima de Pasto: nublado, lluvia ligera, lluvia intensa, niebla y parcialmente despejado.
## Mezcla los valores poco a poco y los entrega a DayNight (nubes, luz, niebla), a los shaders
## (globales wetness / rain_amount) y a la lluvia (un solo GPUParticles3D que sigue la camara).

enum State { CLOUDY, LIGHT_RAIN, HEAVY_RAIN, FOG, PARTLY_CLEAR }
const NAMES := ["Nublado", "Lluvia ligera", "Lluvia intensa", "Niebla", "Parcialmente despejado"]
# oc = nubosidad 0..1, rain = intensidad de lluvia 0..1, fog = densidad de niebla extra, wet = humedad de superficies objetivo
const TARGET := [
	{"oc": 0.78, "rain": 0.0, "fog": 0.0006, "wet": 0.28},
	{"oc": 0.90, "rain": 0.35, "fog": 0.0012, "wet": 0.70},
	{"oc": 1.00, "rain": 1.0, "fog": 0.0035, "wet": 1.0},
	{"oc": 0.92, "rain": 0.0, "fog": 0.0100, "wet": 0.50},
	{"oc": 0.35, "rain": 0.0, "fog": 0.0002, "wet": 0.15},
]
const WEIGHTS := [35, 30, 15, 10, 10]     # el clima automatico prefiere nublado y lluvia
const RAIN_MAX := [600, 1200, 2200, 3400]  # particulas por perfil grafico (BAJO..ULTRA)

static var _wet_mats: Array = []          # [material, albedo_seco, rugosidad_seca, oscurecer, rugosidad_mojada]

var state := State.CLOUDY
var oc := 0.78
var rain := 0.0
var fog := 0.0006
var wet := 0.28
var auto := true
var quality := 2
var _auto_t := 60.0
var _last_wet := -1.0
var daynight: DayNight
var rig: Node3D
var _rain: GPUParticles3D
var _rain_mat: StandardMaterial3D

## Material de superficie que se moja (calles, andenes). Reemplaza a Tex.mat en esas superficies.
static func surface_mat(tex: String, tint: Color, rough: float, normal: String, nscale: float, puddle: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/wet_surface.gdshader")
	m.set_shader_parameter("albedo_tex", Tex.get_tex(tex))
	m.set_shader_parameter("normal_tex", Tex.get_tex(normal))
	m.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	m.set_shader_parameter("dry_rough", rough)
	m.set_shader_parameter("normal_depth", nscale)
	m.set_shader_parameter("puddle_amount", puddle)
	return m

## Registra un StandardMaterial3D para que se oscurezca y brille un poco con la lluvia (techos, pintura, etc.).
static func register(m: StandardMaterial3D, darken := 0.78, wet_rough := 0.5) -> void:
	_wet_mats.append([m, m.albedo_color, m.roughness, darken, wet_rough])

func setup(dn: DayNight, rig_: Node3D) -> void:
	daynight = dn
	rig = rig_
	_build_rain()
	_apply(true)

func set_quality(q: int) -> void:
	quality = clampi(q, 0, 3)
	if _rain != null:
		_rain.amount = RAIN_MAX[quality]

func set_state(s: int, instant := false) -> void:
	state = s as State
	if instant:
		var t: Dictionary = TARGET[s]
		oc = t["oc"]; rain = t["rain"]; fog = t["fog"]; wet = t["wet"]
		_apply(true)

func next_state() -> String:
	auto = false
	_auto_t = 600.0      # tras 10 min vuelve el clima automatico
	set_state((int(state) + 1) % NAMES.size())
	return NAMES[int(state)]

func state_name() -> String:
	return NAMES[int(state)]

func _pick_random() -> int:
	var tot := 0
	for i in WEIGHTS.size():
		if i != int(state):
			tot += WEIGHTS[i]
	var r := randi() % tot
	for i in WEIGHTS.size():
		if i == int(state):
			continue
		r -= WEIGHTS[i]
		if r < 0:
			return i
	return 0

func _process(delta: float) -> void:
	_auto_t -= delta
	if _auto_t <= 0.0:
		if not auto:
			auto = true
		set_state(_pick_random())
		_auto_t = randf_range(150.0, 300.0)
	var t: Dictionary = TARGET[int(state)]
	oc = move_toward(oc, t["oc"], 0.08 * delta)
	rain = move_toward(rain, t["rain"], 0.12 * delta)
	fog = move_toward(fog, t["fog"], 0.0003 * delta)
	var wt: float = t["wet"]
	wet = move_toward(wet, wt, (0.08 if wt > wet else 0.01) * delta)
	_apply(false)

func _apply(force: bool) -> void:
	if daynight != null:
		daynight.overcast = oc
		daynight.fog_extra = fog
	RenderingServer.global_shader_parameter_set("wetness", wet)
	RenderingServer.global_shader_parameter_set("rain_amount", rain)
	if force or absf(wet - _last_wet) > 0.015:
		_last_wet = wet
		for e in _wet_mats:
			var m: StandardMaterial3D = e[0]
			m.albedo_color = (e[1] as Color) * lerpf(1.0, e[3], wet)
			m.roughness = lerpf(e[2], e[4], wet)
	if _rain != null:
		_rain.visible = rain > 0.02
		_rain.emitting = rain > 0.02
		_rain.amount_ratio = clampf(rain, 0.05, 1.0)
		_rain_mat.albedo_color.a = lerpf(0.16, 0.30, rain)
		if rig != null:
			_rain.global_position = rig.global_position + Vector3(0, 11.0, 0)

func _build_rain() -> void:
	_rain = GPUParticles3D.new()
	_rain.top_level = true
	_rain.amount = RAIN_MAX[quality]
	_rain.lifetime = 0.55
	_rain.preprocess = 0.55
	_rain.local_coords = false
	_rain.visibility_aabb = AABB(Vector3(-22, -16, -22), Vector3(44, 20, 44))
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(20, 0.2, 20)
	pm.direction = Vector3(0.10, -1.0, 0.04)
	pm.spread = 1.5
	pm.initial_velocity_min = 22.0
	pm.initial_velocity_max = 27.0
	pm.gravity = Vector3(0, -6, 0)
	pm.particle_flag_align_y = true
	_rain.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.012, 0.55)
	_rain_mat = StandardMaterial3D.new()
	_rain_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_rain_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_rain_mat.albedo_color = Color(0.82, 0.88, 0.97, 0.22)
	_rain_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = _rain_mat
	_rain.draw_pass_1 = q
	_rain.visible = false
	add_child(_rain)
