class_name StartupSplash
extends Control
## GTA PASTO — Fase 13 (Bloque P1): Pantalla de arranque cinematografica estilo Apple
## con branding "johan-kenneth productions", sonido armonico original, respiracion sutil y skip.

var _monogram: TextureRect
var _title: Label
var _sub: Label
var _accent_bar: ColorRect
var _fade_overlay: ColorRect
var _skip_lbl: Label
var _audio: AudioStreamPlayer
var _done := false
var _capture_dir := ""

func _ready() -> void:
	# Permitir salto directo al mundo para pruebas automatizadas (--shot= o --direct-world)
	var uargs := OS.get_cmdline_user_args()
	for a in uargs:
		if a.begins_with("--shot=") or a == "--direct-world":
			get_tree().call_deferred("change_scene_to_file", "res://main.tscn")
			return
		elif a.begins_with("--capture-splash="):
			_capture_dir = a.substr(17)

	set_anchors_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.offset_left = -360
	vbox.offset_right = 360
	vbox.offset_top = -220
	vbox.offset_bottom = 220
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	add_child(vbox)

	# Monograma geometrico JK
	var mono_wrap := CenterContainer.new()
	mono_wrap.custom_minimum_size = Vector2(0, 176)
	vbox.add_child(mono_wrap)
	_monogram = TextureRect.new()
	if ResourceLoader.exists("res://assets/branding/jk_monogram.png"):
		_monogram.texture = load("res://assets/branding/jk_monogram.png") as Texture2D
	_monogram.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_monogram.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_monogram.custom_minimum_size = Vector2(160, 160)
	_monogram.pivot_offset = Vector2(80, 80)
	_monogram.modulate.a = 0.0
	_monogram.scale = Vector2(0.94, 0.94)
	mono_wrap.add_child(_monogram)

	# Tipografia principal "johan-kenneth"
	_title = Label.new()
	_title.text = "johan-kenneth"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_override("font", UITheme.font_bold())
	_title.add_theme_font_size_override("font_size", 46)
	_title.add_theme_color_override("font_color", UITheme.COL_TEXT)
	_title.modulate.a = 0.0
	vbox.add_child(_title)

	# Subtitulo con tracking amplio "P R O D U C T I O N S"
	_sub = Label.new()
	_sub.text = "P  R  O  D  U  C  T  I  O  N  S"
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.add_theme_font_override("font", UITheme.font_regular())
	_sub.add_theme_font_size_override("font_size", 15)
	_sub.add_theme_color_override("font_color", UITheme.COL_TEXT_SEC)
	_sub.modulate.a = 0.0
	vbox.add_child(_sub)

	var bar_wrap := CenterContainer.new()
	bar_wrap.custom_minimum_size = Vector2(0, 14)
	vbox.add_child(bar_wrap)
	_accent_bar = ColorRect.new()
	_accent_bar.color = UITheme.COL_ACCENT
	_accent_bar.custom_minimum_size = Vector2(84, 2)
	_accent_bar.modulate.a = 0.0
	bar_wrap.add_child(_accent_bar)

	# Indicador discreto de salto
	_skip_lbl = Label.new()
	_skip_lbl.text = "Pulsa cualquier tecla para continuar"
	_skip_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_skip_lbl.offset_top = -46
	_skip_lbl.offset_bottom = -18
	_skip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skip_lbl.add_theme_font_override("font", UITheme.font_regular())
	_skip_lbl.add_theme_font_size_override("font_size", 12)
	_skip_lbl.add_theme_color_override("font_color", Color(0.55, 0.58, 0.62, 0.55))
	_skip_lbl.modulate.a = 0.0
	add_child(_skip_lbl)

	_fade_overlay = ColorRect.new()
	_fade_overlay.color = Color.BLACK
	_fade_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_overlay.modulate.a = 0.0
	add_child(_fade_overlay)

	# Sonido de arranque armonico original
	_audio = AudioStreamPlayer.new()
	if ResourceLoader.exists("res://assets/audio/branding/startup_chime.ogg"):
		_audio.stream = load("res://assets/audio/branding/startup_chime.ogg") as AudioStream
	_audio.volume_db = -6.0
	add_child(_audio)

	_run_sequence()

func _cap(name_s: String) -> void:
	if _capture_dir == "" or DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(_capture_dir)
	var img := get_viewport().get_texture().get_image()
	img.save_png(_capture_dir + "/" + name_s)
	print("[splash_cap] Saved ", _capture_dir + "/" + name_s)

func _run_sequence() -> void:
	var fast := OS.has_feature("android")
	var k := 0.55 if fast else 1.0

	# 0.0 - 0.3 s: negro absoluto
	await get_tree().create_timer(0.30 * k).timeout
	if _done: return

	# 0.3 - 1.0 s: entrada del monograma (Cubic ease_out) + chime armonico
	if _audio.stream != null and DisplayServer.get_name() != "headless":
		_audio.play()
	var tw1 := create_tween().set_parallel(true)
	tw1.tween_property(_monogram, "modulate:a", 1.0, 0.70 * k).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw1.tween_property(_monogram, "scale", Vector2.ONE, 0.70 * k).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.36 * k).timeout
	if _done: return
	_cap("p1_01_splash_enter.png")
	await tw1.finished
	if _done: return
	_cap("p1_02_splash_logo.png")

	# 1.0 - 1.8 s: texto "johan-kenneth" y 200 ms despues "PRODUCTIONS" (efecto Apple)
	var tw2 := create_tween()
	tw2.tween_property(_title, "modulate:a", 1.0, 0.55 * k).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.20 * k).timeout
	if _done: return
	var tw3 := create_tween().set_parallel(true)
	tw3.tween_property(_sub, "modulate:a", 1.0, 0.55 * k).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw3.tween_property(_accent_bar, "modulate:a", 1.0, 0.55 * k).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw3.tween_property(_skip_lbl, "modulate:a", 1.0, 0.50 * k)
	await tw3.finished
	if _done: return
	_cap("p1_03_splash_full.png")

	# 1.8 - 2.6 s: respiracion sutil del logo
	var tw4 := create_tween()
	tw4.tween_property(_monogram, "scale", Vector2(1.014, 1.014), 0.40 * k).set_trans(Tween.TRANS_SINE)
	tw4.tween_property(_monogram, "scale", Vector2.ONE, 0.40 * k).set_trans(Tween.TRANS_SINE)
	await tw4.finished
	if _done: return

	# 2.6 - 3.3 s: fade-out limpio hacia negro -> menu principal
	var tw5 := create_tween().set_parallel(true)
	tw5.tween_property(_fade_overlay, "modulate:a", 1.0, 0.65 * k).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(0.32 * k).timeout
	if _done: return
	_cap("p1_04_splash_fadeout.png")
	await tw5.finished
	_finish()

func _unhandled_input(event: InputEvent) -> void:
	if _done or _capture_dir != "":
		return
	if (event is InputEventKey and event.pressed) or (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		_finish()

func _finish() -> void:
	if _done:
		return
	_done = true
	if _capture_dir != "":
		get_tree().quit(0)
		return
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
