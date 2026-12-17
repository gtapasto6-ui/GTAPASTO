class_name SettingsMenu
extends RefCounted
## GTA PASTO — Fase 13 (Bloque P3.4): Menu de ajustes completo y persistente (user://settings.cfg).
## Pestanas: Graficos, Sonido, Controles y Jugabilidad.

const CFG_PATH := "user://settings.cfg"

static var loaded := false
static var fullscreen := false
static var vsync := true
static var fps_cap := 0               # 0 = sin limite, 30, 60, 120
static var shadows_enabled := true
static var vol_master := 1.0
static var vol_music := 0.85
static var vol_ambience := 0.90
static var vol_vehicles := 0.90
static var vol_sfx := 0.95
static var vol_ui := 0.85
static var cam_sens := 1.0
static var hud_scale := 1.0
static var minimap_rotate := true
static var map_grid := true
static var subtitles := true

static func load_all() -> void:
	if loaded:
		return
	loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(CFG_PATH) != OK:
		return
	fullscreen = bool(cfg.get_value("graphics", "fullscreen", false))
	vsync = bool(cfg.get_value("graphics", "vsync", true))
	fps_cap = int(cfg.get_value("graphics", "fps_cap", 0))
	shadows_enabled = bool(cfg.get_value("graphics", "shadows", true))
	vol_master = clampf(float(cfg.get_value("audio", "master", 1.0)), 0.0, 1.0)
	vol_music = clampf(float(cfg.get_value("audio", "music", 0.85)), 0.0, 1.0)
	vol_ambience = clampf(float(cfg.get_value("audio", "ambience", 0.90)), 0.0, 1.0)
	vol_vehicles = clampf(float(cfg.get_value("audio", "vehicles", 0.90)), 0.0, 1.0)
	vol_sfx = clampf(float(cfg.get_value("audio", "sfx", 0.95)), 0.0, 1.0)
	vol_ui = clampf(float(cfg.get_value("audio", "ui", 0.85)), 0.0, 1.0)
	cam_sens = clampf(float(cfg.get_value("controls", "cam_sens", 1.0)), 0.3, 2.5)
	hud_scale = clampf(float(cfg.get_value("gameplay", "hud_scale", 1.0)), 0.85, 1.25)
	minimap_rotate = bool(cfg.get_value("gameplay", "minimap_rotate", true))
	map_grid = bool(cfg.get_value("gameplay", "map_grid", true))
	subtitles = bool(cfg.get_value("gameplay", "subtitles", true))

static func save_all() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("graphics", "profile", GraphicsProfiles.level)
	cfg.set_value("graphics", "fullscreen", fullscreen)
	cfg.set_value("graphics", "vsync", vsync)
	cfg.set_value("graphics", "fps_cap", fps_cap)
	cfg.set_value("graphics", "shadows", shadows_enabled)
	cfg.set_value("audio", "master", vol_master)
	cfg.set_value("audio", "music", vol_music)
	cfg.set_value("audio", "ambience", vol_ambience)
	cfg.set_value("audio", "vehicles", vol_vehicles)
	cfg.set_value("audio", "sfx", vol_sfx)
	cfg.set_value("audio", "ui", vol_ui)
	cfg.set_value("controls", "cam_sens", cam_sens)
	cfg.set_value("gameplay", "hud_scale", hud_scale)
	cfg.set_value("gameplay", "minimap_rotate", minimap_rotate)
	cfg.set_value("gameplay", "map_grid", map_grid)
	cfg.set_value("gameplay", "subtitles", subtitles)
	cfg.save(CFG_PATH)

static func apply_audio() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(vol_master, 0.001)))
	AudioServer.set_bus_mute(0, vol_master <= 0.01)

static func apply_display() -> void:
	if DisplayServer.get_name() == "headless" or OS.has_feature("android"):
		return
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	)
	Engine.max_fps = fps_cap

static func apply_to_world(w: Node) -> void:
	load_all()
	apply_audio()
	apply_display()
	if w == null:
		return
	if w.get("daynight") != null and w.daynight.get("sun") != null:
		if not shadows_enabled:
			w.daynight.sun.shadow_enabled = false
	if w.get("rig") != null and w.rig.has_method("set_sensitivity"):
		w.rig.call("set_sensitivity", cam_sens)
	if w.get("radio") != null and w.radio.get("player") != null:
		w.radio.player.volume_db = linear_to_db(maxf(vol_music, 0.001)) - 6.0

static func build_tabs(parent: Control, w: Node, on_refresh: Callable = Callable()) -> Dictionary:
	load_all()
	var sub := TabContainer.new()
	sub.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.theme = UITheme.build_theme()
	parent.add_child(sub)

	var handles := {"tabs": sub, "gfx_btns": [], "touch_chk": null}

	# --- 1) GRAFICOS ---
	var sc_g := ScrollContainer.new()
	sc_g.name = "Gráficos"
	sub.add_child(sc_g)
	var g := VBoxContainer.new()
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("separation", 10)
	sc_g.add_child(g)

	var rm := RenderingServer.get_current_rendering_method()
	var l_gfx := Label.new()
	l_gfx.text = "Perfil gráfico  ·  Renderizador activo: %s" % ("Forward+ (Vulkan)" if rm == "forward_plus" else "GL Compatibility")
	UITheme.style_label(l_gfx, 14, UITheme.COL_TEXT, true)
	g.add_child(l_gfx)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	g.add_child(hb)
	for i in GraphicsProfiles.NAMES.size():
		var b := Button.new()
		b.text = GraphicsProfiles.NAMES[i]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var idx := i
		b.pressed.connect(func():
			UITheme.play_click(sub)
			if w != null:
				GraphicsProfiles.apply(w, idx)
				if w.has_method("_show_toast"):
					w._show_toast("Gráficos: %s" % GraphicsProfiles.NAMES[idx])
			GraphicsProfiles.save(idx)
			save_all()
			if on_refresh.is_valid():
				on_refresh.call()
		)
		hb.add_child(b)
		handles["gfx_btns"].append(b)

	var l_warn := Label.new()
	l_warn.text = "Aviso: ULTRA (Forward+) requiere GPU dedicada (Vulkan). En GPUs integradas (AMD Vega) usa BAJO o MEDIO en GL Compatibility."
	l_warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.style_label(l_warn, 12, UITheme.COL_GOLD, false)
	g.add_child(l_warn)

	if not OS.has_feature("android"):
		var b_fwd := Button.new()
		if GraphicsProfiles.is_forward_plus():
			b_fwd.text = "Reiniciar en GL Compatibility (Recomendado GPU integrada)"
			b_fwd.pressed.connect(func(): GraphicsProfiles.relaunch_with_renderer("gl_compatibility", sub.get_tree()))
		else:
			b_fwd.text = "Reiniciar en ULTRA (Forward+ / Vulkan — GPU dedicada)"
			b_fwd.pressed.connect(func(): GraphicsProfiles.relaunch_with_renderer("forward_plus", sub.get_tree()))
		b_fwd.custom_minimum_size = Vector2(0, 34)
		g.add_child(b_fwd)

		var chk_fs := CheckButton.new()
		chk_fs.text = "Pantalla completa"
		chk_fs.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		chk_fs.toggled.connect(func(on: bool):
			fullscreen = on
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
			save_all()
		)
		g.add_child(chk_fs)

		var chk_vs := CheckButton.new()
		chk_vs.text = "Sincronización vertical (VSync)"
		chk_vs.button_pressed = vsync
		chk_vs.toggled.connect(func(on: bool):
			vsync = on
			apply_display()
			save_all()
		)
		g.add_child(chk_vs)

		var fps_row := HBoxContainer.new()
		fps_row.add_theme_constant_override("separation", 8)
		g.add_child(fps_row)
		var l_fps := Label.new()
		l_fps.text = "Límite de FPS:"
		l_fps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.style_label(l_fps, 14, UITheme.COL_TEXT)
		fps_row.add_child(l_fps)
		var opt_fps := OptionButton.new()
		var caps := [0, 30, 60, 120]
		var cap_lbls := ["Sin límite", "30 FPS", "60 FPS", "120 FPS"]
		for ci in caps.size():
			opt_fps.add_item(cap_lbls[ci], ci)
			if caps[ci] == fps_cap:
				opt_fps.selected = ci
		opt_fps.item_selected.connect(func(sel: int):
			fps_cap = caps[sel]
			apply_display()
			save_all()
		)
		fps_row.add_child(opt_fps)

	var chk_sh := CheckButton.new()
	chk_sh.text = "Sombras dinámicas del sol"
	chk_sh.button_pressed = shadows_enabled
	chk_sh.toggled.connect(func(on: bool):
		shadows_enabled = on
		if w != null and w.get("daynight") != null and w.daynight.get("sun") != null:
			w.daynight.sun.shadow_enabled = on
		save_all()
	)
	g.add_child(chk_sh)

	# --- 2) SONIDO ---
	var sc_a := ScrollContainer.new()
	sc_a.name = "Sonido"
	sub.add_child(sc_a)
	var a := VBoxContainer.new()
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.add_theme_constant_override("separation", 10)
	sc_a.add_child(a)

	_add_slider(a, "Volumen general", vol_master, func(v: float):
		vol_master = v
		apply_audio()
		save_all()
	)
	_add_slider(a, "Música y radio de Pasto", vol_music, func(v: float):
		vol_music = v
		if w != null and w.get("radio") != null and w.radio.get("player") != null:
			w.radio.player.volume_db = linear_to_db(maxf(v, 0.001)) - 6.0
		save_all()
	)
	_add_slider(a, "Ambiente urbano y clima", vol_ambience, func(v: float):
		vol_ambience = v
		save_all()
	)
	_add_slider(a, "Vehículos y motores", vol_vehicles, func(v: float):
		vol_vehicles = v
		save_all()
	)
	_add_slider(a, "Efectos (SFX)", vol_sfx, func(v: float):
		vol_sfx = v
		save_all()
	)
	_add_slider(a, "Sonidos de interfaz (UI)", vol_ui, func(v: float):
		vol_ui = v
		save_all()
	)

	# --- 3) CONTROLES ---
	var sc_c := ScrollContainer.new()
	sc_c.name = "Controles"
	sub.add_child(sc_c)
	var c := VBoxContainer.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_theme_constant_override("separation", 10)
	sc_c.add_child(c)

	_add_slider(c, "Sensibilidad de cámara", cam_sens, func(v: float):
		cam_sens = v
		apply_to_world(w)
		save_all()
	, 0.3, 2.5, 0.05)

	var touch_chk := CheckButton.new()
	touch_chk.text = "Mostrar controles táctiles (Android / pantalla táctil)"
	touch_chk.toggled.connect(func(on: bool):
		if w != null and w.get("touch_controls") != null:
			w.touch_controls.set_enabled(on)
	)
	c.add_child(touch_chk)
	handles["touch_chk"] = touch_chk

	var key_card := PanelContainer.new()
	key_card.add_theme_stylebox_override("panel", UITheme.panel_box(UITheme.COL_CARD, UITheme.COL_BORDER, 8, 1, 12))
	c.add_child(key_card)
	var kl := Label.new()
	kl.text = "Esquema de teclado y ratón:\n  WASD — Moverse / Conducir   ·   Shift — Correr   ·   Espacio — Saltar / Freno\n  E — Entrar a vehículo o interior   ·   M — Mapa completo   ·   J / N — Trabajos / Historia\n  F5 / F6 — Guardado y carga rápida   ·   C — Clima   ·   T — Hora   ·   F9 — Perfil gráfico"
	kl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.style_label(kl, 12, UITheme.COL_TEXT_SEC)
	key_card.add_child(kl)

	# --- 4) JUGABILIDAD ---
	var sc_j := ScrollContainer.new()
	sc_j.name = "Jugabilidad"
	sub.add_child(sc_j)
	var j := VBoxContainer.new()
	j.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	j.add_theme_constant_override("separation", 10)
	sc_j.add_child(j)

	var chk_rot := CheckButton.new()
	chk_rot.text = "Minimapa rotatorio según dirección de la cámara"
	chk_rot.button_pressed = minimap_rotate
	chk_rot.toggled.connect(func(on: bool):
		minimap_rotate = on
		save_all()
	)
	j.add_child(chk_rot)

	var chk_grid := CheckButton.new()
	chk_grid.text = "Mostrar cuadrícula cartográfica en el mapa completo"
	chk_grid.button_pressed = map_grid
	chk_grid.toggled.connect(func(on: bool):
		map_grid = on
		save_all()
	)
	j.add_child(chk_grid)

	var chk_sub := CheckButton.new()
	chk_sub.text = "Subtítulos y diálogos contextuales de Pasto"
	chk_sub.button_pressed = subtitles
	chk_sub.toggled.connect(func(on: bool):
		subtitles = on
		save_all()
	)
	j.add_child(chk_sub)

	_add_slider(j, "Escala de HUD", hud_scale, func(v: float):
		hud_scale = v
		save_all()
	, 0.85, 1.25, 0.05)

	return handles

static func _add_slider(parent: Control, title: String, init_val: float, cb: Callable, min_v: float = 0.0, max_v: float = 1.0, step_v: float = 0.05) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = title
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_label(lbl, 14, UITheme.COL_TEXT)
	row.add_child(lbl)

	var val_lbl := Label.new()
	val_lbl.custom_minimum_size = Vector2(54, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.text = "%d%%" % int(round(init_val * 100.0)) if max_v <= 1.01 else "%.2fx" % init_val
	UITheme.style_label(val_lbl, 13, UITheme.COL_ACCENT, true, true)
	row.add_child(val_lbl)

	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.value = init_val
	sl.custom_minimum_size = Vector2(210, 22)
	sl.value_changed.connect(func(v: float):
		val_lbl.text = "%d%%" % int(round(v * 100.0)) if max_v <= 1.01 else "%.2fx" % v
		cb.call(v)
	)
	row.add_child(sl)
	return sl
