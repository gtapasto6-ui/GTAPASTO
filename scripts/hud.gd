class_name Hud
extends CanvasLayer
## Interfaz: zona, calle, reloj, velocimetro, minimapa y ayuda.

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
# vida (estilo GTA 5: barrita pegada al minimapa) + efectos de dano
const HP_W := 230.0
var hp_back: ColorRect
var hp_ghost: ColorRect
var hp_fill: ColorRect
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

func _label(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 7)
	add_child(l)
	return l

func setup(world: Node) -> void:
	w = world
	# --- minimapa 2D (usa el mapa dibujado por GPS; gira con la camara, arriba = adelante)
	mini = MapView.new()
	mini.gps = w.gps
	mini.is_mini = true
	mini.anchor_top = 1.0
	mini.anchor_bottom = 1.0
	mini.offset_left = 20
	mini.offset_right = 250
	mini.offset_top = -250
	mini.offset_bottom = -20
	mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mini)      # MapView ya recorta solo (clip_contents): sin shaders ni mascaras
	var mm_ring := Panel.new()
	mm_ring.anchor_top = 1.0
	mm_ring.anchor_bottom = 1.0
	mm_ring.offset_left = 20
	mm_ring.offset_right = 250
	mm_ring.offset_top = -250
	mm_ring.offset_bottom = -20
	var sb_ring := StyleBoxFlat.new()
	sb_ring.draw_center = false
	sb_ring.set_corner_radius_all(4)
	sb_ring.set_border_width_all(6)
	sb_ring.border_color = Color(0.04, 0.04, 0.06, 0.95)
	sb_ring.anti_aliasing = true
	mm_ring.add_theme_stylebox_override("panel", sb_ring)
	mm_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mm_ring)
	_build_health()
	# --- dinero (arriba a la derecha, debajo del reloj)
	money = MoneyHud.new()
	add_child(money)
	money.setup(w.wallet)
	wanted_hud = WantedHud.new()
	wanted_hud.setup(w)
	add_child(wanted_hud)
	# --- trabajo actual (arriba al centro)
	lbl_job = _label(24)
	lbl_job.anchor_left = 0.0
	lbl_job.anchor_right = 1.0
	lbl_job.offset_top = 10
	lbl_job.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_job2 = _label(20)
	lbl_job2.anchor_left = 0.0
	lbl_job2.anchor_right = 1.0
	lbl_job2.offset_top = 42
	lbl_job2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# --- aviso de interaccion (abajo al centro)
	lbl_prompt = _label(26)
	lbl_prompt.anchor_left = 0.0
	lbl_prompt.anchor_right = 1.0
	lbl_prompt.anchor_top = 1.0
	lbl_prompt.anchor_bottom = 1.0
	lbl_prompt.offset_top = -150
	lbl_prompt.offset_bottom = -100
	lbl_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_prompt.visible = false
	# --- textos
	lbl_zone = _label(34)
	lbl_zone.anchor_left = 1.0
	lbl_zone.anchor_right = 1.0
	lbl_zone.anchor_top = 1.0
	lbl_zone.anchor_bottom = 1.0
	lbl_zone.offset_left = -640
	lbl_zone.offset_right = -30
	lbl_zone.offset_top = -120
	lbl_zone.offset_bottom = -70
	lbl_zone.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_zone.modulate.a = 0.0
	lbl_street = _label(20)
	lbl_street.anchor_left = 1.0
	lbl_street.anchor_right = 1.0
	lbl_street.anchor_top = 1.0
	lbl_street.anchor_bottom = 1.0
	lbl_street.offset_left = -640
	lbl_street.offset_right = -30
	lbl_street.offset_top = -70
	lbl_street.offset_bottom = -40
	lbl_street.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_speed = _label(30)
	lbl_speed.anchor_left = 1.0
	lbl_speed.anchor_right = 1.0
	lbl_speed.anchor_top = 1.0
	lbl_speed.anchor_bottom = 1.0
	lbl_speed.offset_left = -300
	lbl_speed.offset_right = -30
	lbl_speed.offset_top = -40
	lbl_speed.offset_bottom = -4
	lbl_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_plane = _label(22)
	lbl_plane.anchor_left = 1.0
	lbl_plane.anchor_right = 1.0
	lbl_plane.anchor_top = 1.0
	lbl_plane.anchor_bottom = 1.0
	lbl_plane.offset_left = -520
	lbl_plane.offset_right = -30
	lbl_plane.offset_top = -170
	lbl_plane.offset_bottom = -78
	lbl_plane.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_plane.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	lbl_plane.visible = false
	lbl_clock = _label(26)
	lbl_clock.anchor_left = 1.0
	lbl_clock.anchor_right = 1.0
	lbl_clock.offset_left = -200
	lbl_clock.offset_right = -24
	lbl_clock.offset_top = 14
	lbl_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_help = _label(14)
	lbl_help.position = Vector2(20, 14)
	lbl_help.text = "WASD mover | Shift correr | Espacio saltar / freno de mano | E subir-bajar / entrar a locales | H pito\nT cambiar momento del dia | R reubicar carro | V cambiar vehiculo | C clima | F9 graficos | F5/F6 guardar-cargar | ESC pausa e inventario | F1 ayuda\nM mapa grande (clic = destino) | X quitar destino | G guia 3D | Q radio | Z siguiente tema | F2-F3 fotos | F4 lugares\nClic izq golpear | Clic der guardia | F burlarse | J buscar trabajo | N historia de Pasto\nAVIONETA (E junto a ella; P = ir hasta ella): Shift/Ctrl potencia | W/S nariz | A/D girar | Espacio freno | I invertir W/S | R pista"
	lbl_title = _label(54)
	lbl_title.anchor_left = 0.0
	lbl_title.anchor_right = 1.0
	lbl_title.anchor_top = 0.35
	lbl_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_title.text = "PASTO\nSan Juan de Pasto"
	lbl_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(lbl_title, "modulate:a", 0.0, 1.5)

func _process(delta: float) -> void:
	if w == null or w.player == null:
		return
	_update_health(delta)
	_update_prompt()
	if w.missions != null:
		var m: Missions = w.missions
		if m.active():
			lbl_job.text = m.hud_title()
			lbl_job2.text = m.hud_detail()
			lbl_job.modulate = Color(1, 0.85, 0.3)
			lbl_job2.modulate = Color(1, 0.35, 0.3) if m.timer_urgent() else Color(1, 1, 1)
		elif w.story != null and w.story.active:
			lbl_job.text = w.story.hud_summary()
			lbl_job2.text = "[N] ver objetivo   |   [J] trabajos"
			lbl_job.modulate = Color(0.45, 0.85, 1.0)
			lbl_job2.modulate = Color(0.88, 0.94, 1.0)
		else:
			lbl_job.text = m.hud_title() + ("   |   " + w.story.hud_summary() if w.story != null else "")
			lbl_job2.text = m.hud_detail()
			lbl_job.modulate = Color(1, 1, 1, 0.55)
			lbl_job2.modulate = Color(1, 1, 1)
		lbl_job.visible = not w.in_plane or (w.story != null and w.story.active)
	var t: Node3D = w.actor()
	# minimapa: gira con la camara; se aleja un poco con la velocidad del carro
	var yaw: float = w.rig.yaw
	var pos := t.global_position
	var spd: float = absf(t.speed) if w.in_veh() else 0.0
	mini.center = Vector2(pos.x, pos.z)
	mini.rot = yaw
	mini.zoom = lerpf(mini.zoom, 0.25 if w.in_plane else lerpf(0.95, 0.5, clampf(spd / 25.0, 0.0, 1.0)), clampf(3.0 * delta, 0.0, 1.0))
	mini.actor_pos = mini.center
	mini.actor_yaw = t.rotation.y
	mini.queue_redraw()
	lbl_clock.text = w.daynight.hour_text()
	lbl_speed.visible = w.in_veh()
	lbl_plane.visible = w.in_plane
	if w.in_plane:
		lbl_speed.text = "%d km/h" % w.plane.kmh()
		lbl_plane.text = _plane_text()
	elif w.in_car:
		lbl_speed.text = "%d km/h" % int(absf(w.car.speed) * 3.6)
	if Input.is_action_just_pressed("help"):
		lbl_help.visible = not lbl_help.visible
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 0.25
	var p := Vector2(pos.x, pos.z)
	var bn := ""
	var bd := INF
	for b in w.data["barrios"]:
		var d := p.distance_to(Vector2(b["p"][0], b["p"][1]))
		if d < bd:
			bd = d
			bn = b["name"]
	if bn != _zone:
		_zone = bn
		lbl_zone.text = bn
		if _zone_tween:
			_zone_tween.kill()
		_zone_tween = create_tween()
		lbl_zone.modulate.a = 0.0
		_zone_tween.tween_property(lbl_zone, "modulate:a", 1.0, 0.4)
		_zone_tween.tween_interval(3.0)
		_zone_tween.tween_property(lbl_zone, "modulate:a", 0.0, 1.0)
	var sn := ""
	var sd := 14.0
	for s in w.city.segments:
		if s[2] == "":
			continue
		var c: Vector2 = Geometry2D.get_closest_point_to_segment(p, s[0], s[1])
		var d := p.distance_to(c)
		if d < sd:
			sd = d
			sn = s[2]
	lbl_street.text = sn

## Aviso "[E] ..." cuando hay algo con lo que puedes interactuar (carro, avioneta).
func _update_prompt() -> void:
	var txt := ""
	if w.player.dead:
		txt = ""
	elif w.in_plane:
		txt = "[E]  Bajar de la avioneta   (detenida en tierra)" if w.plane.on_ground and w.plane.speed < 5.0 else ""
	elif w.in_car:
		txt = "[E]  Bajar del carro" if absf(w.car.speed) < 6.0 else ""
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
				txt = "[E]  Subir al carro"
	lbl_prompt.visible = txt != ""
	if txt != "":
		lbl_prompt.text = txt

## Instrumentos de la avioneta: altura, potencia y avisos.
func _plane_text() -> String:
	var p: PlayerPlane = w.plane
	var n := int(round(p.throttle * 10.0))
	var txt := "ALTURA %d m\nPOTENCIA [%s%s] %d%%" % [int(p.altitude()), "#".repeat(n), "-".repeat(10 - n), int(round(p.throttle * 100.0))]
	if p.stalled:
		txt += "\n¡PERDIDA! baja la nariz (W) y dale potencia"
	elif p.on_ground and p.speed < 1.0 and p.throttle < 0.05:
		txt += "\nShift = potencia   (a ~100 km/h levanta la nariz con S)"
	elif p.near_edge and not p.on_ground:
		txt += "\nFIN DEL MAPA"
	return txt

# ---------------------------------------------------------------- vida
func _build_health() -> void:
	hp_back = _bar(Color(0.02, 0.03, 0.04, 0.9), 0.0, 8.0, 3.0)
	hp_ghost = _bar(Color(0.85, 0.85, 0.80, 0.85), 0.0, 8.0, 0.0)
	hp_fill = _bar(Color(0.36, 0.64, 0.34), 0.0, 8.0, 0.0)
	hp_back.offset_left = 17
	hp_back.offset_right = 20.0 + HP_W + 3.0
	hp_back.offset_top = -19
	hp_back.offset_bottom = -5
	# viñeta roja al recibir golpes
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.7, 0.0, 0.0, 0.0), Color(0.7, 0.0, 0.0, 0.0), Color(0.85, 0.02, 0.02, 0.9)])
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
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
	# capa superior: pantalla de "te derribaron" y fundido a negro
	top = CanvasLayer.new()
	top.layer = 20
	add_child(top)
	wasted_bg = ColorRect.new()
	wasted_bg.color = Color(0.25, 0.0, 0.0, 0.0)
	wasted_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	wasted_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(wasted_bg)
	wasted_title = Label.new()
	wasted_title.text = "TE DERRIBARON"
	wasted_title.add_theme_font_size_override("font_size", 84)
	wasted_title.add_theme_color_override("font_color", Color(0.85, 0.12, 0.10))
	wasted_title.add_theme_color_override("font_outline_color", Color.BLACK)
	wasted_title.add_theme_constant_override("outline_size", 14)
	wasted_title.set_anchors_preset(Control.PRESET_FULL_RECT)
	wasted_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wasted_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	wasted_title.modulate.a = 0.0
	top.add_child(wasted_title)
	wasted_sub = Label.new()
	wasted_sub.text = "Te llevan al Hospital Civil..."
	wasted_sub.add_theme_font_size_override("font_size", 26)
	wasted_sub.add_theme_color_override("font_outline_color", Color.BLACK)
	wasted_sub.add_theme_constant_override("outline_size", 8)
	wasted_sub.set_anchors_preset(Control.PRESET_FULL_RECT)
	wasted_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wasted_sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	wasted_sub.offset_top = 90
	wasted_sub.modulate.a = 0.0
	top.add_child(wasted_sub)
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(fade)

func _bar(c: Color, _x: float, h: float, _pad: float) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.anchor_top = 1.0
	r.anchor_bottom = 1.0
	r.offset_left = 20
	r.offset_right = 20.0 + HP_W
	r.offset_top = -16
	r.offset_bottom = -16.0 + h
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
	_hp_ghost = move_toward(_hp_ghost, hp, (22.0 if _hp_ghost > hp else 60.0) * delta)   # la estela blanca baja despacio
	_flash = maxf(_flash - 1.6 * delta, 0.0)
	var f := clampf(hp / max_hp, 0.0, 1.0)
	hp_fill.offset_right = 20.0 + HP_W * f
	hp_ghost.offset_right = 20.0 + HP_W * clampf(_hp_ghost / max_hp, 0.0, 1.0)
	var low := f < 0.3
	var col := Color(0.36, 0.64, 0.34)
	if low:
		var k := 0.5 + 0.5 * sin(_clock * 8.0)
		col = Color(0.80, 0.14, 0.12).lerp(Color(1.0, 0.45, 0.35), k)
	hp_fill.color = col
	var v := _flash
	if low and not pl.dead:
		v = maxf(v, (0.18 + 0.12 * sin(_clock * 5.0)) * (1.0 - f / 0.3))
	if pl.dead:
		v = 0.95
	vignette.modulate.a = v

## Pantalla "te derribaron" (true) o la quita (false).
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
