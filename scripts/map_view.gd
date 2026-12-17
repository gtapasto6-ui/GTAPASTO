class_name MapView
extends Control
## GTA PASTO — Fase 13 (Bloque P4): Vista Rockstar para minimapa circular y mapa completo.
## Zoom suave, cuadricula cartografica, iconos vectoriales por categoria, rutas alternativas,
## flechas direccionales, marcadores propios, blip pulsante y barra de coordenadas.

var gps: GPS
var is_mini := true
var center := Vector2.ZERO
var zoom := 0.8
var target_zoom := 0.8
var rot := 0.0
var actor_pos := Vector2.ZERO
var actor_yaw := 0.0
var hover_world := Vector2.ZERO
var hover_label := ""
var hover_on := false
var _press := Vector2.ZERO
var _down := false
var _dragged := false
var _t := 0.0
var _zoom_anchor_screen := Vector2.ZERO
var _zooming := false
static var _unit_circle := PackedVector2Array()
var _c_pts := PackedVector2Array()
var _c_uvs := PackedVector2Array()
var _c_cols := PackedColorArray()

func w2l(p: Vector2) -> Vector2:
	return size * 0.5 + (p - center).rotated(rot) * zoom

func l2w(q: Vector2) -> Vector2:
	return center + ((q - size * 0.5) / zoom).rotated(-rot)

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents = true

func _process(delta: float) -> void:
	_t += delta
	if not is_mini and is_visible_in_tree():
		if absf(zoom - target_zoom) > 0.002:
			var anchor := _zoom_anchor_screen if _zooming else size * 0.5
			var before := l2w(anchor)
			zoom = lerpf(zoom, target_zoom, clampf(delta * 14.0, 0.0, 1.0))
			center += before - l2w(anchor)
			_clamp_center()
		else:
			_zooming = false
		queue_redraw()

# ---------------------------------------------------------------- dibujo
func _draw() -> void:
	if gps == null:
		return
	if is_mini:
		_draw_mini_circle_base()
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.10, 0.14))
		if gps.map_tex != null:
			var tsz := Vector2(gps.map_tex.get_size()) / gps.map_scale
			draw_set_transform(w2l(gps.map_origin), rot, Vector2(zoom, zoom))
			draw_texture_rect(gps.map_tex, Rect2(Vector2.ZERO, tsz), false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if not is_mini and SettingsMenu.map_grid:
		_draw_grid()
	if not is_mini:
		_draw_labels()
	else:
		_draw_mini_pois()
	_draw_gangs()
	_draw_route()
	_draw_custom_markers()
	_draw_dest()
	_draw_actor()
	if is_mini:
		_draw_compass()
	else:
		_draw_full_status_bar()

func _draw_mini_circle_base() -> void:
	var mid := size * 0.5
	var rad := minf(size.x, size.y) * 0.5 - 1.5
	draw_circle(mid, rad, Color(0.08, 0.10, 0.14))
	if gps.map_tex == null:
		return
	var tex_sz := Vector2(gps.map_tex.get_size())
	var world_sz := tex_sz / gps.map_scale
	if world_sz.x <= 1.0 or world_sz.y <= 1.0:
		return
	const SEGS := 48
	if _unit_circle.size() != SEGS:
		_unit_circle.resize(SEGS)
		for i in SEGS:
			var ang := (float(i) / float(SEGS)) * TAU
			_unit_circle[i] = Vector2(cos(ang), sin(ang))
	if _c_pts.size() != SEGS:
		_c_pts.resize(SEGS)
		_c_uvs.resize(SEGS)
		_c_cols.resize(SEGS)
		for i in SEGS:
			_c_cols[i] = Color.WHITE
	var inv_w := Vector2(1.0 / world_sz.x, 1.0 / world_sz.y)
	for i in SEGS:
		var lp := mid + _unit_circle[i] * rad
		var wp := l2w(lp)
		_c_pts[i] = lp
		_c_uvs[i] = (wp - gps.map_origin) * inv_w
	draw_polygon(_c_pts, _c_cols, _c_uvs, gps.map_tex)

func _on_screen(p: Vector2, m := 40.0) -> bool:
	return p.x > -m and p.y > -m and p.x < size.x + m and p.y < size.y + m

func _text(s: String, pos: Vector2, fs: int, col: Color, center_x := false, bold := false) -> void:
	var f := UITheme.font_bold() if bold else UITheme.font_regular()
	var p := pos
	if center_x:
		p.x -= f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.5
	draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0.02, 0.02, 0.04, 0.92))
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

func _draw_grid() -> void:
	var step_m := 500.0 if zoom >= 0.45 else 1000.0
	var tl := l2w(Vector2.ZERO)
	var br := l2w(size)
	var x0 := floorf(minf(tl.x, br.x) / step_m) * step_m
	var x1 := ceilf(maxf(tl.x, br.x) / step_m) * step_m
	var z0 := floorf(minf(tl.y, br.y) / step_m) * step_m
	var z1 := ceilf(maxf(tl.y, br.y) / step_m) * step_m
	var col := Color(1.0, 1.0, 1.0, 0.07)
	var x := x0
	while x <= x1:
		var sx := w2l(Vector2(x, 0.0)).x
		draw_line(Vector2(sx, 0), Vector2(sx, size.y), col, 1.0)
		x += step_m
	var z := z0
	while z <= z1:
		var sy := w2l(Vector2(0.0, z)).y
		draw_line(Vector2(0, sy), Vector2(size.x, sy), col, 1.0)
		z += step_m

func _poi_glyph(kind: String) -> String:
	match kind:
		"hospital": return "+"
		"pharmacy": return "+"
		"school": return "U"
		"terminal": return "T"
		"police": return "P"
		"restaurant": return "R"
		"shop": return "S"
		"bank": return "$"
		"workshop": return "W"
		"park", "playground": return "★"
		"church", "shrine": return "✝"
		"theater": return "I"
		"pitch", "sports_roof": return "⚽"
		_: return "•"

func _draw_poi_icon(q: Vector2, pl: Dictionary, radius: float) -> void:
	var col: Color = pl["col"]
	var major: bool = bool(pl.get("major", false))
	var r := radius * (1.28 if major else 1.0)
	draw_circle(q, r + 2.0, Color(0.04, 0.04, 0.06, 0.92))
	draw_circle(q, r, col)
	if major:
		draw_arc(q, r + 3.0, 0.0, TAU, 20, UITheme.COL_ACCENT, 1.5, true)
	var g := _poi_glyph(String(pl["kind"]))
	var f := UITheme.font_bold()
	var fs := int(maxf(9.0, r * 1.15))
	var tw := f.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, q + Vector2(-tw * 0.5, fs * 0.36), g, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)

func _draw_mini_pois() -> void:
	var r_lim := size.x * 0.42
	var mid := size * 0.5
	var max_world_sq := pow((r_lim / maxf(zoom, 0.2)), 2.0)
	var drawn := 0
	for pl in gps.mini_pois:
		var p: Vector2 = pl["p"]
		if p.distance_squared_to(center) > max_world_sq:
			continue
		var q := w2l(p)
		if q.distance_to(mid) > r_lim:
			continue
		_draw_poi_icon(q, pl, 5.5)
		drawn += 1
		if drawn >= 10:
			break

func _draw_labels() -> void:
	# 1) Nombres de barrios (zoom bajo y medio)
	if zoom < 1.55:
		var fs := int(clampf(10.0 + zoom * 10.0, 10.0, 20.0))
		var alpha := clampf(1.15 - zoom * 0.45, 0.35, 0.85)
		for b in gps.w.data["barrios"]:
			var q := w2l(Vector2(b["p"][0], b["p"][1]))
			if _on_screen(q, 60.0):
				_text(String(b["name"]).to_upper(), q, fs, Color(0.76, 0.84, 0.96, alpha), true, true)

	# 2) Nombres de calles reales de Pasto (progresivo segun zoom)
	if zoom >= 0.65:
		var f := UITheme.font_regular()
		var fs2 := int(clampf(9.0 + zoom * 2.8, 10.0, 15.0))
		var min_len := 180.0 if zoom < 1.05 else (75.0 if zoom < 1.5 else 25.0)
		for s in gps.streets:
			if float(s["len"]) < min_len:
				continue
			var q := w2l(s["p"])
			if not _on_screen(q, 80.0):
				continue
			var nm := String(s["n"])
			var ang: float = float(s["ang"]) + rot
			draw_set_transform(q, ang, Vector2.ONE)
			var wd := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
			draw_string_outline(f, Vector2(-wd * 0.5, 4), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, 4, Color(0.04, 0.04, 0.07, 0.95))
			draw_string(f, Vector2(-wd * 0.5, 4), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(0.96, 0.95, 0.86))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 3) POIs categorizados con iconos vectoriales (filtrables)
	if zoom >= 0.25:
		for pl in gps.pois:
			var cat: String = String(pl.get("cat", "actividades"))
			if not bool(gps.filters.get(cat, true)):
				continue
			var major: bool = bool(pl.get("major", false))
			if zoom < 0.45 and not major:
				continue
			var q := w2l(pl["p"])
			if not _on_screen(q, 24.0):
				continue
			_draw_poi_icon(q, pl, 7.5 if zoom >= 0.9 else 6.0)
			if major or zoom >= 1.18:
				_text(String(pl["name"]), q + Vector2(0, -14), 11 if not major else 12, Color.WHITE if major else Color(0.92, 0.94, 0.97), true, major)

func _draw_gangs() -> void:
	var gm: GangManager = gps.w.gangs
	if gm == null:
		return
	var r := maxf(18.0 * zoom, 5.0)
	var mid := size * 0.5
	var mini_lim := minf(size.x, size.y) * 0.5 - r - 3.0
	var max_w_sq := pow((mini_lim / maxf(zoom, 0.2)) + 25.0, 2.0)
	for g in gm.gangs:
		var gc: Vector2 = (g as Gang).center2
		if is_mini and gc.distance_squared_to(center) > max_w_sq:
			continue
		var q := w2l(gc)
		if is_mini:
			if q.distance_to(mid) > mini_lim:
				continue
		elif not _on_screen(q, r + 30.0):
			continue
		var c: Color = (g as Gang).color
		draw_circle(q, r, Color(c.r, c.g, c.b, 0.16))
		draw_arc(q, r, 0.0, TAU, 24, Color(c.r, c.g, c.b, 0.72), 1.4 if is_mini else 1.8, true)
		if not is_mini and zoom >= 0.95:
			_text((g as Gang).gang_name, q + Vector2(0, r + 14.0), 11, Color(c.r * 0.5 + 0.5, c.g * 0.5 + 0.5, c.b * 0.5 + 0.5), true)

func _draw_route() -> void:
	if not gps.has_dest or gps.route.size() < 2:
		return
	# En mapa completo dibuja primero las rutas alternativas en azul pizarra suave
	if not is_mini and gps.routes_alt.size() > 1:
		for ri in gps.routes_alt.size():
			if ri == gps.active_route_idx:
				continue
			var rpts: PackedVector2Array = gps.routes_alt[ri]["pts"]
			if rpts.size() < 2:
				continue
			var apts := PackedVector2Array()
			for i in range(0, rpts.size(), 2):
				apts.append(w2l(rpts[i]))
			apts.append(w2l(rpts[rpts.size() - 1]))
			if apts.size() >= 2:
				draw_polyline(apts, Color(0.05, 0.08, 0.14, 0.75), 5.0, true)
				draw_polyline(apts, GPS.ALT_ROUTE_COL, 3.0, true)

	# Ruta activa en Naranja Pastuso con borde oscuro/blanco y flechas direccionales
	var pts := PackedVector2Array()
	pts.append(w2l(actor_pos))
	var last := gps.route.size()
	var mid := size * 0.5
	var r_lim := minf(size.x, size.y) * 0.5 - 6.0
	if is_mini:
		last = mini(gps.route.size(), gps.cur_i + int(160.0 / gps.STEP / maxf(zoom, 0.3)) + 30)
	for i in range(gps.cur_i, last):
		var qp := w2l(gps.route[i])
		if is_mini and qp.distance_to(mid) > r_lim:
			pts.append(mid + (qp - mid).normalized() * r_lim)
			break
		pts.append(qp)
	if pts.size() < 2:
		return
	var wl := 4.8 if is_mini else 6.0
	draw_polyline(pts, Color(0.04, 0.03, 0.03, 0.95), wl + 4.0, true)
	draw_polyline(pts, Color(1.0, 0.95, 0.90, 0.90), wl + 1.4, true)
	draw_polyline(pts, GPS.ROUTE_COL, wl - 0.6, true)

	# Flechas direccionales espaciadas sobre la ruta activa
	var step_px := 48.0 if is_mini else 66.0
	var acc := 20.0
	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		var seg := a.distance_to(b)
		if seg < 1.0:
			continue
		acc += seg
		if acc >= step_px:
			acc = 0.0
			var seg_mid := a.lerp(b, 0.5)
			if _on_screen(seg_mid, 10.0):
				var ang := (b - a).angle()
				draw_set_transform(seg_mid, ang, Vector2.ONE)
				draw_colored_polygon(PackedVector2Array([Vector2(5, 0), Vector2(-3, -3.5), Vector2(-1, 0), Vector2(-3, 3.5)]), Color.WHITE)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_custom_markers() -> void:
	if not bool(gps.filters.get("misiones", true)):
		return
	for mk in gps.custom_markers:
		var q := w2l(mk["p"])
		if not _on_screen(q, 24.0):
			continue
		# Bandera dorada de marcador personalizado
		draw_line(q, q + Vector2(0, -18), Color.WHITE, 2.2)
		draw_colored_polygon(PackedVector2Array([q + Vector2(0, -18), q + Vector2(13, -13), q + Vector2(0, -8)]), UITheme.COL_GOLD)
		draw_circle(q, 3.5, UITheme.COL_GOLD)
		if not is_mini:
			_text("⚑ %s" % String(mk["name"]), q + Vector2(0, -22), 11, UITheme.COL_GOLD, true, true)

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
		if d.length() > r:
			var dir := d.normalized()
			var e := size * 0.5 + dir * r
			draw_set_transform(e, dir.angle() + PI * 0.5, Vector2.ONE)
			draw_colored_polygon(PackedVector2Array([Vector2(0, -10), Vector2(9, 7), Vector2(0, 2.5), Vector2(-9, 7)]), Color.WHITE)
			draw_colored_polygon(PackedVector2Array([Vector2(0, -7.5), Vector2(6.5, 5.5), Vector2(0, 1.8), Vector2(-6.5, 5.5)]), GPS.ROUTE_COL)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			return
		_pin(q, 5.5)
	else:
		_pin(q, 9.0)

func _draw_actor() -> void:
	var q := w2l(actor_pos)
	if not _on_screen(q, 36.0):
		return
	# Onda pulsante alrededor del blip del jugador en el mapa completo
	if not is_mini:
		var p := fmod(_t * 0.9, 1.0)
		draw_arc(q, 10.0 + p * 22.0, 0.0, TAU, 28, Color(UITheme.COL_ACCENT.r, UITheme.COL_ACCENT.g, UITheme.COL_ACCENT.b, (1.0 - p) * 0.75), 2.2, true)
	draw_set_transform(q, rot - actor_yaw, Vector2(0.88, 0.88) if is_mini else Vector2(1.12, 1.12))
	draw_colored_polygon(PackedVector2Array([Vector2(0, -15), Vector2(12, 13), Vector2(0, 7), Vector2(-12, 13)]), Color(0.03, 0.03, 0.05))
	draw_colored_polygon(PackedVector2Array([Vector2(0, -11), Vector2(8.5, 10), Vector2(0, 5.5), Vector2(-8.5, 10)]), UITheme.COL_ACCENT if gps.w.in_veh() else Color.WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_compass() -> void:
	var r := size.x * 0.5 - 13.0
	var mid := size * 0.5
	var dirs := [
		["N", Vector2(0, -1), UITheme.COL_ACCENT, true],
		["E", Vector2(1, 0), Color(0.85, 0.87, 0.92, 0.75), false],
		["S", Vector2(0, 1), Color(0.85, 0.87, 0.92, 0.75), false],
		["O", Vector2(-1, 0), Color(0.85, 0.87, 0.92, 0.75), false],
	]
	for d in dirs:
		var q := mid + (d[1] as Vector2).rotated(rot) * r
		var is_n: bool = d[3]
		draw_circle(q, 9.0 if is_n else 6.5, Color(0.05, 0.06, 0.08, 0.90))
		if is_n:
			draw_arc(q, 9.0, 0.0, TAU, 16, UITheme.COL_ACCENT, 1.4, true)
		_text(String(d[0]), q + Vector2(0, 4.5 if is_n else 3.5), 11 if is_n else 9, d[2], true, is_n)

func _draw_full_status_bar() -> void:
	var sb := UITheme.panel_box(Color(0.055, 0.062, 0.078, 0.92), Color(1, 1, 1, 0.14), 10, 1, 8)
	var bar_rc := Rect2(14, size.y - 44, size.x - 28, 34)
	draw_style_box(sb, bar_rc)

	var wp := hover_world if hover_on else center
	var br := gps.barrio_at(wp)
	var dist_c := actor_pos.distance_to(wp)
	var left_txt := "BARRIO: %s   ·   X %+.0f m  Z %+.0f m   ·   Dist: %s   ·   Zoom: %.2fx" % [
		br.to_upper(), wp.x, wp.y, GPS.fmt_dist(dist_c), zoom
	]
	_text(left_txt, Vector2(28, size.y - 22), 12, UITheme.COL_TEXT, false, true)

	var right_txt := "Clic: ruta  ·  Shift+Clic: marcador  ·  Rueda: zoom  ·  Espacio: centrar  ·  M/ESC: cerrar"
	var f := UITheme.font_regular()
	var rw := f.get_string_size(right_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	_text(right_txt, Vector2(size.x - rw - 28, size.y - 22), 11, UITheme.COL_TEXT_SEC)

	# Tooltip flotante limpio bajo el cursor
	if hover_on and hover_label != "":
		var m := get_local_mouse_position()
		var txt := "%s  (%s)" % [hover_label, GPS.fmt_dist(actor_pos.distance_to(hover_world))]
		var wd := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var rc := Rect2(m + Vector2(16, 12), Vector2(wd + 22, 28))
		if rc.end.x > size.x - 16:
			rc.position.x = m.x - rc.size.x - 10
		if rc.end.y > size.y - 50:
			rc.position.y = m.y - rc.size.y - 10
		draw_style_box(sb, rc)
		_text(txt, rc.position + Vector2(11, 19), 13, Color.WHITE)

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
			_zoom_anchor_screen = mb.position
			_zooming = true
			target_zoom = clampf(target_zoom * (1.22 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.22), 0.22, 3.0)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_down = true
				_dragged = false
				_press = mb.position
			else:
				if _down and not _dragged:
					if mb.shift_pressed:
						var wp := l2w(mb.position)
						gps.add_custom_marker(wp, gps.describe(wp))
					else:
						_click(mb.position)
				_down = false
				_dragged = false
		elif mb.button_index == MOUSE_BUTTON_MIDDLE and mb.pressed:
			var wp := l2w(mb.position)
			gps.add_custom_marker(wp, gps.describe(wp))
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			var wp := l2w(mb.position)
			if not gps.remove_nearest_marker(wp, 32.0 / maxf(zoom, 0.3)):
				gps.clear_dest()
	accept_event()

func _clamp_center() -> void:
	var o := gps.map_origin
	center = center.clamp(o, o + gps.map_size_m)

func _nearest_poi(q: Vector2, max_px: float) -> Dictionary:
	var best := {}
	var bd := max_px
	for pl in gps.pois:
		var cat: String = String(pl.get("cat", "actividades"))
		if not bool(gps.filters.get(cat, true)):
			continue
		var d := w2l(pl["p"]).distance_to(q)
		if d < bd:
			bd = d
			best = pl
	return best

func _update_hover(q: Vector2) -> void:
	hover_on = true
	var pl := _nearest_poi(q, 16.0)
	if not pl.is_empty():
		hover_world = pl["p"]
		hover_label = "%s · %s" % [pl["name"], pl["kind_es"]]
		gps.show_poi_preview(pl)
		return
	gps.hide_poi_preview()
	hover_world = l2w(q)
	hover_label = gps.describe(hover_world)

func _click(q: Vector2) -> void:
	var pl := _nearest_poi(q, 16.0)
	if not pl.is_empty():
		gps.set_dest(pl["p"], String(pl["name"]))
		gps.show_poi_preview(pl)
	else:
		var wp := l2w(q)
		gps.set_dest(wp, gps.describe(wp))
