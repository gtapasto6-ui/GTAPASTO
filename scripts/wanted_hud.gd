class_name WantedHud
extends Control
## GTA PASTO — Fase 13 (Bloque P3.2): Estrellas de busqueda animadas, barra de arresto
## e indicador de integridad del vehiculo con estetica unificada.

var w: Node
var _t := 0.0
var _hp_shown := 100.0

func setup(world: Node) -> void:
	w = world
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

var _idle_t := 0.0

func _process(delta: float) -> void:
	_t += delta
	if w != null and ((w.wanted != null and w.wanted.level > 0) or w.in_car):
		queue_redraw()
		return
	_idle_t -= delta
	if _idle_t <= 0.0:
		_idle_t = 0.5
		queue_redraw()

func _star(c: Vector2, r: float, col: Color, outline: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + i * PI / 5.0
		var rr := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	var big := PackedVector2Array()
	for i in 10:
		var a2 := -PI / 2.0 + i * PI / 5.0
		var r2 := (r if i % 2 == 0 else r * 0.45) + 2.0
		big.append(c + Vector2(cos(a2), sin(a2)) * r2)
	draw_colored_polygon(big, outline)
	draw_colored_polygon(pts, col)

func _draw() -> void:
	if w == null or w.wanted == null or w.player == null:
		return
	var wn: Wanted = w.wanted
	var x0 := size.x - 36.0
	var y0 := 134.0
	var blink := int(_t * 3.0) % 2 == 0
	var fnt := UITheme.font_bold()

	for i in 5:
		var c := Vector2(x0 - (4 - i) * 28.0, y0)
		var on := i < wn.level
		var col := Color(0.14, 0.15, 0.18, 0.45)
		var r := 11.5
		if on:
			r = 12.0 + 1.0 * sin(_t * 6.0 + float(i))
			if wn.seen:
				col = Color(0.95, 0.25, 0.22) if (int(_t * 6.0) % 2 == 0) else Color(0.28, 0.58, 1.0)
			else:
				col = Color(1.0, 1.0, 1.0) if blink else Color(0.45, 0.50, 0.60, 0.55)
		_star(c, r, col, Color(0.02, 0.02, 0.03, 0.85))

	if wn.arrest > 0.02:
		var bw := 168.0
		var r := Rect2(size.x - 24.0 - bw, y0 + 22.0, bw, 7.0)
		draw_rect(r.grow(2.0), Color(0.04, 0.04, 0.06, 0.85))
		draw_rect(Rect2(r.position, Vector2(bw * clampf(wn.arrest, 0.0, 1.0), r.size.y)), UITheme.COL_ACCENT)
		draw_string(fnt, Vector2(r.position.x, r.position.y + 22.0), "DETENCIÓN EN CURSO", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UITheme.COL_GOLD)

	# Integridad del vehiculo (sobre el velocimetro abajo a la derecha)
	if w.in_car:
		var f: float = w.car.damage.fraction()
		_hp_shown = move_toward(_hp_shown, f, 1.2 * get_process_delta_time())
		var bw2 := 168.0
		var r2 := Rect2(size.x - 24.0 - bw2, size.y - 84.0, bw2, 6.0)
		draw_rect(r2.grow(2.0), Color(0.05, 0.06, 0.08, 0.88))
		draw_rect(Rect2(r2.position, Vector2(bw2 * _hp_shown, r2.size.y)), Color(0.88, 0.88, 0.84, 0.85))
		var col2 := UITheme.COL_SUCCESS
		if f < 0.3:
			col2 = UITheme.COL_DANGER.lerp(Color(1.0, 0.55, 0.35), 0.5 + 0.5 * sin(_t * 9.0))
		elif f < 0.6:
			col2 = UITheme.COL_GOLD
		draw_rect(Rect2(r2.position, Vector2(bw2 * f, r2.size.y)), col2)
		if f < 0.25:
			var warn_txt := "¡VEHÍCULO CRÍTICO!" if w.car.damage.health < 14.0 else "Vehículo dañado"
			draw_string(fnt, Vector2(r2.position.x, r2.position.y - 6.0), warn_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 0.52, 0.42))
