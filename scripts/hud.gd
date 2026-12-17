class_name Hud
extends CanvasLayer
## GTA PASTO — Fase 13 (Bloque P3.2): HUD minimalista comercial (<10% pantalla).
## Paleta Apple Dark + Naranja Pastuso, numerales tabulares, notificaciones apiladas,
## reloj con icono dia/noche, barras finas de salud/energia y capsula contextual.

var w: Node
var lbl_zone: Label
var lbl_street: Label
var lbl_speed: Label
var lbl_plane: Label
var lbl_clock: Label
var lbl_help: Label
var lbl_title: Label
var mini: MapView
var money: MoneyHud
var lbl_prompt: Label
var wanted_hud: WantedHud
var lbl_job: Label
var lbl_job2: Label
var _timer := 0.0
var _frame := 0
var _zone := ""
var _zone_tween: Tween

# Vida y energia (barras finas bajo el minimapa) + efectos de dano
const HP_W := 216.0
var hp_back: ColorRect
var hp_ghost: ColorRect
var hp_fill: ColorRect
var _arm_back: ColorRect
var _arm_fill: ColorRect
var vignette: TextureRect
var top: CanvasLayer
var fade: ColorRect
var wasted_bg: ColorRect
var wasted_title: Label
var wasted_sub: Label
var _hp_last := 100.0
var _hp_ghost := 100.0
var _flash := 0.0
var _clock := 0.0

# Contenedores estilizados Fase 13
var _job_card: PanelContainer
var _prompt_card: PanelContainer
var _speed_card: PanelContainer
var _lbl_veh_name: Label
var _clock_card: PanelContainer
var _notif_box: VBoxContainer
var _notifs: Array[Dictionary] = []
var _prompt_alpha := 0.0
var _mm_ring: Panel
var _mm_zone_lbl: Label

func _label(size: int, bold: bool = false, mono: bool = false) -> Label:
	var l := Label.new()
	UITheme.style_label(l, size, UITheme.COL_TEXT, bold, mono)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.85))
	l.add_theme_constant_override("outline_size", 4)
	add_child(l)
	return l

func setup(world: Node) -> void:
	w = world
	# --- Minimapa circular estilo Rockstar (clip nativo con Panel redondeado a radio = 108)
	var mm_clip := Panel.new()
	mm_clip.anchor_top = 1.0
	mm_clip.anchor_bottom = 1.0
	mm_clip.offset_left = 22
	mm_clip.offset_right = 238
	mm_clip.offset_top = -256
	mm_clip.offset_bottom = -40
	var sb_clip := StyleBoxFlat.new()
	sb_clip.bg_color = Color(0.06, 0.07, 0.09, 1.0)
	sb_clip.set_corner_radius_all(108)
	sb_clip.anti_aliasing = true
	mm_clip.add_theme_stylebox_override("panel", sb_clip)
	mm_clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	mm_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mm_clip)

	mini = MapView.new()
	mini.gps = w.gps
	mini.is_mini = true
	mini.set_anchors_preset(Control.PRESET_FULL_RECT)
	mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mm_clip.add_child(mini)

	_mm_ring = Panel.new()
	_mm_ring.anchor_top = 1.0
	_mm_ring.anchor_bottom = 1.0
	_mm_ring.offset_left = 22
	_mm_ring.offset_right = 238
	_mm_ring.offset_top = -256
	_mm_ring.offset_bottom = -40
	var sb_ring := StyleBoxFlat.new()
	sb_ring.draw_center = false
	sb_ring.set_corner_radius_all(108)
	sb_ring.set_border_width_all(3)
	sb_ring.border_color = Color(0.95, 0.40, 0.17, 0.72)
	sb_ring.shadow_color = Color(0, 0, 0, 0.55)
	sb_ring.shadow_size = 12
	sb_ring.anti_aliasing = true
	_mm_ring.add_theme_stylebox_override("panel", sb_ring)
	_mm_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_mm_ring)

	# Etiqueta discreta de barrio pegada al borde superior del minimapa
	_mm_zone_lbl = Label.new()
	_mm_zone_lbl.anchor_top = 1.0
	_mm_zone_lbl.anchor_bottom = 1.0
	_mm_zone_lbl.offset_left = 26
	_mm_zone_lbl.offset_right = 234
	_mm_zone_lbl.offset_top = -278
	_mm_zone_lbl.offset_bottom = -258
	_mm_zone_lbl.text = "SAN JUAN DE PASTO"
	UITheme.style_label(_mm_zone_lbl, 11, Color(0.95, 0.95, 0.97, 0.88), true)
	_mm_zone_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.9))
	_mm_zone_lbl.add_theme_constant_override("outline_size", 3)
	_mm_zone_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_mm_zone_lbl)

	_build_health()

	# --- Reloj + icono dia/noche/clima (arriba a la derecha en capsula oscura)
	_clock_card = PanelContainer.new()
	_clock_card.anchor_left = 1.0
	_clock_card.anchor_right = 1.0
	_clock_card.offset_left = -164
	_clock_card.offset_right = -22
	_clock_card.offset_top = 14
	_clock_card.offset_bottom = 48
	_clock_card.add_theme_stylebox_override("panel", UITheme.panel_box(Color(0.07, 0.08, 0.10, 0.78), Color(1, 1, 1, 0.12), 14, 1, 6))
	_clock_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_clock_card)

	lbl_clock = Label.new()
	lbl_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.style_label(lbl_clock, 15, UITheme.COL_TEXT, true, true)
	lbl_clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clock_card.add_child(lbl_clock)

	# --- Dinero y estrellas (arriba a la derecha, bajo el reloj)
	money = MoneyHud.new()
	add_child(money)
	money.setup(w.wallet)
	wanted_hud = WantedHud.new()
	wanted_hud.setup(w)
	add_child(wanted_hud)

	# --- Tarjeta de objetivo de mision / historia (arriba al centro)
	_job_card = PanelContainer.new()
	_job_card.anchor_left = 0.5
	_job_card.anchor_right = 0.5
	_job_card.offset_left = -250
	_job_card.offset_right = 250
	_job_card.offset_top = 12
	_job_card.offset_bottom = 66
	var sb_job := UITheme.panel_box(Color(0.07, 0.08, 0.10, 0.76), Color(1, 1, 1, 0.10), 10, 1, 8)
	sb_job.border_width_left = 3
	sb_job.border_color = UITheme.COL_ACCENT
	_job_card.add_theme_stylebox_override("panel", sb_job)
	_job_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_job_card)

	var job_v := VBoxContainer.new()
	job_v.add_theme_constant_override("separation", 2)
	job_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_job_card.add_child(job_v)

	lbl_job = Label.new()
	lbl_job.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.style_label(lbl_job, 14, UITheme.COL_TEXT, true)
	lbl_job.mouse_filter = Control.MOUSE_FILTER_IGNORE
	job_v.add_child(lbl_job)

	lbl_job2 = Label.new()
	lbl_job2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.style_label(lbl_job2, 12, UITheme.COL_TEXT_SEC, false)
	lbl_job2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	job_v.add_child(lbl_job2)

	# --- Aviso contextual de interaccion (abajo al centro, capsula con fade)
	_prompt_card = PanelContainer.new()
	_prompt_card.anchor_left = 0.5
	_prompt_card.anchor_right = 0.5
	_prompt_card.anchor_top = 1.0
	_prompt_card.anchor_bottom = 1.0
	_prompt_card.offset_left = -210
	_prompt_card.offset_right = 210
	_prompt_card.offset_top = -108
	_prompt_card.offset_bottom = -68
	var sb_p := UITheme.panel_box(Color(0.07, 0.08, 0.10, 0.86), UITheme.COL_ACCENT, 18, 1, 8)
	_prompt_card.add_theme_stylebox_override("panel", sb_p)
	_prompt_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_card.visible = false
	add_child(_prompt_card)

	lbl_prompt = Label.new()
	lbl_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.style_label(lbl_prompt, 15, UITheme.COL_TEXT, true)
	lbl_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_prompt.visible = false
	_prompt_card.add_child(lbl_prompt)

	# --- Zona y calle (abajo a la derecha, editorial limpio)
	lbl_zone = _label(26, true)
	lbl_zone.anchor_left = 1.0
	lbl_zone.anchor_right = 1.0
	lbl_zone.anchor_top = 1.0
	lbl_zone.anchor_bottom = 1.0
	lbl_zone.offset_left = -460
	lbl_zone.offset_right = -24
	lbl_zone.offset_top = -152
	lbl_zone.offset_bottom = -114
	lbl_zone.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_zone.modulate.a = 0.0

	lbl_street = _label(15, false)
	lbl_street.anchor_left = 1.0
	lbl_street.anchor_right = 1.0
	lbl_street.anchor_top = 1.0
	lbl_street.anchor_bottom = 1.0
	lbl_street.offset_left = -460
	lbl_street.offset_right = -24
	lbl_street.offset_top = -114
	lbl_street.offset_bottom = -90
	lbl_street.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_street.add_theme_color_override("font_color", Color(0.86, 0.88, 0.92))

	# --- Velocimetro en capsula (visible solo en vehiculo)
	_speed_card = PanelContainer.new()
	_speed_card.anchor_left = 1.0
	_speed_card.anchor_right = 1.0
	_speed_card.anchor_top = 1.0
	_speed_card.anchor_bottom = 1.0
	_speed_card.offset_left = -194
	_speed_card.offset_right = -22
	_speed_card.offset_top = -74
	_speed_card.offset_bottom = -20
	_speed_card.add_theme_stylebox_override("panel", UITheme.panel_box(Color(0.07, 0.08, 0.10, 0.84), Color(1, 1, 1, 0.14), 10, 1, 8))
	_speed_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speed_card.visible = false
	add_child(_speed_card)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 0)
	sv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speed_card.add_child(sv)

	lbl_speed = Label.new()
	lbl_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UITheme.style_label(lbl_speed, 22, UITheme.COL_TEXT, true, true)
	lbl_speed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sv.add_child(lbl_speed)

	_lbl_veh_name = Label.new()
	_lbl_veh_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UITheme.style_label(_lbl_veh_name, 10, UITheme.COL_ACCENT, true)
	_lbl_veh_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sv.add_child(_lbl_veh_name)

	lbl_plane = _label(16, true, true)
	lbl_plane.anchor_left = 1.0
	lbl_plane.anchor_right = 1.0
	lbl_plane.anchor_top = 1.0
	lbl_plane.anchor_bottom = 1.0
	lbl_plane.offset_left = -460
	lbl_plane.offset_right = -24
	lbl_plane.offset_top = -220
	lbl_plane.offset_bottom = -126
	lbl_plane.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_plane.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	lbl_plane.visible = false

	# --- Panel de notificaciones apiladas (arriba a la izquierda, max 3)
	_notif_box = VBoxContainer.new()
	_notif_box.position = Vector2(22, 16)
	_notif_box.custom_minimum_size = Vector2(340, 0)
	_notif_box.add_theme_constant_override("separation", 8)
	_notif_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_notif_box)

	# --- Ayuda rapida (F1)
	lbl_help = _label(13, false)
	lbl_help.position = Vector2(22, 74)
	lbl_help.text = "WASD mover | Shift correr | Espacio saltar / freno | E vehículo o interior | H pito\nT hora | R reubicar | V cambiar vehículo | C clima | F9 gráficos | F5/F6 guardar-cargar | ESC pausa | F1 ayuda\nM mapa Rockstar | X quitar destino | G guía 3D | Q radio | Z siguiente tema | F2-F3 fotos | F4 lugares\nJ trabajos locales | N historia de Pasto | P ir a la avioneta"
	lbl_help.visible = false

	# --- Titulo editorial de entrada
	lbl_title = _label(42, true)
	lbl_title.anchor_left = 0.0
	lbl_title.anchor_right = 1.0
	lbl_title.anchor_top = 0.36
	lbl_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_title.text = "SAN JUAN DE PASTO"
	var tw := create_tween()
	tw.tween_interval(2.4)
	tw.tween_property(lbl_title, "modulate:a", 0.0, 1.2)

func push_notification(msg: String, tag: String = "PASTO", accent: Color = UITheme.COL_ACCENT, duration: float = 4.5) -> void:
	if _notif_box == null:
		return
	# Maximo 3 notificaciones simultaneas
	while _notifs.size() >= 3:
		var old: Dictionary = _notifs.pop_front()
		if is_instance_valid(old["node"]):
			old["node"].queue_free()

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(320, 0)
	var sb := UITheme.panel_box(Color(0.07, 0.08, 0.11, 0.90), Color(1, 1, 1, 0.12), 8, 1, 10)
	sb.border_width_left = 4
	sb.border_color = accent
	card.add_theme_stylebox_override("panel", sb)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notif_box.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vb)

	var l_tag := Label.new()
	l_tag.text = tag.to_upper()
	UITheme.style_label(l_tag, 10, accent, true)
	l_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(l_tag)

	var l_msg := Label.new()
	l_msg.text = msg
	l_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.style_label(l_msg, 13, UITheme.COL_TEXT, false)
	l_msg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(l_msg)

	var bar := ColorRect.new()
	bar.custom_minimum_size = Vector2(0, 2)
	bar.color = accent
	bar.size_flags_horizontal = Control.SIZE_FILL
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(bar)

	# Animacion de entrada deslizante
	card.modulate.a = 0.0
	card.position.x = -36.0
	var tw := card.create_tween().set_parallel(true)
	tw.tween_property(card, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(card, "position:x", 0.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	_notifs.append({"node": card, "bar": bar, "t": duration, "dur": duration})

func _update_notifs(delta: float) -> void:
	var keep: Array[Dictionary] = []
	for item in _notifs:
		var card: Control = item["node"]
		if not is_instance_valid(card):
			continue
		item["t"] = float(item["t"]) - delta
		var frac := clampf(float(item["t"]) / float(item["dur"]), 0.0, 1.0)
		var bar: ColorRect = item["bar"]
		if is_instance_valid(bar):
			bar.scale.x = frac
		if float(item["t"]) <= 0.0:
			var tw := card.create_tween()
			tw.tween_property(card, "modulate:a", 0.0, 0.25)
			tw.tween_callback(card.queue_free)
		else:
			keep.append(item)
	_notifs = keep

func _process(delta: float) -> void:
	if w == null or w.player == null:
		return
	_update_health(delta)
	_update_prompt(delta)
	_update_notifs(delta)

	if w.missions != null:
		var m: Missions = w.missions
		if m.active():
			lbl_job.text = m.hud_title()
			lbl_job2.text = m.hud_detail()
			lbl_job.add_theme_color_override("font_color", UITheme.COL_GOLD)
			lbl_job2.add_theme_color_override("font_color", UITheme.COL_DANGER if m.timer_urgent() else UITheme.COL_TEXT)
			_job_card.visible = true
		elif w.story != null and w.story.active:
			lbl_job.text = w.story.hud_summary()
			lbl_job2.text = "[N] ver objetivo  ·  [J] trabajos"
			lbl_job.add_theme_color_override("font_color", Color(0.45, 0.85, 1.0))
			lbl_job2.add_theme_color_override("font_color", UITheme.COL_TEXT_SEC)
			_job_card.visible = true
		else:
			lbl_job.text = m.hud_title() + ("  ·  " + w.story.hud_summary() if w.story != null else "")
			lbl_job2.text = m.hud_detail()
			lbl_job.add_theme_color_override("font_color", Color(0.88, 0.90, 0.94, 0.85))
			lbl_job2.add_theme_color_override("font_color", UITheme.COL_TEXT_SEC)
			_job_card.visible = not w.in_plane
		lbl_job.visible = _job_card.visible

	var t: Node3D = w.actor()
	var yaw: float = w.rig.yaw
	var pos := t.global_position
	var spd: float = absf(t.speed) if w.in_veh() else 0.0
	mini.center = Vector2(pos.x, pos.z)
	mini.rot = yaw if SettingsMenu.minimap_rotate else 0.0
	mini.zoom = lerpf(mini.zoom, 0.25 if w.in_plane else lerpf(0.95, 0.50, clampf(spd / 25.0, 0.0, 1.0)), clampf(3.0 * delta, 0.0, 1.0))
	mini.actor_pos = mini.center
	mini.actor_yaw = t.rotation.y
	mini.queue_redraw()

	# Reloj con icono de sol/luna/lluvia (sin errores de propiedad)
	var icon := "☀"
	var hr: float = w.daynight.hour
	if hr < 6.0 or hr >= 18.5:
		icon = "☾"
	if w.weather != null:
		if w.weather.rain > 0.2:
			icon = "☂"
		elif w.weather.state == WeatherSystem.State.FOG:
			icon = "☁"
	lbl_clock.text = "%s  %s" % [icon, w.daynight.hour_text()]

	# Evitar solapamiento entre _job_card y el banner turn-by-turn del GPS
	var gps_active: bool = (w.gps != null and w.gps.has_dest)
	var job_y := 86.0 if gps_active else 12.0
	_job_card.offset_top = job_y
	_job_card.offset_bottom = job_y + 52.0

	var show_veh: bool = w.in_veh()
	_speed_card.visible = show_veh
	lbl_speed.visible = show_veh
	lbl_plane.visible = w.in_plane
	if w.in_plane:
		lbl_speed.text = "%d km/h" % w.plane.kmh()
		_lbl_veh_name.text = "AVIONETA"
		lbl_plane.text = _plane_text()
	elif w.in_car:
		lbl_speed.text = "%d km/h" % int(absf(w.car.speed) * 3.6)
		_lbl_veh_name.text = VehicleModels.display_name(w.car.model_id).to_upper()

	if Input.is_action_just_pressed("help"):
		lbl_help.visible = not lbl_help.visible

	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 0.25
	var p := Vector2(pos.x, pos.z)
	var bn := ""
	if w.sectors != null and w.sectors.current_barrio != "":
		bn = w.sectors.current_barrio
	else:
		var bd := INF
		for b in w.data["barrios"]:
			var d := p.distance_squared_to(Vector2(b["p"][0], b["p"][1]))
			if d < bd:
				bd = d
				bn = b["name"]
	if bn != "":
		_mm_zone_lbl.text = bn.to_upper()
	if bn != _zone:
		_zone = bn
		lbl_zone.text = bn
		if _zone_tween:
			_zone_tween.kill()
		_zone_tween = create_tween()
		lbl_zone.modulate.a = 0.0
		_zone_tween.tween_property(lbl_zone, "modulate:a", 1.0, 0.35)
		_zone_tween.tween_interval(2.8)
		_zone_tween.tween_property(lbl_zone, "modulate:a", 0.0, 0.9)
	lbl_street.text = w.city.nearest_street_name(p, 14.0)

func _update_prompt(delta: float) -> void:
	var txt := ""
	if w.player.dead:
		txt = ""
	elif w.in_plane:
		txt = "[E]  Bajar de la avioneta" if w.plane.on_ground and w.plane.speed < 5.0 else ""
	elif w.in_car:
		txt = "[E]  Bajar del vehículo" if absf(w.car.speed) < 6.0 else ""
	else:
		if w.interiors != null:
			txt = w.interiors.prompt_text()
		if txt == "":
			var pp: Vector3 = w.player.global_position
			var dc := pp.distance_to(w.car.global_position)
			var dpl: float = pp.distance_to(w.plane.global_position) if w.plane != null else 1e9
			if dpl < 8.0 and dpl < dc:
				txt = "[E]  Subir a la avioneta"
			elif dc < 6.0:
				txt = "[E]  Subir al vehículo"
	var want := txt != ""
	_prompt_alpha = move_toward(_prompt_alpha, 1.0 if want else 0.0, delta * 6.0)
	_prompt_card.visible = _prompt_alpha > 0.02
	lbl_prompt.visible = _prompt_card.visible
	_prompt_card.modulate.a = _prompt_alpha
	if want:
		lbl_prompt.text = txt

func _plane_text() -> String:
	var p: PlayerPlane = w.plane
	var n := int(round(p.throttle * 10.0))
	var txt := "ALTURA %d m\nPOTENCIA [%s%s] %d%%" % [int(p.altitude()), "#".repeat(n), "-".repeat(10 - n), int(round(p.throttle * 100.0))]
	if p.stalled:
		txt += "\n¡PÉRDIDA! baja la nariz (W) y dale potencia"
	elif p.on_ground and p.speed < 1.0 and p.throttle < 0.05:
		txt += "\nShift = potencia   (a ~100 km/h levanta con S)"
	elif p.near_edge and not p.on_ground:
		txt += "\nFIN DEL MAPA"
	return txt

# ---------------------------------------------------------------- vida y energia
func _build_health() -> void:
	# Barra fina de salud + barra fina de energia/armadura debajo del minimapa
	hp_back = _bar(Color(0.04, 0.05, 0.07, 0.90), 22.0, 22.0 + HP_W, -32.0, -24.0)
	hp_ghost = _bar(Color(0.90, 0.90, 0.85, 0.85), 22.0, 22.0 + HP_W, -31.0, -25.0)
	hp_fill = _bar(UITheme.COL_SUCCESS, 22.0, 22.0 + HP_W, -31.0, -25.0)
	_arm_back = _bar(Color(0.04, 0.05, 0.07, 0.90), 22.0, 22.0 + HP_W, -22.0, -16.0)
	_arm_fill = _bar(Color(0.24, 0.62, 0.95), 22.0, 22.0 + HP_W, -21.0, -17.0)

	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.7, 0.0, 0.0, 0.0), Color(0.7, 0.0, 0.0, 0.0), Color(0.85, 0.02, 0.02, 0.85)])
	g.offsets = PackedFloat32Array([0.0, 0.58, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 256
	gt.height = 256
	vignette = TextureRect.new()
	vignette.texture = gt
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.modulate.a = 0.0
	add_child(vignette)

	top = CanvasLayer.new()
	top.layer = 20
	add_child(top)
	wasted_bg = ColorRect.new()
	wasted_bg.color = Color(0.18, 0.0, 0.0, 0.0)
	wasted_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	wasted_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(wasted_bg)
	wasted_title = Label.new()
	wasted_title.text = "TE DERRIBARON"
	UITheme.style_label(wasted_title, 76, UITheme.COL_DANGER, true)
	wasted_title.add_theme_color_override("font_outline_color", Color.BLACK)
	wasted_title.add_theme_constant_override("outline_size", 12)
	wasted_title.set_anchors_preset(Control.PRESET_FULL_RECT)
	wasted_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wasted_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	wasted_title.modulate.a = 0.0
	top.add_child(wasted_title)
	wasted_sub = Label.new()
	wasted_sub.text = "Te llevan al Hospital Civil..."
	UITheme.style_label(wasted_sub, 22, UITheme.COL_TEXT, false)
	wasted_sub.add_theme_color_override("font_outline_color", Color.BLACK)
	wasted_sub.add_theme_constant_override("outline_size", 6)
	wasted_sub.set_anchors_preset(Control.PRESET_FULL_RECT)
	wasted_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wasted_sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	wasted_sub.offset_top = 84
	wasted_sub.modulate.a = 0.0
	top.add_child(wasted_sub)
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(fade)

func _bar(c: Color, x0: float, x1: float, y0: float, y1: float) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.anchor_top = 1.0
	r.anchor_bottom = 1.0
	r.offset_left = x0
	r.offset_right = x1
	r.offset_top = y0
	r.offset_bottom = y1
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r

func _update_health(delta: float) -> void:
	_clock += delta
	var pl: PlayerChar = w.player
	var hp := pl.health
	var max_hp := PlayerChar.MAX_HEALTH
	if hp < _hp_last - 0.01:
		_flash = clampf(_flash + (_hp_last - hp) / 20.0 * 0.7, 0.0, 1.0)
	_hp_last = hp
	_hp_ghost = move_toward(_hp_ghost, hp, (22.0 if _hp_ghost > hp else 60.0) * delta)
	_flash = maxf(_flash - 1.6 * delta, 0.0)
	var f := clampf(hp / max_hp, 0.0, 1.0)
	hp_fill.offset_right = 22.0 + HP_W * f
	hp_ghost.offset_right = 22.0 + HP_W * clampf(_hp_ghost / max_hp, 0.0, 1.0)
	var low := f < 0.3
	var col := UITheme.COL_SUCCESS
	if low:
		var k := 0.5 + 0.5 * sin(_clock * 8.0)
		col = UITheme.COL_DANGER.lerp(Color(1.0, 0.48, 0.35), k)
	hp_fill.color = col

	var stam := 1.0
	if w.in_car and w.car != null and w.car.damage != null:
		stam = clampf(w.car.damage.fraction(), 0.0, 1.0)
		_arm_fill.color = Color(0.95, 0.65, 0.22) if stam < 0.5 else Color(0.24, 0.62, 0.95)
	else:
		_arm_fill.color = Color(0.24, 0.62, 0.95)
		stam = clampf(1.0 - (0.35 if Input.is_action_pressed("run") else 0.0), 0.25, 1.0)
	_arm_fill.offset_right = 22.0 + HP_W * stam

	var v := _flash
	if low and not pl.dead:
		v = maxf(v, (0.18 + 0.12 * sin(_clock * 5.0)) * (1.0 - f / 0.3))
	if pl.dead:
		v = 0.95
	vignette.modulate.a = v

func set_wasted_text(title: String, sub: String) -> void:
	wasted_title.text = title
	wasted_sub.text = sub

func show_wasted(on: bool) -> void:
	var tw := create_tween().set_parallel(true)
	tw.tween_property(wasted_bg, "color:a", 0.55 if on else 0.0, 1.0 if on else 0.4)
	tw.tween_property(wasted_title, "modulate:a", 1.0 if on else 0.0, 0.8 if on else 0.3)
	tw.tween_property(wasted_sub, "modulate:a", 1.0 if on else 0.0, 1.4 if on else 0.3)

func fade_to(a: float, t: float) -> Tween:
	var tw := create_tween()
	tw.tween_property(fade, "color:a", a, t)
	return tw
