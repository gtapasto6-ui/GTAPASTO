class_name PauseMenu
extends CanvasLayer
## GTA PASTO — Fase 13 (Bloque P3.3): Menu de pausa comercial con UITheme,
## fondo oscurecido, animacion de entrada, navegacion completa y SettingsMenu integrado.

var w: Node
var is_open := false
var _bg: ColorRect
var _panel: PanelContainer
var _tabs: TabContainer
var _lbl_save_info: Label
var _lbl_missions: Label
var _lbl_stats: Label
var _inv_box: VBoxContainer
var _gfx_btns: Array = []
var _touch_chk: CheckButton
var _settings_tabs: TabContainer

func setup(world: Node) -> void:
	w = world
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	visible = false

func _build_ui() -> void:
	_bg = ColorRect.new()
	_bg.color = Color(0.025, 0.028, 0.038, 0.78)
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)

	_panel = PanelContainer.new()
	_panel.theme = UITheme.build_theme()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -430
	_panel.offset_right = 430
	_panel.offset_top = -295
	_panel.offset_bottom = 295
	_panel.add_theme_stylebox_override("panel", UITheme.panel_box(Color(0.075, 0.082, 0.098, 0.96), Color(1, 1, 1, 0.14), 14, 1, 22))
	add_child(_panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	_panel.add_child(root)

	# Encabezado editorial + marca johan-kenneth productions
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	root.add_child(top_bar)

	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", 2)
	top_bar.add_child(titles)

	var sub := Label.new()
	sub.text = "SAN JUAN DE PASTO  ·  MENÚ DE PAUSA"
	UITheme.style_label(sub, 11, UITheme.COL_ACCENT, true)
	titles.add_child(sub)

	var hdr := Label.new()
	hdr.text = "GTA PASTO"
	UITheme.style_label(hdr, 28, UITheme.COL_TEXT, true)
	titles.add_child(hdr)

	var studio := HBoxContainer.new()
	studio.alignment = BoxContainer.ALIGNMENT_END
	studio.add_theme_constant_override("separation", 8)
	top_bar.add_child(studio)

	var st_lbl := Label.new()
	st_lbl.text = "johan-kenneth\nPRODUCTIONS"
	st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UITheme.style_label(st_lbl, 10, UITheme.COL_TEXT_SEC, true)
	studio.add_child(st_lbl)

	var mono_tex: Texture2D = load("res://assets/branding/jk_monogram.png")
	if mono_tex != null:
		var mono := TextureRect.new()
		mono.texture = mono_tex
		mono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mono.custom_minimum_size = Vector2(30, 30)
		mono.modulate = Color(1, 1, 1, 0.78)
		studio.add_child(mono)

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_tabs)

	_build_tab_game()
	_build_tab_missions()
	_build_tab_inventory()
	_build_tab_stats()
	_build_tab_settings()

func _build_tab_game() -> void:
	var vb := VBoxContainer.new()
	vb.name = "Juego"
	vb.add_theme_constant_override("separation", 9)
	_tabs.add_child(vb)

	var b_res := _add_btn(vb, "Continuar partida  (ESC)", close_menu)
	UITheme.style_primary_button(b_res)

	var row_mid := HBoxContainer.new()
	row_mid.add_theme_constant_override("separation", 10)
	vb.add_child(row_mid)

	var b_map := _add_btn(row_mid, "Mapa de Pasto  (M)", func():
		close_menu()
		if w.gps != null:
			w.gps._toggle_map()
	)
	b_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var b_story := _add_btn(row_mid, "Historia de Pasto  (N)", func():
		close_menu()
		if w.story != null:
			w.story.toggle()
	)
	b_story.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var row_save := HBoxContainer.new()
	row_save.add_theme_constant_override("separation", 10)
	vb.add_child(row_save)

	var b_save := _add_btn(row_save, "Guardar partida  (F5)", func():
		if SaveSystem.save_game(w):
			_lbl_save_info.text = "Partida guardada correctamente en user://pasto_save.json"
			w._show_toast("Partida guardada (F5)")
		else:
			_lbl_save_info.text = "No se pudo guardar la partida."
	)
	b_save.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var b_load := _add_btn(row_save, "Cargar partida  (F6)", func():
		close_menu()
		if SaveSystem.load_game(w):
			w._show_toast("Partida cargada correctamente.")
		else:
			w._show_toast("No hay partida guardada todavía.")
	)
	b_load.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var row_exit := HBoxContainer.new()
	row_exit.add_theme_constant_override("separation", 10)
	vb.add_child(row_exit)

	var b_menu := _add_btn(row_exit, "Volver al menú principal", func():
		get_tree().paused = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	)
	b_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	if not OS.has_feature("android"):
		var b_quit := _add_btn(row_exit, "Salir al escritorio", func():
			get_tree().quit()
		)
		b_quit.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_lbl_save_info = Label.new()
	_lbl_save_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.style_label(_lbl_save_info, 13, UITheme.COL_TEXT_SEC)
	vb.add_child(_lbl_save_info)

func _build_tab_missions() -> void:
	var vb := VBoxContainer.new()
	vb.name = "Misiones"
	vb.add_theme_constant_override("separation", 10)
	_tabs.add_child(vb)

	_lbl_missions = Label.new()
	_lbl_missions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.style_label(_lbl_missions, 14, UITheme.COL_TEXT)
	vb.add_child(_lbl_missions)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vb.add_child(row)

	var b_j := _add_btn(row, "Aceptar / alternar trabajo (J)", func():
		close_menu()
		if w.missions != null:
			w.missions.toggle()
	)
	b_j.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var b_n := _add_btn(row, "Seguir historia de Pasto (N)", func():
		close_menu()
		if w.story != null:
			w.story.toggle()
	)
	b_n.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _build_tab_inventory() -> void:
	var sc := ScrollContainer.new()
	sc.name = "Inventario"
	_tabs.add_child(sc)
	_inv_box = VBoxContainer.new()
	_inv_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inv_box.add_theme_constant_override("separation", 8)
	sc.add_child(_inv_box)

func _build_tab_stats() -> void:
	var sc := ScrollContainer.new()
	sc.name = "Progreso"
	_tabs.add_child(sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8)
	sc.add_child(vb)
	_lbl_stats = Label.new()
	_lbl_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.style_label(_lbl_stats, 14, UITheme.COL_TEXT)
	vb.add_child(_lbl_stats)

func _build_tab_settings() -> void:
	var vb := VBoxContainer.new()
	vb.name = "Ajustes"
	vb.add_theme_constant_override("separation", 8)
	_tabs.add_child(vb)

	var h: Dictionary = SettingsMenu.build_tabs(vb, w, _refresh_settings)
	_settings_tabs = h["tabs"]
	_gfx_btns = h["gfx_btns"]
	_touch_chk = h["touch_chk"]

func _add_btn(parent: Control, txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, 40)
	UITheme.attach_hover_anim(b)
	b.pressed.connect(func():
		UITheme.play_click(self)
		cb.call()
	)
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
	_bg.modulate.a = 0.0
	_panel.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_bg, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.20).set_trans(Tween.TRANS_CUBIC)

func close_menu() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	get_tree().paused = false
	if w.interiors == null or not w.interiors._menu_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _refresh_all() -> void:
	_lbl_save_info.text = "Estado de guardado: archivo disponible en user://pasto_save.json." if SaveSystem.has_save() else "Aún no hay una partida guardada. Pulsa F5 o el botón superior para guardar."
	_refresh_missions()
	_refresh_inventory()
	_refresh_stats()
	_refresh_settings()

func _refresh_missions() -> void:
	if _lbl_missions == null:
		return
	var lines: Array[String] = []
	if w.missions != null:
		lines.append("Trabajo actual: %s" % w.missions.hud_title())
		var det: String = w.missions.hud_detail()
		if det != "":
			lines.append("Detalle: %s" % det)
	lines.append("")
	if w.story != null:
		lines.append("Historia de Pasto: %s" % w.story.hud_summary())
	lines.append("")
	if w.reputation != null and w.sectors != null:
		var b: String = w.sectors.current_barrio
		lines.append("Reputación en %s: %s (%+d)" % [b, w.reputation.standing_label(b), int(roundf(w.reputation.get_barrio(b)))])
	_lbl_missions.text = "\n".join(lines)

func _refresh_inventory() -> void:
	for c in _inv_box.get_children():
		c.queue_free()
	if w.stats == null:
		return
	var any := false
	for id in PlayerStats.ITEMS.keys():
		var qty: int = w.stats.item_count(id)
		var info: Dictionary = PlayerStats.ITEMS[id]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.panel_box(UITheme.COL_CARD, UITheme.COL_BORDER, 8, 1, 10))
		_inv_box.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)
		var lbl := Label.new()
		lbl.text = "%s  (x%d)\n%s" % [info["name"], qty, info["desc"]]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.style_label(lbl, 13, UITheme.COL_TEXT if qty > 0 else UITheme.COL_TEXT_SEC)
		row.add_child(lbl)
		var btn := Button.new()
		btn.text = "Usar"
		btn.disabled = qty <= 0
		btn.custom_minimum_size = Vector2(78, 34)
		var item_id := String(id)
		btn.pressed.connect(func():
			UITheme.play_click(self)
			if w.stats.use_item(item_id):
				_refresh_inventory()
		)
		row.add_child(btn)
		any = true
	if not any:
		var empty := Label.new()
		empty.text = "Tu inventario está vacío. Visita una Tienda de Barrio o Droguería en Pasto."
		UITheme.style_label(empty, 14, UITheme.COL_TEXT_SEC)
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
	if _touch_chk != null and w.touch_controls != null:
		_touch_chk.set_pressed_no_signal(w.touch_controls.enabled)

func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		close_menu()
		get_viewport().set_input_as_handled()
