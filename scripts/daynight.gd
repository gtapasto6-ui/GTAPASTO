class_name DayNight
extends Node
## Ciclo dia/noche: sol, luna, cielo, niebla, luces de calle, ventanas y faros.

var hour := 9.5
var overcast := 0.2   # 0 despejado .. 1 muy nublado (Pasto: casi siempre nublado); lo escribe WeatherSystem
var fog_extra := 0.0  # densidad de niebla extra (lo escribe WeatherSystem)
var lamps: StreetLamps
var day_minutes := 14.0     # minutos reales que dura un dia del juego
var night := 0.0
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var env: Environment
var sky_mat: ShaderMaterial
var stars: MeshInstance3D
var stars_mat: ShaderMaterial
var clouds: MeshInstance3D
var clouds_mat: ShaderMaterial
var city: CityBuilder
var props: PropsBuilder
var terrain: TerrainBuilder
var rig: Node3D
var _last_lights := false
var _lut_medio: GradientTexture1D
var _quality := 1

func set_lighting_quality(lv: int) -> void:
	_quality = clampi(lv, 0, 3)
	if env == null:
		return
	if _quality >= 1:
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 0.96
		env.tonemap_white = 2.0
		if _lut_medio == null:
			var g := Gradient.new()
			g.offsets = PackedFloat32Array([0.0, 0.28, 0.65, 1.0])
			g.colors = PackedColorArray([
				Color(0.03, 0.04, 0.07),   # sombras frias andinas limpias
				Color(0.24, 0.26, 0.30),
				Color(0.72, 0.70, 0.66),   # medios calidos naturales
				Color(1.00, 0.98, 0.94),   # altas luces solares calidas
			])
			_lut_medio = GradientTexture1D.new()
			_lut_medio.gradient = g
			_lut_medio.width = 64
		env.adjustment_color_correction = _lut_medio
	else:
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.tonemap_exposure = 1.0
		env.tonemap_white = 1.6
		env.adjustment_color_correction = null
	_update()

func setup(root: Node3D, terrain_: TerrainBuilder, city_: CityBuilder, props_: PropsBuilder) -> void:
	terrain = terrain_
	city = city_
	props = props_
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky_pasto.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.55
	env.fog_enabled = true
	env.fog_density = 0.0001
	env.fog_sky_affect = 0.45
	env.fog_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.tonemap_white = 1.6
	# GL Compatibility 4.3 no tiene SSAO/SSR/glow: la oclusion ambiental se finge en los shaders (AO) y con sombras.
	env.glow_enabled = false
	env.ssao_enabled = false
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.12
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 180.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_split_1 = 0.18
	sun.directional_shadow_split_2 = 0.2
	sun.directional_shadow_split_3 = 0.5
	sun.shadow_normal_bias = 1.2
	sun.shadow_bias = 0.04
	root.add_child(sun)
	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.50, 0.60, 0.95)
	moon.transform = Transform3D(Basis.looking_at(Vector3(0.4, -0.8, -0.3), Vector3.UP), Vector3.ZERO)
	root.add_child(moon)
	# Estrellas y nubes ya se renderizan dentro de sky_pasto.gdshader (3 capas Perlin/Worley);
	# omitimos las 2 esferas gigantes redundantes para ahorrar overdraw en Vega y GLES3.
	stars = null
	stars_mat = null
	clouds = null
	clouds_mat = null
	if props != null and props.lamp_pos.size() > 0:
		lamps = StreetLamps.new()
		root.add_child(lamps)
		lamps.setup(props.lamp_pos, rig)
	_update()

func hour_text() -> String:
	var h := int(hour) % 24
	var m := int((hour - floorf(hour)) * 60.0)
	return "%02d:%02d" % [h, m]

## La tecla T recorre estos momentos del dia.
const MOMENTS := [[8.0, "Manana"], [12.0, "Mediodia"], [17.4, "Atardecer"], [21.0, "Noche"]]

func next_moment() -> String:
	var pick: Array = MOMENTS[0]
	for m in MOMENTS:
		if m[0] > hour + 0.2:
			pick = m
			break
	hour = pick[0]
	_update()
	return pick[1]

func skip_hours(h: float) -> void:
	hour = fposmod(hour + h, 24.0)

func _process(delta: float) -> void:
	var pace := 3.0 if (hour > 19.0 or hour < 5.5) else 1.0      # la noche pasa rapido
	hour = fposmod(hour + pace * delta * 24.0 / (day_minutes * 60.0), 24.0)
	if lamps != null and lamps._rig == null:
		lamps._rig = rig
	_update()
	if rig != null and stars != null:
		stars.global_position = (rig as Node3D).global_position
		clouds.global_position = (rig as Node3D).global_position

func _update() -> void:
	var ang := (hour - 6.0) / 12.0 * PI
	var s := sin(ang)
	var dir := Vector3(cos(ang), s, 0.3).normalized()
	sun.transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), Vector3.ZERO)
	var day := clampf(s * 3.0, 0.0, 1.0)
	night = 1.0 - clampf((s + 0.05) * 6.0, 0.0, 1.0)
	var dusk := clampf(1.0 - absf(s) * 2.4, 0.0, 1.0)
	var top_day := Color(0.08, 0.28, 0.72)
	var hor_day := Color(0.46, 0.66, 0.88)
	var top := top_day.lerp(Color(0.015, 0.025, 0.08), 1.0 - day)
	var hor := hor_day.lerp(Color(0.09, 0.13, 0.25), 1.0 - day)
	top = top.lerp(Color(0.22, 0.24, 0.54), dusk * 0.65)
	hor = hor.lerp(Color(0.96, 0.48, 0.22), dusk * 0.88)
	top = top.lerp(Color(0.36, 0.42, 0.50) * (0.16 + 0.84 * day), overcast * 0.72)
	hor = hor.lerp(Color(0.62, 0.66, 0.72) * (0.14 + 0.86 * day), overcast * 0.72)
	var cloud_lit := Color(0.94, 0.94, 0.92).lerp(Color(0.98, 0.60, 0.34), dusk * 0.85).lerp(Color(0.07, 0.09, 0.16), night)
	cloud_lit = cloud_lit.lerp(Color(0.62, 0.66, 0.72) * (0.20 + 0.80 * day), overcast * 0.70)
	var cloud_sh := Color(0.40, 0.50, 0.65).lerp(Color(0.34, 0.22, 0.32), dusk * 0.75).lerp(Color(0.02, 0.03, 0.06), night)
	cloud_sh = cloud_sh.lerp(Color(0.32, 0.36, 0.42) * (0.18 + 0.82 * day), overcast * 0.74)
	var sun_col_now := Color(1.0, 0.94, 0.84).lerp(Color(1.0, 0.46, 0.16), dusk)
	var rain_v := 0.0
	var par := get_parent()
	if par != null and "weather" in par and par.weather != null:
		rain_v = float(par.weather.rain)
	if sky_mat != null:
		sky_mat.set_shader_parameter("top_color", top)
		sky_mat.set_shader_parameter("horizon_color", hor)
		sky_mat.set_shader_parameter("ground_color", top.darkened(0.45))
		sky_mat.set_shader_parameter("sun_color", sun_col_now)
		sky_mat.set_shader_parameter("cloud_lit_color", cloud_lit)
		sky_mat.set_shader_parameter("cloud_shadow_color", cloud_sh)
		sky_mat.set_shader_parameter("overcast", overcast)
		sky_mat.set_shader_parameter("dusk", dusk)
		sky_mat.set_shader_parameter("night", night)
		sky_mat.set_shader_parameter("rain_amt", rain_v)
	env.fog_light_color = hor.lerp(Color(0.95, 0.55, 0.30), dusk * 0.48)
	env.ambient_light_color = Color(0.44, 0.54, 0.72).lerp(Color(0.60, 0.64, 0.70), overcast * 0.82).lerp(Color(0.18, 0.26, 0.50), 1.0 - day)
	env.adjustment_saturation = lerpf(1.12 if _quality >= 1 else 1.05, 0.96, overcast)
	env.adjustment_contrast = lerpf(1.08 if _quality >= 1 else 1.05, 1.04, overcast)
	env.ambient_light_energy = lerpf(0.34 if _quality >= 1 else 0.40, 0.64, 1.0 - day) * (1.0 + 0.40 * overcast * day)
	# Niebla andina fria en amanecer/madrugada y noche del Valle de Atriz (~2.527 m s.n.m.)
	var cold_mist := 0.00055 if (hour < 7.5 or hour > 19.5) else 0.0
	env.fog_density = 0.00014 + 0.00060 * overcast + fog_extra + cold_mist + (0.00020 if dusk > 0.2 else 0.0)
	sun.light_energy = day * (1.0 - 0.48 * overcast) * (0.94 if _quality >= 1 else 0.84)
	sun.shadow_opacity = 1.0 - 0.44 * overcast
	sun.light_color = sun_col_now
	sun.visible = day > 0.01
	moon.light_energy = night * 0.52
	moon.visible = night > 0.01
	if terrain != null and terrain.horizon != null:
		var amb := env.ambient_light_color * env.ambient_light_energy
		var sun_c := sun.light_color * (sun.light_energy if sun.visible else 0.0)
		var moon_c := moon.light_color * (moon.light_energy if moon.visible else 0.0)
		terrain.horizon.set_env(dir, sun_c, Vector3(-0.4, 0.8, 0.3).normalized(), moon_c, amb, hor, cloud_lit, clampf(overcast + fog_extra * 60.0, 0.0, 1.0), day)
	if city != null:
		for m in city.bld_mats:
			(m as ShaderMaterial).set_shader_parameter("night", night)
	if props != null and props.lamp_head_mat != null:
		props.lamp_head_mat.emission_energy_multiplier = night * 3.0
		props.pool_mat.albedo_color = Color(1.0, 0.8, 0.45, night * 0.55)
	if get_parent() != null and "slices" in get_parent() and get_parent().slices != null:
		get_parent().slices.set_night_factor(night)
	if CarModel.head_mat != null:
		CarModel.head_mat.emission_energy_multiplier = 0.3 + night * 3.0
		CarModel.tail_mat.emission_energy_multiplier = 0.4 + night * 1.0
	if lamps != null:
		lamps.night = night
	var lights_on := night > 0.4
	if lights_on != _last_lights:
		_last_lights = lights_on
		get_tree().call_group("headlights", "set_visible", lights_on)
