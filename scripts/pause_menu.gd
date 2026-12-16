class_name PauseMenu
extends CanvasLayer
## Menu de pausa, configuracion grafica/audio, inventario pastuso y estadisticas (ESC).

var w: Node
var is_open := false
var _bg: ColorRect
var _panel: PanelContainer
var _tabs: TabContainer
var _lbl_save_info: Label
var _lbl_stats: Label
var _inv_box: VBoxContainer
var _gfx_btns: Array = []
var _touch_chk: CheckButton
var _vol_slider: HSlider

func setup(world: Node) -> void:
	w = world
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	visible = false

func _build_ui() -> void:
	_bg = ColorRect.new()
	_bg.color = Color(0.03, 0.04, 0.06, 0.72)
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)

	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -360
	_panel.offset_right = 360
	_panel.offset_top = -270
	_panel.offset_bottom = 270
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.10, 0.14, 0.96)
	sb.border_color = Color(0.95, 0.78, 0.22, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(20)
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	_panel.add_child(root)

	var hdr := Label.new()
	hdr.text = "GTA PASTO  —  MENÚ DE PAUSA"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 26)
	root.add_child(hdr)

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_tabs)

	_build_tab_game()
	_build_tab_inventory()
	_build_tab_stats()
	_build_tab_settings()

func _build_tab_game() -> void:
	var vb := VBoxContainer.new()
	vb.name = "Juego"
	vb.add_theme_constant_override("separation", 10)
	_tabs.add_child(vb)

	_add_btn(vb, "Reanudar partida (ESC)", close_menu)
	_add_btn(vb, "Guardar partida en Pasto (F5)", func():
		if SaveSystem.save_game(w):
			_lbl_save_info.text = "Partida guardada correctamente en user://pasto_save.json"
			w._show_toast("Partida guardada (F5)")
		else:
			_lbl_save_info.text = "No se pudo guardar la partida."
	)
	_add_btn(vb, "Cargar última partida guardada (F6)", func():
		close_menu()
		if SaveSystem.load_game(w):
			w._show_toast("Partida cargada correctamente.")
		else:
			w._show_toast("No hay partida guardada todavía.")
	)
	_add_btn(vb, "Historia de Pasto (N)", func():
		close_menu()
		if w.story != null:
			w.story.toggle()
	)
	_lbl_save_info = Label.new()
	_lbl_save_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_save_info.modulate = Color(0.80, 0.86, 0.92)
	vb.add_child(_lbl_save_info)

func _build_tab_inventory() -> void:
	var sc := ScrollContainer.new()
	sc.name = "Inventario"
	_tabs.add_child(sc)
	_inv_box = VBoxContainer.new()
	_inv_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inv_box.add_theme_constant_override("separation", 8)
	sc.add_child(_inv_box)

func _build_tab_stats() -> void:
	var vb := VBoxContainer.new()
	vb.name = "Progreso"
	vb.add_theme_constant_override("separation", 8)
	_tabs.add_child(vb)
	_lbl_stats = Label.new()
	_lbl_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_stats.add_theme_font_size_override("font_size", 16)
	vb.add_child(_lbl_stats)

func _build_tab_settings() -> void:
	var vb := VBoxContainer.new()
	vb.name = "Ajustes"
	vb.add_theme_constant_override("separation", 12)
	_tabs.add_child(vb)

	var l_gfx := Label.new()
	var rm := RenderingServer.get_current_rendering_method()
	l_gfx.text = "Perfil Gráfico (Renderizador activo: %s):" % ("Forward+ Vulkan" if rm == "forward_plus" else "GL Compatibility")
	vb.add_child(l_gfx)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	vb.add_child(hb)
	_gfx_btns.clear()
	for i in GraphicsProfiles.NAMES.size():
		var b := Button.new()
		b.text = GraphicsProfiles.NAMES[i]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var idx := i
		b.pressed.connect(func():
			GraphicsProfiles.apply(w, idx)
			GraphicsProfiles.save(idx)
			_refresh_settings()
			w._show_toast("Gráficos: %s" % GraphicsProfiles.NAMES[idx])
		)
		hb.add_child(b)
		_gfx_btns.append(b)

	var l_ultra_warn := Label.new()
	l_ultra_warn.text = "Aviso: ULTRA (Forward+) requiere GPU dedicada (Vulkan). En GPUs integradas el rendimiento será bajo."
	l_ultra_warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l_ultra_warn.modulate = Color(1.0, 0.86, 0.52)
	l_ultra_warn.add_theme_font_size_override("font_size", 13)
	vb.add_child(l_ultra_warn)

	if not OS.has_feature("android"):
		var b_fwd := Button.new()
		if GraphicsProfiles.is_forward_plus():
			b_fwd.text = "Reiniciar en GL Compatibility (Recomendado GPU integrada)"
			b_fwd.pressed.connect(func(): GraphicsProfiles.relaunch_with_renderer("gl_compatibility", get_tree()))
		else:
			b_fwd.text = "Reiniciar en ULTRA (Forward+ / Vulkan — GPU dedicada)"
			b_fwd.pressed.connect(func(): GraphicsProfiles.relaunch_with_renderer("forward_plus", get_tree()))
		b_fwd.custom_minimum_size = Vector2(0, 36)
		vb.add_child(b_fwd)

	var l_vol := Label.new()
	l_vol.text = "Volumen General:"
	vb.add_child(l_vol)

	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.0
	_vol_slider.max_value = 1.0
	_vol_slider.step = 0.05
	_vol_slider.value = db_to_linear(AudioServer.get_bus_volume_db(0))
	_vol_slider.value_changed.connect(func(v: float):
		AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.001)))
		AudioServer.set_bus_mute(0, v <= 0.01)
	)
	vb.add_child(_vol_slider)

	_touch_chk = CheckButton.new()
	_touch_chk.text = "Mostrar controles táctiles (Android / pantalla táctil)"
	_touch_chk.toggled.connect(func(on: bool):
		if w.touch_controls != null:
			w.touch_controls.set_enabled(on)
	)
	vb.add_child(_touch_chk)

func _add_btn(parent: Control, txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, 42)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func toggle() -> void:
	if is_open:
		close_menu()
	else:
		open_menu()

func open_menu() -> void:
	if is_open or w == null or not w.listo:
		return
	if w.gps != null and w.gps.is_map_open():
		return
	is_open = true
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_all()

func close_menu() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	get_tree().paused = false
	if w.interiors == null or not w.interiors._menu_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _refresh_all() -> void:
	_lbl_save_info.text = "Guardado disponible en disco." if SaveSystem.has_save() else "Aún no hay una partida guardada."
	_refresh_inventory()
	_refresh_stats()
	_refresh_settings()

func _refresh_inventory() -> void:
	for c in _inv_box.get_children():
		c.queue_free()
	if w.stats == null:
		return
	var any := false
	for id in PlayerStats.ITEMS.keys():
		var qty: int = w.stats.item_count(id)
		var info: Dictionary = PlayerStats.ITEMS[id]
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = "%s (x%d)  —  %s" % [info["name"], qty, info["desc"]]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		var btn := Button.new()
		btn.text = "Usar"
		btn.disabled = qty <= 0
		var item_id := String(id)
		btn.pressed.connect(func():
			if w.stats.use_item(item_id):
				_refresh_inventory()
		)
		row.add_child(btn)
		_inv_box.add_child(row)
		any = true
	if not any:
		var empty := Label.new()
		empty.text = "Tu inventario está vacío. Visita una Tienda de Barrio o Droguería en Pasto."
		_inv_box.add_child(empty)

func _refresh_stats() -> void:
	var lines: Array[String] = []
	var barrio: String = w.sectors.current_barrio if w.sectors != null else "Pasto"
	var rep_lbl: String = w.reputation.standing_label(barrio) if w.reputation != null else "Vecino"
	var rep_val := int(roundf(w.reputation.get_barrio(barrio))) if w.reputation != null else 0
	lines.append("Barrio actual: %s   |   Reputación: %s (%+d)" % [barrio, rep_lbl, rep_val])
	if w.ai_director != null:
		lines.append("Ritmo urbano actual: %s" % w.ai_director.routine_name)
	lines.append("")
	if w.stats != null:
		lines.append_array(w.stats.summary_lines())
	_lbl_stats.text = "\n".join(lines)

func _refresh_settings() -> void:
	for i in _gfx_btns.size():
		var b: Button = _gfx_btns[i]
		b.disabled = (i == GraphicsProfiles.level)
	if w.touch_controls != null:
		_touch_chk.set_pressed_no_signal(w.touch_controls.enabled)

func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		close_menu()
		get_viewport().set_input_as_handled()
