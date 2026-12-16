class_name MoneyHud
extends Control
## GTA PASTO — Fase 13 (Bloque P3.2): Interfaz de dinero moderna y limpia (esquina superior derecha).
## Numerales tabulares monoespaciados, animacion de conteo, destello y delta flotante.

const ICON_CASH := "res://textures/ui/icono_efectivo.png"
const ICON_BANK := "res://textures/ui/icono_banco.png"
const GREEN := Color(0.28, 0.86, 0.45)
const WHITE := Color(0.92, 0.94, 0.97)
const UP := Color(0.68, 1.0, 0.62)
const DOWN := Color(0.96, 0.34, 0.30)

var wallet: Wallet
var _font: Font
var _cash_lbl: Label
var _bank_lbl: Label
var _cash_row: Control
var _bank_row: Control
var _shown_cash := 0.0
var _shown_bank := 0.0
var _tw_cash: Tween
var _tw_bank: Tween

func setup(wallet_: Wallet) -> void:
	wallet = wallet_
	_shown_cash = wallet.cash
	_shown_bank = wallet.bank
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 1.0
	anchor_right = 1.0
	offset_left = -360.0
	offset_right = -24.0
	offset_top = 54.0
	offset_bottom = 142.0
	_font = UITheme.font_mono()
	_cash_row = _make_row(ICON_CASH, 26, 22, GREEN)
	_bank_row = _make_row(ICON_BANK, 18, 16, WHITE)
	_cash_lbl = _cash_row.get_meta("lbl")
	_bank_lbl = _bank_row.get_meta("lbl")
	_bank_row.position.y = 34.0
	_refresh()
	wallet.changed.connect(_on_changed)
	modulate.a = 0.0
	position.x += 40.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.55).set_delay(0.4)
	tw.tween_property(self, "position:x", position.x - 40.0, 0.55).set_delay(0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _make_row(icon_path: String, font_size: int, icon_h: float, col: Color) -> Control:
	var row := Control.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.anchor_left = 0.0
	row.anchor_right = 1.0
	row.offset_bottom = font_size + 10.0
	add_child(row)
	var box := HBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_END
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.add_theme_constant_override("separation", 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(box)
	if ResourceLoader.exists(icon_path):
		var ic := TextureRect.new()
		ic.texture = load(icon_path)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(icon_h * 1.35, icon_h)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		box.add_child(ic)
	var l := Label.new()
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.92))
	l.add_theme_constant_override("outline_size", int(maxf(3.0, font_size * 0.16)))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.50))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(l)
	row.set_meta("lbl", l)
	row.set_meta("col", col)
	return row

func _refresh() -> void:
	_cash_lbl.text = Wallet.fmt(int(round(_shown_cash)))
	_bank_lbl.text = Wallet.fmt(int(round(_shown_bank)))

func _on_changed(cash: int, bank: int) -> void:
	if int(round(_shown_cash)) != cash:
		_animate(true, cash)
	if int(round(_shown_bank)) != bank:
		_animate(false, bank)

func _animate(is_cash: bool, target: int) -> void:
	var lbl := _cash_lbl if is_cash else _bank_lbl
	var row := _cash_row if is_cash else _bank_row
	var base: Color = row.get_meta("col")
	var from := _shown_cash if is_cash else _shown_bank
	var gain := float(target) > from
	var delta_txt := ("+" if gain else "-") + Wallet.fmt(absi(int(float(target) - from)))
	var old: Tween = _tw_cash if is_cash else _tw_bank
	if old:
		old.kill()
	var tw := create_tween().set_parallel(true)
	tw.tween_method(func(v: float):
		if is_cash:
			_shown_cash = v
		else:
			_shown_bank = v
		_refresh(), from, float(target), 0.85).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	lbl.add_theme_color_override("font_color", UP if gain else DOWN)
	tw.tween_method(func(k: float): lbl.add_theme_color_override("font_color", (UP if gain else DOWN).lerp(base, k)), 0.0, 1.0, 1.0).set_delay(0.15)
	lbl.pivot_offset = Vector2(lbl.size.x, lbl.size.y * 0.5)
	lbl.scale = Vector2(1.07, 1.07)
	tw.tween_property(lbl, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_cash:
		_tw_cash = tw
	else:
		_tw_bank = tw
	_float_text(row, delta_txt, gain)

func _float_text(_row: Control, txt: String, gain: bool) -> void:
	var f := Label.new()
	f.text = txt
	f.add_theme_font_override("font", _font)
	f.add_theme_font_size_override("font_size", 18)
	f.add_theme_color_override("font_color", UP if gain else DOWN)
	f.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.9))
	f.add_theme_constant_override("outline_size", 4)
	f.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	f.anchor_left = 0.0
	f.anchor_right = 1.0
	f.offset_top = 66.0
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(f)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(f, "position:y", f.position.y + (-12.0 if gain else 12.0), 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(f, "modulate:a", 0.0, 1.4).set_delay(0.6)
	tw.chain().tween_callback(f.queue_free)
