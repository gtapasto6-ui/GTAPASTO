class_name MoneyHud
extends Control
## Interfaz de dinero (esquina superior derecha), inspirada en GTA V / GTA VI:
##   efectivo en verde (grande) y banco en blanco, cada uno con su icono y contorno negro grueso.
## Al cambiar el valor: los numeros cuentan hasta el nuevo valor, destellan (verde = ganas, rojo =
## pierdes), "saltan" un poquito y sale un "+$X" / "-$X" que flota y se desvanece.
## Los iconos son los de textures/ui (recortados de interfaz_de_dinero_gta_pasto.png).

const FONT := "res://fonts/RussoOne-Regular.ttf"
const ICON_CASH := "res://textures/ui/icono_efectivo.png"
const ICON_BANK := "res://textures/ui/icono_banco.png"
const GREEN := Color(0.33, 0.88, 0.17)
const WHITE := Color(0.93, 0.93, 0.93)
const UP := Color(0.75, 1.0, 0.55)
const DOWN := Color(1.0, 0.30, 0.25)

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
	offset_left = -520.0
	offset_right = -22.0
	offset_top = 50.0
	offset_bottom = 170.0
	_font = load(FONT) if ResourceLoader.exists(FONT) else ThemeDB.fallback_font
	_cash_row = _make_row(ICON_CASH, 46, 40, GREEN)
	_bank_row = _make_row(ICON_BANK, 34, 32, WHITE)
	_cash_lbl = _cash_row.get_meta("lbl")
	_bank_lbl = _bank_row.get_meta("lbl")
	_bank_row.position.y = 52.0
	_refresh()
	wallet.changed.connect(_on_changed)
	modulate.a = 0.0                                   # entra deslizando desde la derecha al empezar
	position.x += 60.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.7).set_delay(0.6)
	tw.tween_property(self, "position:x", position.x - 60.0, 0.7).set_delay(0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _make_row(icon_path: String, font_size: int, icon_h: float, col: Color) -> Control:
	var row := Control.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.anchor_left = 0.0
	row.anchor_right = 1.0
	row.offset_bottom = font_size + 14.0
	add_child(row)
	var box := HBoxContainer.new()                     # alineado a la derecha: el icono se pega al numero
	box.alignment = BoxContainer.ALIGNMENT_END
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.add_theme_constant_override("separation", 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(box)
	if ResourceLoader.exists(icon_path):
		var ic := TextureRect.new()
		ic.texture = load(icon_path)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(icon_h * 1.45, icon_h)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		box.add_child(ic)
	var l := Label.new()
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 1.0))
	l.add_theme_constant_override("outline_size", int(font_size * 0.26))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.pivot_offset = Vector2(0, 0)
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
		_refresh(), from, float(target), 0.9).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	lbl.add_theme_color_override("font_color", UP if gain else DOWN)       # destello de color
	tw.tween_method(func(k: float): lbl.add_theme_color_override("font_color", (UP if gain else DOWN).lerp(base, k)), 0.0, 1.0, 1.1).set_delay(0.15)
	lbl.pivot_offset = Vector2(lbl.size.x, lbl.size.y * 0.5)              # salto sutil, anclado a la derecha
	lbl.scale = Vector2(1.09, 1.09)
	tw.tween_property(lbl, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_cash:
		_tw_cash = tw
	else:
		_tw_bank = tw
	_float_text(row, delta_txt, gain)

func _float_text(row: Control, txt: String, gain: bool) -> void:
	var f := Label.new()
	f.text = txt
	f.add_theme_font_override("font", _font)
	f.add_theme_font_size_override("font_size", 24)
	f.add_theme_color_override("font_color", UP if gain else DOWN)
	f.add_theme_color_override("font_outline_color", Color.BLACK)
	f.add_theme_constant_override("outline_size", 6)
	f.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	f.anchor_left = 0.0
	f.anchor_right = 1.0
	f.offset_top = 106.0                               # debajo de las dos filas (efectivo y banco)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(f)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(f, "position:y", f.position.y + (-14.0 if gain else 14.0), 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(f, "modulate:a", 0.0, 1.6).set_delay(0.7)
	tw.chain().tween_callback(f.queue_free)
