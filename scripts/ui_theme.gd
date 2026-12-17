class_name UITheme
extends RefCounted
## GTA PASTO — Fase 13 (Bloque P3.1): Sistema visual unificado estilo producto comercial
## para "johan-kenneth productions". Paleta Apple-minimalista + acento Naranja Pastuso (#E85D2C).

const COL_BG := Color(0.039, 0.039, 0.043, 1.0)         # #0A0A0B
const COL_PANEL := Color(0.095, 0.102, 0.118, 0.88)     # #181A1E @ 88%
const COL_CARD := Color(0.135, 0.145, 0.165, 0.92)
const COL_BORDER := Color(1.0, 1.0, 1.0, 0.12)
const COL_TEXT := Color(0.98, 0.98, 0.98, 1.0)          # #FAFAFA
const COL_TEXT_SEC := Color(0.58, 0.61, 0.66, 1.0)      # #949BA8
const COL_ACCENT := Color(0.91, 0.365, 0.173, 1.0)      # #E85D2C Naranja Pastuso
const COL_ACCENT_HI := Color(0.98, 0.48, 0.27, 1.0)
const COL_DANGER := Color(0.898, 0.243, 0.243, 1.0)     # #E53E3E
const COL_SUCCESS := Color(0.22, 0.631, 0.412, 1.0)     # #38A169
const COL_GOLD := Color(0.98, 0.80, 0.26, 1.0)

static var _f_reg: Font
static var _f_bold: Font
static var _f_mono: Font
static var _theme: Theme
static var _click_wav: AudioStreamWAV

static func font_regular() -> Font:
	if _f_reg == null:
		if ResourceLoader.exists("res://assets/fonts/NotoSans-Regular.ttf"):
			_f_reg = load("res://assets/fonts/NotoSans-Regular.ttf") as Font
		else:
			_f_reg = ThemeDB.fallback_font
	return _f_reg

static func font_bold() -> Font:
	if _f_bold == null:
		if ResourceLoader.exists("res://assets/fonts/NotoSans-Bold.ttf"):
			_f_bold = load("res://assets/fonts/NotoSans-Bold.ttf") as Font
		else:
			_f_bold = font_regular()
	return _f_bold

static func font_mono() -> Font:
	if _f_mono == null:
		if ResourceLoader.exists("res://assets/fonts/DejaVuSansMono-Bold.ttf"):
			_f_mono = load("res://assets/fonts/DejaVuSansMono-Bold.ttf") as Font
		else:
			_f_mono = font_bold()
	return _f_mono

static func panel_box(bg: Color = COL_PANEL, border: Color = COL_BORDER, radius: int = 12, border_w: int = 1, pad: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0, 6)
	sb.anti_aliasing = true
	return sb

static func btn_box(bg: Color, border: Color, radius: int = 8, bw: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	sb.anti_aliasing = true
	return sb

static func build_theme() -> Theme:
	if _theme != null:
		return _theme
	var th := Theme.new()
	th.default_font = font_regular()
	th.default_font_size = 16
	th.set_color("font_color", "Label", COL_TEXT)
	th.set_color("font_color", "Button", COL_TEXT)
	th.set_color("font_hover_color", "Button", Color.WHITE)
	th.set_color("font_pressed_color", "Button", Color.WHITE)
	th.set_color("font_disabled_color", "Button", Color(0.45, 0.47, 0.52))
	th.set_font("font", "Button", font_bold())
	th.set_font_size("font_size", "Button", 16)
	th.set_stylebox("normal", "Button", btn_box(Color(0.14, 0.15, 0.18, 0.90), COL_BORDER, 8, 1))
	th.set_stylebox("hover", "Button", btn_box(Color(0.20, 0.21, 0.26, 0.96), COL_ACCENT, 8, 2))
	th.set_stylebox("pressed", "Button", btn_box(COL_ACCENT.darkened(0.18), COL_ACCENT_HI, 8, 2))
	th.set_stylebox("focus", "Button", btn_box(Color(0.18, 0.19, 0.24, 0.94), COL_ACCENT, 8, 2))
	th.set_stylebox("disabled", "Button", btn_box(Color(0.10, 0.10, 0.12, 0.55), Color(1, 1, 1, 0.05), 8, 1))

	th.set_stylebox("panel", "PanelContainer", panel_box())
	th.set_stylebox("panel", "TabContainer", panel_box(Color(0.08, 0.09, 0.11, 0.80), COL_BORDER, 10, 1, 14))
	th.set_stylebox("tab_selected", "TabContainer", btn_box(COL_ACCENT, COL_ACCENT_HI, 6, 1))
	th.set_stylebox("tab_unselected", "TabContainer", btn_box(Color(0.12, 0.13, 0.16, 0.85), COL_BORDER, 6, 1))
	th.set_stylebox("tab_hovered", "TabContainer", btn_box(Color(0.18, 0.19, 0.24, 0.92), COL_ACCENT, 6, 1))
	th.set_font("font", "TabContainer", font_bold())
	th.set_font_size("font_size", "TabContainer", 14)

	th.set_stylebox("normal", "LineEdit", btn_box(Color(0.07, 0.08, 0.10, 0.92), COL_BORDER, 8, 1))
	th.set_stylebox("focus", "LineEdit", btn_box(Color(0.09, 0.10, 0.13, 0.98), COL_ACCENT, 8, 2))
	th.set_color("font_color", "LineEdit", COL_TEXT)
	th.set_color("font_placeholder_color", "LineEdit", COL_TEXT_SEC)

	var sl_bg := StyleBoxFlat.new()
	sl_bg.bg_color = Color(0.22, 0.24, 0.28, 0.95)
	sl_bg.set_corner_radius_all(3)
	sl_bg.content_margin_top = 3
	sl_bg.content_margin_bottom = 3
	var sl_fill := StyleBoxFlat.new()
	sl_fill.bg_color = COL_ACCENT
	sl_fill.set_corner_radius_all(3)
	th.set_stylebox("slider", "HSlider", sl_bg)
	th.set_stylebox("grabber_area", "HSlider", sl_fill)
	th.set_stylebox("grabber_area_highlight", "HSlider", sl_fill)
	_theme = th
	return _theme

static func style_label(l: Label, sz: int = 16, col: Color = COL_TEXT, bold: bool = false, mono: bool = false) -> void:
	l.add_theme_font_override("font", font_mono() if mono else (font_bold() if bold else font_regular()))
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)

static func style_primary_button(b: Button) -> void:
	b.add_theme_stylebox_override("normal", btn_box(COL_ACCENT, COL_ACCENT_HI, 8, 1))
	b.add_theme_stylebox_override("hover", btn_box(COL_ACCENT_HI, Color.WHITE, 8, 2))
	b.add_theme_stylebox_override("pressed", btn_box(COL_ACCENT.darkened(0.2), COL_ACCENT, 8, 2))
	b.add_theme_font_override("font", font_bold())

static func attach_hover_anim(b: Button) -> void:
	b.mouse_entered.connect(func():
		b.pivot_offset = b.size * 0.5
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2(1.02, 1.02), 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	)
	b.mouse_exited.connect(func():
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	)

static func click_sound() -> AudioStreamWAV:
	if _click_wav != null:
		return _click_wav
	var rate := 22050
	var n := int(rate * 0.045)
	var bytes := PackedByteArray()
	bytes.resize((n + 32) * 2)
	for i in n:
		var t := float(i) / float(rate)
		var env := exp(-t * 85.0)
		var s := (sin(TAU * 920.0 * t) * 0.55 + sin(TAU * 1380.0 * t) * 0.25) * env * 0.35
		bytes.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	_click_wav = w
	return _click_wav

static func play_click(parent: Node) -> void:
	if parent == null or DisplayServer.get_name() == "headless":
		return
	var p := AudioStreamPlayer.new()
	p.stream = click_sound()
	p.volume_db = -14.0
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
