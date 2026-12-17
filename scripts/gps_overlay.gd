class_name GpsOverlay
extends Control
## Capa sobre el juego: panel de ruta (giro, distancia, tiempo) y marcador flotante del destino.

var gps: GPS

func _fmt_turn() -> String:
	if gps.turn_dist < 0.0:
		return "Sigue recto"
	var side := "derecha" if gps.turn_angle > 0.0 else "izquierda"
	if absf(gps.turn_angle) > 2.4:
		return "Da la vuelta"
	if absf(gps.turn_angle) < 1.0:
		return "Gira ligero a la %s" % side
	return "Gira a la %s" % side

func _txt(s: String, pos: Vector2, fs: int, col: Color, center_x := false) -> void:
	var f := UITheme.font_bold()
	var p := pos
	if center_x:
		p.x -= f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.5
	draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0.02, 0.02, 0.04, 0.92))
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

func _draw() -> void:
	if gps == null or gps.w == null or not gps.has_dest or gps.is_map_open():
		return
	var vs := get_viewport_rect().size
	var total := gps.remaining if gps.route_ok else gps.actor_pos().distance_to(gps.dest)
	_draw_marker(vs, total)
	_draw_panel(vs, total)

func _draw_marker(vs: Vector2, total: float) -> void:
	var cam: Camera3D = gps.w.rig.cam
	var wp := Vector3(gps.dest.x, Ground.h(gps.dest.x, gps.dest.y) + 9.0, gps.dest.y)
	var c := vs * 0.5
	var behind := cam.is_position_behind(wp)
	var s := cam.unproject_position(wp)
	if behind:
		s = c * 2.0 - s
	var m := 70.0
	var off := behind or s.x < m or s.y < m or s.x > vs.x - m or s.y > vs.y - m
	var pos := s
	var rot := 0.0
	if off:
		var d := s - c
		if d.length() < 1.0:
			d = Vector2(0, -1)
		var t := minf((c.x - m) / maxf(absf(d.x), 0.001), (c.y - m) / maxf(absf(d.y), 0.001))
		pos = c + d * t
		rot = d.angle() + PI * 0.5
	# rombo
	var r := 13.0
	draw_set_transform(pos, 0.0, Vector2.ONE)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -r - 3), Vector2(r + 3, 0), Vector2(0, r + 3), Vector2(-r - 3, 0)]), Color.WHITE)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -r), Vector2(r, 0), Vector2(0, r), Vector2(-r, 0)]), GPS.ROUTE_COL)
	if off:
		draw_set_transform(pos, rot, Vector2.ONE)
		draw_colored_polygon(PackedVector2Array([Vector2(0, -r - 16), Vector2(8, -r - 5), Vector2(-8, -r - 5)]), Color.WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_txt(GPS.fmt_dist(total), pos + Vector2(0, 38), 16, Color.WHITE, true)

func _draw_panel(vs: Vector2, total: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.07, 0.09, 0.88)
	sb.set_corner_radius_all(12)
	sb.set_border_width_all(2)
	sb.border_color = Color(GPS.ROUTE_COL.r, GPS.ROUTE_COL.g, GPS.ROUTE_COL.b, 0.85)
	var pw := 440.0
	var rc := Rect2((vs.x - pw) * 0.5, 14, pw, 72)
	draw_style_box(sb, rc)
	# icono de giro
	var ic := rc.position + Vector2(40, 36)
	draw_circle(ic, 26, Color(0.12, 0.12, 0.18))
	var ang := 0.0
	if gps.route_ok and gps.turn_dist >= 0.0:
		ang = clampf(gps.turn_angle, -2.8, 2.8)
	draw_set_transform(ic, ang, Vector2.ONE)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -16), Vector2(12, -2), Vector2(4, -2), Vector2(4, 15), Vector2(-4, 15), Vector2(-4, -2), Vector2(-12, -2)]), Color.WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var tx := rc.position.x + 80.0
	if gps.route_ok:
		var line1 := _fmt_turn()
		if gps.turn_dist >= 0.0:
			line1 += "  en %s" % GPS.fmt_dist(gps.turn_dist)
		_txt(line1, Vector2(tx, rc.position.y + 28), 19, Color.WHITE)
	else:
		_txt("Sin ruta por calles: ve en linea recta", Vector2(tx, rc.position.y + 28), 16, Color(1, 0.8, 0.5))
	_txt(gps.dest_name, Vector2(tx, rc.position.y + 49), 15, GPS.ROUTE_COL)
	_txt("%s  -  %s" % [GPS.fmt_dist(total), gps.eta_text()], Vector2(tx, rc.position.y + 67), 14, Color(0.9, 0.9, 0.9))
