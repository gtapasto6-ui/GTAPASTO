class_name MainMenu
extends Control
## GTA PASTO — Fase 13 (Bloque P1.3): Menu principal comercial redisenado con fondo
## animado (Ken Burns + parallax suave de Pasto), branding "johan-kenneth productions",
## modales de Estadisticas/Creditos/Ajustes y transicion cinematografica a pantalla de carga.

static var pending_load_save := false

var _bg_a: TextureRect
var _bg_b: TextureRect
var _bg_pool: Array[Texture2D] = []
var _bg_idx := 0
var _bg_time := 0.0
var _bg_showing_a := true
var _modal: PanelContainer
var _modal_title: Label
var _modal_body: Label
var _modal_wrap: ColorRect
var _fade: ColorRect
var _fade_mono: TextureRect
var _busy := false
var _capture_dir := ""

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.build_theme()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-menu="):
			_capture_dir = a.substr(15)

	_load_bg_pool()
	_build_background()
	_build_layout()
	_build_modal()
	_build_fade_overlay()

	# Fade-in limpio desde el splash
	_fade.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", 0.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	if _capture_dir != "":
		call_deferred("_run_captures")

func _load_bg_pool() -> void:
	var candidates := [
		"res://assets/loading/loading_02_plaza_sunset.jpg",
		"res://assets/loading/loading_01_plaza_day.jpg",
		"res://assets/loading/loading_03_plaza_night.jpg",
		"res://assets/loading/loading_08_pandiaco_galeras.jpg",
	]
	for p in candidates:
		if ResourceLoader.exists(p):
			var t := load(p) as Texture2D
			if t != null:
				_bg_pool.append(t)
	# Respaldo si aun no se ha generado assets/loading
	if _bg_pool.is_empty():
		var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
		for y in 64:
			var k := float(y) / 63.0
			var c := Color(0.08, 0.11, 0.19).lerp(Color(0.24, 0.13, 0.10), k)
			for x in 64:
				img.set_pixel(x, y, c)
		_bg_pool.append(ImageTexture.create_from_image(img))

func _build_background() -> void:
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.clip_contents = true
	add_child(holder)

	_bg_a = _make_bg_rect(_bg_pool[0])
	holder.add_child(_bg_a)
	_bg_b = _make_bg_rect(_bg_pool[1 % _bg_pool.size()])
	_bg_b.modulate.a = 0.0
	holder.add_child(_bg_b)

	# Gradiente editorial oscuro a la izquierda para legibilidad perfecta del menu
	var grad_img := Image.create(256, 4, false, Image.FORMAT_RGBA8)
	for x in 256:
		var t := float(x) / 255.0
		var a := clampf(0.88 * pow(1.0 - t, 1.35) + 0.18, 0.16, 0.90)
		for y in 4:
			grad_img.set_pixel(x, y, Color(0.03, 0.035, 0.05, a))
	var grad := TextureRect.new()
	grad.texture = ImageTexture.create_from_image(grad_img)
	grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grad.set_anchors_preset(Control.PRESET_FULL_RECT)
	grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(grad)

func _make_bg_rect(tex: Texture2D) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.offset_left = -40
	tr.offset_top = -30
	tr.offset_right = 40
	tr.offset_bottom = 30
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

func _build_layout() -> void:
	# Columna izquierda editorial
	var col := VBoxContainer.new()
	col.anchor_left = 0.0
	col.anchor_top = 0.0
	col.anchor_bottom = 1.0
	col.offset_left = 68
	col.offset_right = 468
	col.offset_top = 56
	col.offset_bottom = -56
	col.add_theme_constant_override("separation", 10)
	add_child(col)

	var tag := Label.new()
	tag.text = "SAN JUAN DE PASTO  ·  NARIÑO  ·  48 KM² REALES"
	tag.add_theme_font_override("font", UITheme.font_bold())
	tag.add_theme_font_size_override("font_size", 12)
	tag.add_theme_color_override("font_color", UITheme.COL_ACCENT)
	col.add_child(tag)

	var title := Label.new()
	title.text = "GTA PASTO"
	title.add_theme_font_override("font", UITheme.font_bold())
	title.add_theme_font_size_override("font_size", 62)
	title.add_theme_color_override("font_color", UITheme.COL_TEXT)
	col.add_child(title)

	var bar := ColorRect.new()
	bar.color = UITheme.COL_ACCENT
	bar.custom_minimum_size = Vector2(92, 4)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(bar)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 22)
	col.add_child(sp)

	var has_save := SaveSystem.has_save()
	var b_cont := _menu_btn("Continuar partida", func(): _start_world(true), has_save)
	b_cont.disabled = not has_save
	col.add_child(b_cont)

	col.add_child(_menu_btn("Nueva partida", func(): _start_world(false), not has_save))
	var b_load := _menu_btn("Cargar partida guardada", func(): _start_world(true), false)
	b_load.disabled = not has_save
	col.add_child(b_load)
	col.add_child(_menu_btn("Ajustes gráficos y audio", _open_quick_settings, false))
	col.add_child(_menu_btn("Estadísticas de Pasto", _open_stats_modal, false))
	col.add_child(_menu_btn("Créditos", _open_credits_modal, false))
	if not OS.has_feature("android"):
		col.add_child(_menu_btn("Salir al escritorio", func(): get_tree().quit(0), false))

	# Sello discreto del estudio "johan-kenneth productions" abajo a la derecha
	var brand_box := HBoxContainer.new()
	brand_box.anchor_left = 1.0
	brand_box.anchor_top = 1.0
	brand_box.anchor_right = 1.0
	brand_box.anchor_bottom = 1.0
	brand_box.offset_left = -360
	brand_box.offset_right = -36
	brand_box.offset_top = -78
	brand_box.offset_bottom = -26
	brand_box.alignment = BoxContainer.ALIGNMENT_END
	brand_box.add_theme_constant_override("separation", 12)
	add_child(brand_box)

	var btxt := VBoxContainer.new()
	btxt.alignment = BoxContainer.ALIGNMENT_CENTER
	var bl1 := Label.new()
	bl1.text = "johan-kenneth"
	bl1.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bl1.add_theme_font_override("font", UITheme.font_bold())
	bl1.add_theme_font_size_override("font_size", 16)
	bl1.add_theme_color_override("font_color", Color(0.95, 0.95, 0.96, 0.85))
	btxt.add_child(bl1)
	var bl2 := Label.new()
	bl2.text = "P R O D U C T I O N S"
	bl2.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bl2.add_theme_font_override("font", UITheme.font_regular())
	bl2.add_theme_font_size_override("font_size", 10)
	bl2.add_theme_color_override("font_color", Color(0.72, 0.75, 0.80, 0.72))
	btxt.add_child(bl2)
	brand_box.add_child(btxt)

	var bmono := TextureRect.new()
	if ResourceLoader.exists("res://assets/branding/jk_monogram.png"):
		bmono.texture = load("res://assets/branding/jk_monogram.png") as Texture2D
	bmono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bmono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bmono.custom_minimum_size = Vector2(44, 44)
	bmono.modulate.a = 0.86
	brand_box.add_child(bmono)

	# Version y renderer en esquina superior derecha
	var ver := Label.new()
	var rm := "Forward+ Vulkan" if GraphicsProfiles.is_forward_plus() else "GL Compatibility"
	ver.text = "v1.13  ·  %s  ·  Perfil: %s" % [rm, GraphicsProfiles.NAMES[GraphicsProfiles.saved_level()]]
	ver.anchor_left = 1.0
	ver.anchor_right = 1.0
	ver.offset_left = -460
	ver.offset_right = -36
	ver.offset_top = 28
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver.add_theme_font_override("font", UITheme.font_mono())
	ver.add_theme_font_size_override("font_size", 12)
	ver.add_theme_color_override("font_color", Color(0.80, 0.83, 0.88, 0.72))
	add_child(ver)

func _menu_btn(txt: String, cb: Callable, primary: bool) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(320, 46)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if primary:
		UITheme.style_primary_button(b)
	UITheme.attach_hover_anim(b)
	b.pressed.connect(func():
		UITheme.play_click(self)
		cb.call()
	)
	return b

func _build_modal() -> void:
	_modal_wrap = ColorRect.new()
	_modal_wrap.color = Color(0.0, 0.0, 0.0, 0.65)
	_modal_wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_wrap.visible = false
	add_child(_modal_wrap)

	_modal = PanelContainer.new()
	_modal.set_anchors_preset(Control.PRESET_CENTER)
	_modal.offset_left = -320
	_modal.offset_right = 320
	_modal.offset_top = -220
	_modal.offset_bottom = 220
	_modal.add_theme_stylebox_override("panel", UITheme.panel_box(UITheme.COL_PANEL, UITheme.COL_ACCENT, 14, 2, 24))
	_modal_wrap.add_child(_modal)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	_modal.add_child(vb)

	_modal_title = Label.new()
	_modal_title.add_theme_font_override("font", UITheme.font_bold())
	_modal_title.add_theme_font_size_override("font_size", 24)
	_modal_title.add_theme_color_override("font_color", UITheme.COL_ACCENT)
	vb.add_child(_modal_title)

	_modal_body = Label.new()
	_modal_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_modal_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_modal_body.add_theme_font_size_override("font_size", 15)
	vb.add_child(_modal_body)

	var close_b := Button.new()
	close_b.text = "Cerrar"
	UITheme.style_primary_button(close_b)
	close_b.pressed.connect(func():
		UITheme.play_click(self)
		_modal_wrap.visible = false
	)
	vb.add_child(close_b)

func _show_modal(t: String, body: String) -> void:
	_modal_title.text = t
	_modal_body.text = body
	_modal_wrap.visible = true
	_modal.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_modal, "modulate:a", 1.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _open_quick_settings() -> void:
	var next_lv := (GraphicsProfiles.saved_level() + 1) % 4
	GraphicsProfiles.save(next_lv)
	_show_modal("Ajustes Gráficos",
		"Perfil guardado actualizado a: %s\n\n" % GraphicsProfiles.NAMES[next_lv] +
		"• BAJO / MEDIO: recomendados para GPUs integradas (GL Compatibility).\n" +
		"• ALTO: mayor distancia de dibujado y sombras de vegetación.\n" +
		"• ULTRA: modo opcional con Forward+ (Vulkan: SDFGI, SSR, niebla volumétrica) solo para GPU dedicada.\n\n" +
		"Los ajustes completos de audio, cámara, minimapa y controles están disponibles dentro de la partida en Pausa (ESC) → Ajustes."
	)

func _open_stats_modal() -> void:
	var has_s := SaveSystem.has_save()
	var s_txt := "Partida guardada detectada en user://pasto_save.json." if has_s else "Todavía no hay una partida guardada."
	_show_modal("San Juan de Pasto — Datos del Mundo",
		"%s\n\n" % s_txt +
		"• Territorio real jugable: 48,001 km² (Valle de Atriz, Nariño)\n" +
		"• Edificios cartográficos OSM: 31.260 en 663 sectores de 250×250 m\n" +
		"• Red vial real: 5.371 vías (97,91 % conectadas) y 48 semáforos\n" +
		"• Barrios registrados: 451  |  POIs: 958  |  Interiores 3D: 6 tipologías\n" +
		"• Horizonte real: Volcán Galeras a 8,73 km al oeste de Plaza de Nariño"
	)

func _open_credits_modal() -> void:
	_show_modal("Créditos — johan-kenneth productions",
		"GTA PASTO\nUna producción original de johan-kenneth productions\nSan Juan de Pasto, Nariño, Colombia\n\n" +
		"• Motor gráfico: Godot Engine 4.7.2 (GL Compatibility & Forward+)\n" +
		"• Modelado 3D: Blender 4.2.23 LTS\n" +
		"• Cartografía urbana: OpenStreetMap contributors (ODbL) y Geoportal Oficial de Pasto\n" +
		"• Modelo digital de elevación: SRTM GL1 (NASA/ESA)\n" +
		"• Tipografía: Noto Sans (SIL OFL) & DejaVu Sans Mono"
	)

func _build_fade_overlay() -> void:
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	add_child(_fade)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.add_child(cc)
	_fade_mono = TextureRect.new()
	if ResourceLoader.exists("res://assets/branding/jk_monogram.png"):
		_fade_mono.texture = load("res://assets/branding/jk_monogram.png") as Texture2D
	_fade_mono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fade_mono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_fade_mono.custom_minimum_size = Vector2(76, 76)
	_fade_mono.modulate.a = 0.0
	cc.add_child(_fade_mono)

func _start_world(load_save: bool) -> void:
	if _busy:
		return
	_busy = true
	pending_load_save = load_save
	_fade_mono.modulate.a = 0.85
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", 1.0, 0.50).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tw.finished
	get_tree().change_scene_to_file("res://main.tscn")

func _process(delta: float) -> void:
	_bg_time += delta
	# Ken Burns lento + parallax sutil con el raton
	var mp := get_viewport().get_mouse_position()
	var vs := get_viewport_rect().size
	var px := ((mp.x / maxf(vs.x, 1.0)) - 0.5) * -18.0
	var py := ((mp.y / maxf(vs.y, 1.0)) - 0.5) * -12.0
	var sc := 1.0 + 0.055 * (0.5 + 0.5 * sin(_bg_time * 0.25))
	var active_bg := _bg_a if _bg_showing_a else _bg_b
	active_bg.pivot_offset = active_bg.size * 0.5
	active_bg.scale = Vector2(sc, sc)
	active_bg.position = Vector2(px - 40.0, py - 30.0)
	if _bg_pool.size() > 1 and _bg_time > 9.0:
		_bg_time = 0.0
		_bg_idx = (_bg_idx + 1) % _bg_pool.size()
		var nxt := _bg_b if _bg_showing_a else _bg_a
		var cur := _bg_a if _bg_showing_a else _bg_b
		nxt.texture = _bg_pool[_bg_idx]
		nxt.modulate.a = 0.0
		_bg_showing_a = not _bg_showing_a
		var tw := create_tween().set_parallel(true)
		tw.tween_property(nxt, "modulate:a", 1.0, 1.2)
		tw.tween_property(cur, "modulate:a", 0.0, 1.2)

func _run_captures() -> void:
	DirAccess.make_dir_recursive_absolute(_capture_dir)
	await get_tree().create_timer(0.8).timeout
	var img1 := get_viewport().get_texture().get_image()
	img1.save_png(_capture_dir + "/p1_05_main_menu.png")
	print("[menu_cap] Saved p1_05_main_menu.png")
	_open_credits_modal()
	await get_tree().create_timer(0.4).timeout
	var img2 := get_viewport().get_texture().get_image()
	img2.save_png(_capture_dir + "/p1_06_main_menu_credits.png")
	print("[menu_cap] Saved p1_06_main_menu_credits.png")
	get_tree().quit(0)
