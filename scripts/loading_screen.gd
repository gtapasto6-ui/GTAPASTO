class_name LoadingScreen
extends CanvasLayer
## GTA PASTO — Fase 13 (Bloque P2): Pantalla de carga cinematografica estilo GTA V.
## Fotos reales del juego en movimiento (Ken Burns + crossfade), tips rotativos de Pasto,
## barra de progreso real y branding discreto de johan-kenneth productions.

const PHOTOS := [
	{"path": "res://assets/loading/loading_01_plaza_day.jpg", "loc": "PLAZA DE NARIÑO · CENTRO HISTÓRICO"},
	{"path": "res://assets/loading/loading_02_plaza_sunset.jpg", "loc": "ATARDECER EN EL CENTRO · SAN JUAN BAUTISTA"},
	{"path": "res://assets/loading/loading_03_plaza_night.jpg", "loc": "NOCHE PASTUSA · FAROLES REPUBLICANOS"},
	{"path": "res://assets/loading/loading_04_plaza_rain.jpg", "loc": "LLUVIA ANDINA · PLAZA DE NARIÑO"},
	{"path": "res://assets/loading/loading_05_terminal_pasto.jpg", "loc": "TERMINAL DE TRANSPORTES DE PASTO"},
	{"path": "res://assets/loading/loading_06_udenar_torobajo.jpg", "loc": "UNIVERSIDAD DE NARIÑO · CAMPUS TOROBAJO"},
	{"path": "res://assets/loading/loading_07_hospital_civil.jpg", "loc": "HOSPITAL CIVIL DE PASTO · ZONA HOSPITALARIA"},
	{"path": "res://assets/loading/loading_08_pandiaco_galeras.jpg", "loc": "PANDIACO · VISTA HACIA EL VOLCÁN GALERAS"},
	{"path": "res://assets/loading/loading_09_centro_calle.jpg", "loc": "CALLES REALES · CENTRO HISTÓRICO"},
	{"path": "res://assets/loading/loading_10_galeras_dusk.jpg", "loc": "VOLCÁN GALERAS · 4.276 M S. N. M."},
	{"path": "res://assets/loading/loading_11_nueva_aranda.jpg", "loc": "NUEVA ARANDA · PERIFERIA ORIENTAL"},
	{"path": "res://assets/loading/loading_12_valle_atriz_night.jpg", "loc": "VALLE DE ATRIZ · SAN JUAN DE PASTO"},
]

const TIPS := [
	{"tag": "DATO DE PASTO", "text": "El Volcán Galeras domina el horizonte occidental a 8,73 km del Centro Histórico con 4.276 m s. n. m."},
	{"tag": "MAPA REAL", "text": "GTA PASTO recrea 48 km² del Valle de Atriz con 31.260 edificios de OpenStreetMap y 451 barrios oficiales."},
	{"tag": "CONSEJO DE JUEGO", "text": "Pulsa M para abrir el mapa completo, filtrar puntos de interés y elegir rutas alternativas por la ciudad."},
	{"tag": "CULTURA PASTUSA", "text": "Visita las tiendas de barrio y restaurantes típicos para probar hervido, cuy asado, empanadas y café nariñense."},
	{"tag": "CONSEJO DE JUEGO", "text": "Pulsa F5 para guardar tu progreso en cualquier momento y F6 para cargar tu última partida guardada."},
	{"tag": "CIUDAD VIVA", "text": "Los 48 cruces semaforizados coordinan el tráfico, los peatones y los buses urbanos del sistema de transporte."},
	{"tag": "CONSEJO DE JUEGO", "text": "Si suben tus estrellas de búsqueda policial, aléjate de las avenidas principales y refúgiate en callejones."},
	{"tag": "PATRIMONIO", "text": "La Plaza de Nariño, el Teatro Imperial y el Campus Torobajo de la Udenar conservan su ubicación cartográfica real."},
	{"tag": "CONSEJO DE JUEGO", "text": "Pulsa E cerca de vehículos para conducir, o frente a tiendas, talleres, bancos y el Hospital Civil para entrar."},
	{"tag": "CLIMA ANDINO", "text": "En Pasto el clima cambia rápido: la neblina de ladera y la lluvia andina alteran la visibilidad y el asfalto."},
	{"tag": "CONSEJO DE JUEGO", "text": "Pulsa J para aceptar trabajos locales de mensajería y transporte, o N para avanzar en la historia de Pasto."},
	{"tag": "NAVEGACIÓN", "text": "El streaming de sectores de 250 × 250 m carga y descarga barrios en tiempo real mientras recorres la ciudad."},
]

var _root: Control
var _img_a: TextureRect
var _img_b: TextureRect
var _active_is_a := true
var _loc_lbl: Label
var _tip_tag: Label
var _tip_lbl: Label
var _status_lbl: Label
var _pct_lbl: Label
var _bar_fill: ColorRect
var _bar_bg: ColorRect

var _rng := RandomNumberGenerator.new()
var _photo_idx := 0
var _tip_idx := 0
var _photo_t := 0.0
var _tip_t := 0.0
var _kb_t := 0.0
var _kb_dir := Vector2(1.0, -0.4)
var _target_pct := 0.05
var _display_pct := 0.05
var _fading_out := false
var _is_android := false
var _tex_cache: Dictionary = {}

func _ready() -> void:
	layer = 10
	_is_android = OS.has_feature("android")
	_rng.randomize()
	_photo_idx = _rng.randi() % PHOTOS.size()
	_tip_idx = _rng.randi() % TIPS.size()
	_build_ui()
	_apply_photo(_img_a, _photo_idx)
	_apply_tip(_tip_idx)

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var bg_black := ColorRect.new()
	bg_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_black.color = Color(0.03, 0.03, 0.04, 1.0)
	_root.add_child(bg_black)

	_img_a = _make_photo_rect()
	_root.add_child(_img_a)
	_img_b = _make_photo_rect()
	_img_b.modulate.a = 0.0
	_root.add_child(_img_b)

	# Gradiente cinematografico superior e inferior (legibilidad editorial sin oscurecer el centro)
	var grad_top := ColorRect.new()
	grad_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	grad_top.offset_bottom = 110
	grad_top.color = Color(0.02, 0.02, 0.03, 0.45)
	_root.add_child(grad_top)

	var grad_bot := ColorRect.new()
	grad_bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	grad_bot.offset_top = -230
	grad_bot.color = Color(0.02, 0.02, 0.03, 0.82)
	_root.add_child(grad_bot)

	var grad_bot_accent := ColorRect.new()
	grad_bot_accent.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	grad_bot_accent.offset_top = -232
	grad_bot_accent.offset_bottom = -230
	grad_bot_accent.color = Color(UITheme.COL_ACCENT.r, UITheme.COL_ACCENT.g, UITheme.COL_ACCENT.b, 0.45)
	_root.add_child(grad_bot_accent)

	# Badge superior izquierdo: ubicacion fotografica real de Pasto
	var loc_panel := PanelContainer.new()
	loc_panel.position = Vector2(36, 28)
	loc_panel.add_theme_stylebox_override("panel", UITheme.panel_box(Color(0.06, 0.06, 0.08, 0.78), Color(1, 1, 1, 0.14), 16, 1, 10))
	_root.add_child(loc_panel)

	var loc_h := HBoxContainer.new()
	loc_h.add_theme_constant_override("separation", 10)
	loc_panel.add_child(loc_h)

	var dot := ColorRect.new()
	dot.custom_minimum_size = Vector2(8, 8)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.color = UITheme.COL_ACCENT
	loc_h.add_child(dot)

	_loc_lbl = Label.new()
	_loc_lbl.text = ""
	UITheme.style_label(_loc_lbl, 12, Color(0.95, 0.95, 0.97), true)
	loc_h.add_child(_loc_lbl)

	# Badge superior derecho: GTA PASTO
	var title_top := Label.new()
	title_top.text = "GTA PASTO  ·  48 KM²"
	title_top.anchor_left = 1.0
	title_top.anchor_right = 1.0
	title_top.offset_left = -280
	title_top.offset_top = 32
	title_top.offset_right = -36
	title_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UITheme.style_label(title_top, 13, Color(0.92, 0.92, 0.95, 0.78), true, true)
	_root.add_child(title_top)

	# Bloque inferior izquierdo: tip rotativo + barra de progreso real
	var info_box := VBoxContainer.new()
	info_box.anchor_left = 0.0
	info_box.anchor_top = 1.0
	info_box.anchor_right = 1.0
	info_box.anchor_bottom = 1.0
	info_box.offset_left = 42
	info_box.offset_top = -205
	info_box.offset_right = -310
	info_box.offset_bottom = -28
	info_box.add_theme_constant_override("separation", 8)
	_root.add_child(info_box)

	_tip_tag = Label.new()
	_tip_tag.text = "DATO DE PASTO"
	UITheme.style_label(_tip_tag, 11, UITheme.COL_ACCENT, true)
	info_box.add_child(_tip_tag)

	_tip_lbl = Label.new()
	_tip_lbl.text = ""
	_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_lbl.custom_minimum_size = Vector2(0, 54)
	UITheme.style_label(_tip_lbl, 17, Color(0.96, 0.96, 0.98), false)
	info_box.add_child(_tip_lbl)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 6)
	info_box.add_child(sp)

	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 12)
	info_box.add_child(status_row)

	_status_lbl = Label.new()
	_status_lbl.text = "Preparando San Juan de Pasto..."
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_label(_status_lbl, 13, UITheme.COL_TEXT_SEC, false)
	status_row.add_child(_status_lbl)

	_pct_lbl = Label.new()
	_pct_lbl.text = "5%"
	UITheme.style_label(_pct_lbl, 14, UITheme.COL_TEXT, true, true)
	status_row.add_child(_pct_lbl)

	# Barra de progreso fina (4 px) con acento Naranja Pastuso
	_bar_bg = ColorRect.new()
	_bar_bg.custom_minimum_size = Vector2(0, 5)
	_bar_bg.color = Color(1.0, 1.0, 1.0, 0.14)
	info_box.add_child(_bar_bg)

	_bar_fill = ColorRect.new()
	_bar_fill.anchor_left = 0.0
	_bar_fill.anchor_top = 0.0
	_bar_fill.anchor_bottom = 1.0
	_bar_fill.anchor_right = 0.05
	_bar_fill.color = UITheme.COL_ACCENT
	_bar_bg.add_child(_bar_fill)

	# Branding discreto inferior derecho: johan-kenneth productions + monograma JK
	var brand := HBoxContainer.new()
	brand.anchor_left = 1.0
	brand.anchor_top = 1.0
	brand.anchor_right = 1.0
	brand.anchor_bottom = 1.0
	brand.offset_left = -286
	brand.offset_top = -94
	brand.offset_right = -36
	brand.offset_bottom = -30
	brand.alignment = BoxContainer.ALIGNMENT_END
	brand.add_theme_constant_override("separation", 12)
	_root.add_child(brand)

	var bt := VBoxContainer.new()
	bt.alignment = BoxContainer.ALIGNMENT_CENTER
	bt.add_theme_constant_override("separation", 1)
	brand.add_child(bt)

	var b1 := Label.new()
	b1.text = "johan-kenneth"
	b1.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UITheme.style_label(b1, 15, Color(1, 1, 1, 0.85), true)
	bt.add_child(b1)

	var b2 := Label.new()
	b2.text = "P R O D U C T I O N S"
	b2.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UITheme.style_label(b2, 9, Color(0.68, 0.68, 0.72, 0.78), false)
	bt.add_child(b2)

	var mono_tex: Texture2D = load("res://assets/branding/jk_monogram.png")
	if mono_tex != null:
		var mono := TextureRect.new()
		mono.texture = mono_tex
		mono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mono.custom_minimum_size = Vector2(40, 40)
		mono.modulate = Color(1, 1, 1, 0.82)
		brand.add_child(mono)

func _make_photo_rect() -> TextureRect:
	var r := TextureRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

func _load_photo_tex(idx: int) -> Texture2D:
	var i := posmod(idx, PHOTOS.size())
	if _tex_cache.has(i):
		return _tex_cache[i]
	var path: String = PHOTOS[i]["path"]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path)
	if tex != null:
		_tex_cache[i] = tex
	return tex

func _apply_photo(rect: TextureRect, idx: int) -> void:
	var i := posmod(idx, PHOTOS.size())
	var tex := _load_photo_tex(i)
	if tex != null:
		rect.texture = tex
	_loc_lbl.text = PHOTOS[i]["loc"]
	_kb_t = 0.0
	_kb_dir = Vector2(1.0 if (i % 2 == 0) else -1.0, -0.45 if (i % 3 == 0) else 0.35)
	var vp := get_viewport().get_visible_rect().size
	rect.pivot_offset = vp * 0.5
	rect.scale = Vector2.ONE
	rect.position = Vector2.ZERO

func _apply_tip(idx: int) -> void:
	var i := posmod(idx, TIPS.size())
	_tip_tag.text = TIPS[i]["tag"]
	_tip_lbl.text = TIPS[i]["text"]

func _process(delta: float) -> void:
	if _fading_out or _root == null:
		return
	# Suavizado visual de barra de progreso (nunca retrocede)
	_display_pct = lerpf(_display_pct, _target_pct, clampf(delta * 8.0, 0.0, 1.0))
	_bar_fill.anchor_right = clampf(_display_pct, 0.02, 1.0)
	_pct_lbl.text = "%d%%" % int(round(_display_pct * 100.0))

	if _is_android:
		return

	# Ken Burns suave sobre la foto activa
	_kb_t += delta
	var active := _img_a if _active_is_a else _img_b
	var vp := get_viewport().get_visible_rect().size
	active.pivot_offset = vp * 0.5
	var k := clampf(_kb_t / 9.0, 0.0, 1.0)
	var sc := lerpf(1.01, 1.09, k)
	active.scale = Vector2(sc, sc)
	active.position = _kb_dir * (k * 14.0)

	# Crossfade automatico si la carga dura > 7.5 s
	_photo_t += delta
	if _photo_t >= 7.5:
		_photo_t = 0.0
		_crossfade_next_photo()

	# Rotacion de tips cada 4.2 s
	_tip_t += delta
	if _tip_t >= 4.2:
		_tip_t = 0.0
		_rotate_tip()

func _crossfade_next_photo() -> void:
	_photo_idx = (_photo_idx + 1) % PHOTOS.size()
	var incoming := _img_b if _active_is_a else _img_a
	var outgoing := _img_a if _active_is_a else _img_b
	_apply_photo(incoming, _photo_idx)
	incoming.modulate.a = 0.0
	_active_is_a = not _active_is_a
	var tw := create_tween().set_parallel(true)
	tw.tween_property(incoming, "modulate:a", 1.0, 1.1).set_trans(Tween.TRANS_SINE)
	tw.tween_property(outgoing, "modulate:a", 0.0, 1.1).set_trans(Tween.TRANS_SINE)

func _rotate_tip() -> void:
	_tip_idx = (_tip_idx + 1) % TIPS.size()
	var tw := create_tween()
	tw.tween_property(_tip_lbl, "modulate:a", 0.0, 0.22)
	tw.tween_callback(func(): _apply_tip(_tip_idx))
	tw.tween_property(_tip_lbl, "modulate:a", 1.0, 0.28)

func set_progress(pct: float, texto: String) -> void:
	_target_pct = clampf(maxf(_target_pct, pct), 0.02, 1.0)
	_status_lbl.text = texto

func set_status_from_text(texto: String) -> void:
	# Extrae el porcentaje real (ej: "Trazando las calles... 20%") si viene en el texto
	var clean := texto.strip_edges()
	var pct := _target_pct
	var re := RegEx.new()
	re.compile("(\\d{1,3})%")
	var m := re.search(clean)
	if m != null:
		pct = clampf(float(m.get_string(1).to_int()) / 100.0, 0.02, 1.0)
	set_progress(pct, clean)

func set_error(msg: String) -> void:
	_tip_tag.text = "ERROR DE CARGA"
	_tip_tag.add_theme_color_override("font_color", UITheme.COL_DANGER)
	_status_lbl.text = msg
	_bar_fill.color = UITheme.COL_DANGER

func show_slide_for_capture(photo_idx: int, tip_idx: int, pct: float, status: String) -> void:
	_photo_idx = posmod(photo_idx, PHOTOS.size())
	_tip_idx = posmod(tip_idx, TIPS.size())
	_active_is_a = true
	_img_a.modulate.a = 1.0
	_img_b.modulate.a = 0.0
	_apply_photo(_img_a, _photo_idx)
	_apply_tip(_tip_idx)
	_target_pct = clampf(pct, 0.02, 1.0)
	_display_pct = _target_pct
	_bar_fill.anchor_right = _display_pct
	_pct_lbl.text = "%d%%" % int(round(_display_pct * 100.0))
	_status_lbl.text = status

func finish_and_fade() -> void:
	if _fading_out:
		return
	_fading_out = true
	_target_pct = 1.0
	_display_pct = 1.0
	_bar_fill.anchor_right = 1.0
	_pct_lbl.text = "100%"
	_status_lbl.text = "Bienvenido a San Juan de Pasto"
	if DisplayServer.get_name() == "headless":
		queue_free()
		return
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.72).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(queue_free)
