class_name TouchControls
extends CanvasLayer
## Controles tactiles adaptativos para Android y dispositivos con pantalla tactil.
## Se activa automaticamente en Android/touchscreen y puede alternarse desde el Menu de Pausa.

var w: Node
var enabled := false
var _root: Control

func setup(world: Node) -> void:
	w = world
	layer = 12
	_build_ui()
	var auto_on := OS.has_feature("android") or DisplayServer.is_touchscreen_available()
	set_enabled(auto_on)

func set_enabled(on: bool) -> void:
	enabled = on
	visible = on

func _make_action_btn(txt: String, action: String, pos: Vector2, sz: Vector2, col: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.position = pos
	b.size = sz
	b.focus_mode = Control.FOCUS_NONE
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(14)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_font_size_override("font_size", 18)
	b.button_down.connect(func(): Input.action_press(action))
	b.button_up.connect(func(): Input.action_release(action))
	return b

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Panel de direccion (izquierda inferior)
	var dpad := Control.new()
	dpad.anchor_top = 1.0
	dpad.anchor_bottom = 1.0
	dpad.offset_left = 260
	dpad.offset_top = -220
	dpad.offset_right = 470
	dpad.offset_bottom = -20
	dpad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dpad)

	var bg := Color(0.10, 0.12, 0.16, 0.58)
	dpad.add_child(_make_action_btn("▲", "forward", Vector2(68, 8), Vector2(64, 58), bg))
	dpad.add_child(_make_action_btn("▼", "back", Vector2(68, 132), Vector2(64, 58), bg))
	dpad.add_child(_make_action_btn("◀", "left", Vector2(4, 70), Vector2(64, 58), bg))
	dpad.add_child(_make_action_btn("▶", "right", Vector2(132, 70), Vector2(64, 58), bg))

	# Botones de accion (derecha inferior)
	var acts := Control.new()
	acts.anchor_left = 1.0
	acts.anchor_right = 1.0
	acts.anchor_top = 1.0
	acts.anchor_bottom = 1.0
	acts.offset_left = -260
	acts.offset_top = -290
	acts.offset_right = -20
	acts.offset_bottom = -90
	acts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(acts)

	acts.add_child(_make_action_btn("E  Usar", "use", Vector2(125, 10), Vector2(105, 52), Color(0.18, 0.56, 0.30, 0.72)))
	acts.add_child(_make_action_btn("Pito", "horn", Vector2(10, 10), Vector2(105, 52), Color(0.45, 0.45, 0.55, 0.72)))
	acts.add_child(_make_action_btn("Saltar", "jump", Vector2(125, 72), Vector2(105, 52), Color(0.20, 0.42, 0.72, 0.72)))
	acts.add_child(_make_action_btn("Correr", "run", Vector2(10, 72), Vector2(105, 52), Color(0.75, 0.48, 0.12, 0.72)))
	acts.add_child(_make_action_btn("Trabajo", "jobs", Vector2(10, 134), Vector2(105, 48), bg))
	acts.add_child(_make_action_btn("Mapa", "map", Vector2(125, 134), Vector2(105, 48), bg))
	acts.add_child(_make_action_btn("Historia", "story", Vector2(10, 190), Vector2(220, 44), Color(0.18, 0.46, 0.70, 0.72)))

	# Boton de pausa (arriba izquierda)
	var b_pause := Button.new()
	b_pause.text = "☰ Pausa"
	b_pause.position = Vector2(20, 160)
	b_pause.size = Vector2(104, 42)
	b_pause.focus_mode = Control.FOCUS_NONE
	b_pause.pressed.connect(func():
		if w != null and w.pause_menu != null:
			w.pause_menu.toggle()
	)
	_root.add_child(b_pause)
