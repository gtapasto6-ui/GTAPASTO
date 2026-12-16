class_name PostProcessManager
extends CanvasLayer
## GTA PASTO — Fase 12 (Bloque N1): Gestor de postprocesado fullscreen para GL Compatibility.
## Opera en CanvasLayer.layer = 0 (sobre la escena 3D, estrictamente debajo del HUD layer 1,
## TouchControls layer 12, GPS layer 20 y PauseMenu layer 25). Se desactiva en Android o
## si el coste medido compromete el presupuesto de frametime.

var rect: ColorRect
var mat: ShaderMaterial
var enabled := true
var _dn: DayNight
var _profile := 1
var _android_disabled := false

func setup(dn: DayNight) -> void:
	_dn = dn
	layer = 0
	rect = ColorRect.new()
	rect.name = "PostProcessRect"
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/postprocess_pasto.gdshader")
	rect.material = mat
	add_child(rect)
	if OS.has_feature("android") or DisplayServer.get_name() == "headless":
		_android_disabled = true
		set_enabled(false)
	else:
		apply_profile(GraphicsProfiles.saved_level())

func set_enabled(on: bool) -> void:
	enabled = on and not _android_disabled
	visible = enabled
	if rect != null:
		rect.visible = enabled

func apply_profile(lv: int) -> void:
	_profile = clampi(lv, 0, 3)
	if mat == null:
		return
	if _android_disabled:
		set_enabled(false)
		return
	# En Forward+ (ULTRA) el motor usa su propio glow/bloom HDR; mantenemos solo grading + vineta muy suave
	var is_forward := RenderingServer.get_current_rendering_method() != "gl_compatibility"
	match _profile:
		0: # BAJO: bloom rapido 9-tap ligero, sin grano, sharpen suave
			mat.set_shader_parameter("bloom_quality", 0 if is_forward else 1)
			mat.set_shader_parameter("bloom_threshold", 0.88)
			mat.set_shader_parameter("bloom_strength", 0.18)
			mat.set_shader_parameter("bloom_radius", 1.9)
			mat.set_shader_parameter("sharpen_strength", 0.16)
			mat.set_shader_parameter("vignette_strength", 0.15)
			mat.set_shader_parameter("vignette_radius", 0.80)
			mat.set_shader_parameter("film_grain_strength", 0.0)
			mat.set_shader_parameter("contrast_boost", 1.04)
			mat.set_shader_parameter("saturation_boost", 1.05)
			mat.set_shader_parameter("fog_influence", 0.03)
		1: # MEDIO: bloom dual-ring 17-tap cinematografico, grano sutil, split-toning andino
			mat.set_shader_parameter("bloom_quality", 0 if is_forward else 2)
			mat.set_shader_parameter("bloom_threshold", 0.85)
			mat.set_shader_parameter("bloom_strength", 0.28)
			mat.set_shader_parameter("bloom_radius", 2.3)
			mat.set_shader_parameter("sharpen_strength", 0.24)
			mat.set_shader_parameter("vignette_strength", 0.21)
			mat.set_shader_parameter("vignette_radius", 0.78)
			mat.set_shader_parameter("film_grain_strength", 0.014)
			mat.set_shader_parameter("contrast_boost", 1.06)
			mat.set_shader_parameter("saturation_boost", 1.08)
			mat.set_shader_parameter("fog_influence", 0.05)
		_: # ALTO / ULTRA
			mat.set_shader_parameter("bloom_quality", 0 if is_forward else 2)
			mat.set_shader_parameter("bloom_threshold", 0.82)
			mat.set_shader_parameter("bloom_strength", 0.34)
			mat.set_shader_parameter("bloom_radius", 2.6)
			mat.set_shader_parameter("sharpen_strength", 0.26)
			mat.set_shader_parameter("vignette_strength", 0.23)
			mat.set_shader_parameter("vignette_radius", 0.76)
			mat.set_shader_parameter("film_grain_strength", 0.017)
			mat.set_shader_parameter("contrast_boost", 1.07)
			mat.set_shader_parameter("saturation_boost", 1.09)
			mat.set_shader_parameter("fog_influence", 0.06)
	set_enabled(true)

func _process(_delta: float) -> void:
	if not enabled or mat == null or _dn == null or _dn.env == null:
		return
	mat.set_shader_parameter("fog_color", _dn.env.fog_light_color)
	mat.set_shader_parameter("night_factor", _dn.night)
	var ang := (_dn.hour - 6.0) / 12.0 * PI
	var dusk := clampf(1.0 - absf(sin(ang)) * 2.4, 0.0, 1.0)
	mat.set_shader_parameter("dusk_factor", dusk)
