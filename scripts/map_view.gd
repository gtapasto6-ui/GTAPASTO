class_name MapView
extends Control
## Vista del mapa. Sirve para el minimapa (gira con la camara) y para el mapa completo
## (norte arriba, zoom con la rueda, arrastrar para mover, clic para marcar destino).

var gps: GPS
var is_mini := true
var center := Vector2.ZERO        # punto del mundo (x,z) en el centro de la vista
var zoom := 0.8                   # pixeles por metro
var rot := 0.0                    # giro del mapa (minimapa: yaw de la camara)
var actor_pos := Vector2.ZERO
var actor_yaw := 0.0
var hover_world := Vector2.ZERO
var hover_label := ""
var hover_on := false
var _press := Vector2.ZERO
var _down := false
var _dragged := false

const GREEN_ARROW := Color(1, 1, 1)

func w2l(p: Vector2) -> Vector2:
	return size * 0.5 + (p - center).rotated(rot) * zoom

func l2w(q: Vector2) -> Vector2:
	return center + ((q - size * 0.5) / zoom).rotated(-rot)

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents = true

func _process(_d: float) -> void:
	if not is_mini and is_visible_in_tree():
		queue_redraw()

# ---------------------------------------------------------------- dibujo
func _draw() -> void:
	if gps == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.10, 0.12, 0.16))
	if gps.map_tex != null:
		var tsz := Vector2(gps.map_tex.get_size()) / gps.map_scale
		draw_set_transform(w2l(gps.map_origin), rot, Vector2(zoom, zoom))
		draw_texture_rect(gps.map_tex, Rect2(Vector2.ZERO, tsz), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not is_mini:
		_draw_labels()
	_draw_gangs()
	_draw_route()
	_draw_dest()
	_draw_actor()
	if is_mini:
		_draw_north()
	else:
		_draw_full_hud()

func _on_screen(p: Vector2, m := 40.0) -> bool:
	return p.x > -m and p.y > -m and p.x < size.x + m and p.y < size.y + m

func _text(s: String, pos: Vector2, fs: int, col: Color, center_x := false) -> void:
	var f := ThemeDB.fallback_font
	var p := pos
	if center_x:
		p.x -= f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.5
	draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0, 0, 0, 0.9))
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

func _draw_labels() -> void:
	# barrios (letra grande y suave cuando se ve la ciudad completa)
	if zoom < 1.4:
		var fs := int(clampf(10.0 + zoom * 12.0, 11.0, 22.0))
		for b in gps.w.data["barrios"]:
			var q := w2l(Vector2(b["p"][0], b["p"][1]))
			if _on_screen(q, 60.0):
				_text(String(b["name"]).to_upper(), q, fs, Color(0.75, 0.82, 0.95, 0.75), true)
	# nombres de calles
	if zoom >= 0.7:
		var f := ThemeDB.fallback_font
		var fs2 := int(clampf(9.0 + zoom * 3.0, 10.0, 15.0))
		for s in gps.streets:
			if zoom < 1.2 and float(s["len"]) < 140.0:
				continue
			var q := w2l(s["p"])
			if not _on_screen(q, 80.0):
				continue
			var nm := String(s["n"])
			var ang: float = float(s["ang"]) + rot
			draw_set_transform(q, ang, Vector2.ONE)
			var wd := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
			draw_string_outline(f, Vector2(-wd * 0.5, 4), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, 5, Color(0.05, 0.05, 0.08, 0.95))
			draw_string(f, Vector2(-wd * 0.5, 4), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(0.95, 0.95, 0.85))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# lugares de interes
	if zoom >= 0.35:
		for pl in gps.pois:
			var q := w2l(pl["p"])
			if not _on_screen(q, 20.0):
				continue
			draw_circle(q, 7.0, Color.WHITE)
			draw_circle(q, 5.0, pl["col"])
			if zoom >= 1.1:
				_text(String(pl["name"]), q + Vector2(0, -11), 12, Color(1, 1, 1), true)

## Territorio de cada pandilla: circulo suave de su color (y el nombre en el mapa grande).
func _draw_gangs() -> void:
	var gm: GangManager = gps.w.gangs
	if gm == null:
		return
	var r := maxf(18.0 * zoom, 5.0)
	for g in gm.gangs:
		var q := w2l((g as Gang).center2)
		if not _on_screen(q, r + 30.0):
			continue
		var c: Color = (g as Gang).color
		draw_circle(q, r, Color(c.r, c.g, c.b, 0.22))
		draw_arc(q, r, 0.0, TAU, 24, Color(c.r, c.g, c.b, 0.85), 1.5 if is_mini else 2.0, true)
		if not is_mini and zoom >= 0.9:
			_text((g as Gang).gang_name, q + Vector2(0, r + 14.0), 12, Color(c.r * 0.5 + 0.5, c.g * 0.5 + 0.5, c.b * 0.5 + 0.5), true)

func _draw_route() -> void:
	if not gps.has_dest or gps.route.size() < 2:
		return
	var pts := PackedVector2Array()
	pts.append(w2l(actor_pos))
	var last := gps.route.size()
	if is_mini:
		last = mini(gps.route.size(), gps.cur_i + int(200.0 / gps.STEP / maxf(zoom, 0.3)) + 40)
	for i in range(gps.cur_i, last):
		pts.append(w2l(gps.route[i]))
	if pts.size() < 2:
		return
	var wl := 5.0 if is_mini else 6.0
	draw_polyline(pts, Color(0.12, 0.0, 0.12, 0.95), wl + 4.0, true)
	draw_polyline(pts, GPS.ROUTE_COL, wl, true)

func _pin(p: Vector2, s: float) -> void:
	var head := p + Vector2(0, -s * 2.1)
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, 1), head + Vector2(-s * 0.9, s * 0.35), head + Vector2(s * 0.9, s * 0.35)]), Color.WHITE)
	draw_circle(head, s + 2.0, Color.WHITE)
	draw_circle(head, s, GPS.ROUTE_COL)
	draw_circle(head, s * 0.38, Color.WHITE)

func _draw_dest() -> void:
	if not gps.has_dest:
		return
	var q := w2l(gps.dest)
	if is_mini:
		var r := size.x * 0.5 - 16.0
		var d := q - size * 0.5
		if d.length() > r:                     # fuera del circulo: flecha en el borde
			var dir := d.normalized()
			var e := size * 0.5 + dir * r
			draw_set_transform(e, dir.angle() + PI * 0.5, Vector2.ONE)
			draw_colored_polygon(PackedVector2Array([Vector2(0, -11), Vector2(10, 8), Vector2(0, 3), Vector2(-10, 8)]), Color.WHITE)
			draw_colored_polygon(PackedVector2Array([Vector2(0, -8), Vector2(7, 6), Vector2(0, 2), Vector2(-7, 6)]), GPS.ROUTE_COL)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			return
		_pin(q, 6.0)
	else:
		_pin(q, 9.0)

func _draw_actor() -> void:
	var q := w2l(actor_pos)
	if not _on_screen(q, 30.0):
		return
	draw_set_transform(q, rot - actor_yaw, Vector2.ONE if is_mini else Vector2(1.15, 1.15))
	draw_colored_polygon(PackedVector2Array([Vector2(0, -15), Vector2(12, 13), Vector2(0, 7), Vector2(-12, 13)]), Color.BLACK)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -11), Vector2(8.5, 10), Vector2(0, 5.5), Vector2(-8.5, 10)]), Color(0.35, 0.85, 1.0) if gps.w.in_veh() else Color.WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_north() -> void:
	var r := size.x * 0.5 - 12.0
	var q := size * 0.5 + Vector2(0, -r).rotated(rot)
	draw_circle(q, 9.0, Color(0.05, 0.05, 0.08, 0.9))
	_text("N", q + Vector2(-4, 5), 13, Color(1, 0.35, 0.3), false)

func _draw_full_hud() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.08, 0.82)
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(2)
	sb.border_color = Color(1, 1, 1, 0.18)
	# barra superior
	draw_style_box(sb, Rect2(16, 14, 560, 76))
	_text("MAPA DE PASTO", Vector2(32, 42), 22, Color(1, 0.88, 0.4))
	if gps.has_dest:
		var d := gps.remaining if gps.route_ok else actor_pos.distance_to(gps.dest)
		var tm := gps.eta_text()
		_text("%s" % gps.dest_name, Vector2(32, 66), 16, GPS.ROUTE_COL)
		_text("%s  -  %s%s" % [GPS.fmt_dist(d), tm, "" if gps.route_ok else "  (sin ruta, en linea recta)"], Vector2(32, 84), 14, Color.WHITE)
	else:
		_text("Sin destino. Haz clic en el mapa para marcar uno.", Vector2(32, 68), 15, Color(0.85, 0.85, 0.85))
	# ayuda
	draw_style_box(sb, Rect2(16, size.y - 50, 900, 36))
	_text("Clic: marcar destino   |   Arrastrar: mover   |   Rueda: zoom   |   Clic der. / X: quitar destino   |   Espacio: centrar   |   M / Esc: cerrar", Vector2(30, size.y - 26), 13, Color(0.9, 0.9, 0.9))
	# tooltip
	if hover_on and hover_label != "":
		var m := get_local_mouse_position()
		var f := ThemeDB.fallback_font
		var txt := "%s  (%s)" % [hover_label, GPS.fmt_dist(actor_pos.distance_to(hover_world))]
		var wd := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var rc := Rect2(m + Vector2(16, 12), Vector2(wd + 20, 28))
		if rc.end.x > size.x:
			rc.position.x = m.x - rc.size.x - 8
		draw_style_box(sb, rc)
		_text(txt, rc.position + Vector2(10, 20), 14, Color.WHITE)

# ---------------------------------------------------------------- entrada (mapa completo)
func _gui_input(event: InputEvent) -> void:
	if is_mini or gps == null:
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _down:
			if mm.position.distance_to(_press) > 6.0:
				_dragged = true
			if _dragged:
				center -= mm.relative / zoom
				_clamp_center()
		_update_hover(mm.position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var before := l2w(mb.position)
			zoom = clampf(zoom * (1.18 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.18), 0.22, 2.6)
			center += before - l2w(mb.position)
			_clamp_center()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_down = true
				_dragged = false
				_press = mb.position
			else:
				if _down and not _dragged:
					_click(mb.position)
				_down = false
				_dragged = false
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			gps.clear_dest()
	accept_event()

func _clamp_center() -> void:
	var o := gps.map_origin
	center = center.clamp(o, o + gps.map_size_m)

func _nearest_poi(q: Vector2, max_px: float) -> Dictionary:
	var best := {}
	var bd := max_px
	for pl in gps.pois:
		var d := w2l(pl["p"]).distance_to(q)
		if d < bd:
			bd = d
			best = pl
	return best

func _update_hover(q: Vector2) -> void:
	hover_on = true
	var pl := _nearest_poi(q, 14.0)
	if not pl.is_empty():
		hover_world = pl["p"]
		hover_label = "%s - %s" % [pl["name"], pl["kind_es"]]
		return
	hover_world = l2w(q)
	hover_label = gps.describe(hover_world)

func _click(q: Vector2) -> void:
	var pl := _nearest_poi(q, 14.0)
	if not pl.is_empty():
		gps.set_dest(pl["p"], String(pl["name"]))
	else:
		var wp := l2w(q)
		gps.set_dest(wp, gps.describe(wp))
