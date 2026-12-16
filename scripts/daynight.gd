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
var sky_mat: ProceduralSkyMaterial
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
		env.tonemap_exposure = 1.06
		env.tonemap_white = 1.85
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
	sky_mat = ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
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
	stars_mat = ShaderMaterial.new()
	stars_mat.shader = load("res://shaders/stars.gdshader")
	var sm := SphereMesh.new()
	sm.radius = 24800.0
	sm.height = 49600.0
	sm.radial_segments = 32
	sm.rings = 16
	stars = MeshInstance3D.new()
	stars.mesh = sm
	stars.material_override = stars_mat
	stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(stars)
	clouds_mat = ShaderMaterial.new()
	clouds_mat.shader = load("res://shaders/clouds.gdshader")
	var cm := SphereMesh.new()
	cm.radius = 24500.0
	cm.height = 49000.0
	cm.radial_segments = 32
	cm.rings = 16
	clouds = MeshInstance3D.new()
	clouds.mesh = cm
	clouds.material_override = clouds_mat
	clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(clouds)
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
	var top_day := Color(0.18, 0.42, 0.80)
	var hor_day := Color(0.72, 0.80, 0.88)
	var top := top_day.lerp(Color(0.02, 0.03, 0.09), 1.0 - day)
	var hor := hor_day.lerp(Color(0.14, 0.18, 0.30), 1.0 - day)
	top = top.lerp(Color(0.30, 0.34, 0.62), dusk * 0.6)
	hor = hor.lerp(Color(0.98, 0.58, 0.32), dusk * 0.85)
	top = top.lerp(Color(0.46, 0.50, 0.56) * (0.15 + 0.85 * day), overcast * 0.9)
	hor = hor.lerp(Color(0.70, 0.72, 0.75) * (0.12 + 0.88 * day), overcast * 0.9)
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = hor
	sky_mat.ground_horizon_color = hor
	sky_mat.ground_bottom_color = top.darkened(0.3)
	env.fog_light_color = hor.lerp(Color(0.95, 0.62, 0.38), dusk * 0.45)
	env.ambient_light_color = Color(0.52, 0.60, 0.74).lerp(Color(0.68, 0.72, 0.78), overcast * 0.9).lerp(Color(0.22, 0.30, 0.54), 1.0 - day)
	env.adjustment_saturation = lerpf(1.12 if _quality >= 1 else 1.04, 0.96, overcast)
	env.adjustment_contrast = lerpf(1.11 if _quality >= 1 else 1.06, 1.05, overcast)
	env.ambient_light_energy = lerpf(0.38 if _quality >= 1 else 0.45, 0.72, 1.0 - day) * (1.0 + 0.55 * overcast * day)
	# Niebla andina fria en amanecer/madrugada y noche del Valle de Atriz (~2.527 m s.n.m.)
	var cold_mist := 0.00055 if (hour < 7.5 or hour > 19.5) else 0.0
	env.fog_density = 0.00014 + 0.00065 * overcast + fog_extra + cold_mist + (0.00018 if dusk > 0.2 else 0.0)
	sun.light_energy = day * (1.0 - 0.55 * overcast) * (1.08 if _quality >= 1 else 0.85)
	sun.shadow_opacity = 1.0 - 0.48 * overcast
	sun.light_color = Color(1.0, 0.95, 0.85).lerp(Color(1.0, 0.48, 0.18), dusk)
	sun.visible = day > 0.01
	moon.light_energy = night * 0.5
	moon.visible = night > 0.01
	if clouds_mat != null:
		var cc := Color(1, 1, 1).lerp(Color(1.0, 0.62, 0.45), dusk * 0.8).lerp(Color(0.05, 0.06, 0.11), night)
		cc = cc.lerp(Color(0.60, 0.62, 0.66) * (0.2 + 0.8 * day), overcast * 0.8)
		clouds_mat.set_shader_parameter("sun_col", cc)
		clouds_mat.set_shader_parameter("cover", lerpf(0.55, 0.92, overcast))
		if terrain != null and terrain.horizon != null:
			# las montanas reciben la misma luz, bruma y nubes que el cielo
			var amb := env.ambient_light_color * env.ambient_light_energy
			var sun_c := sun.light_color * (sun.light_energy if sun.visible else 0.0)
			var moon_c := moon.light_color * (moon.light_energy if moon.visible else 0.0)
			terrain.horizon.set_env(dir, sun_c, Vector3(-0.4, 0.8, 0.3).normalized(), moon_c, amb, hor, cc, clampf(overcast + fog_extra * 60.0, 0.0, 1.0), day)
	if stars_mat != null:
		stars_mat.set_shader_parameter("night", night)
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
