class_name WantedHud
extends Control
## Estrellas de busqueda (arriba a la derecha, bajo el dinero), barra de arresto y vida del vehiculo.

var w: Node
var _t := 0.0
var _hp_shown := 100.0

func setup(world: Node) -> void:
	w = world
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	_t += delta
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
		var r2 := (r if i % 2 == 0 else r * 0.45) + 2.5
		big.append(c + Vector2(cos(a2), sin(a2)) * r2)
	draw_colored_polygon(big, outline)
	draw_colored_polygon(pts, col)

func _draw() -> void:
	if w == null or w.wanted == null or w.player == null:
		return
	var wn: Wanted = w.wanted
	var x0 := size.x - 36.0
	var y0 := 196.0
	var blink := int(_t * 3.0) % 2 == 0
	for i in 5:
		var c := Vector2(x0 - (4 - i) * 36.0, y0)
		var on := i < wn.level
		var col := Color(0.12, 0.12, 0.14, 0.55)
		if on:
			if wn.seen:
				col = Color(1.0, 1.0, 1.0)
				if int(_t * 5.0) % 2 == 0 and wn.arrest <= 0.0:
					col = Color(0.85, 0.9, 1.0)
			else:
				col = Color(1.0, 1.0, 1.0) if blink else Color(0.45, 0.5, 0.6, 0.55)
		_star(c, 15.0, col, Color(0, 0, 0, 0.85))
	if wn.arrest > 0.02:
		var bw := 180.0
		var r := Rect2(size.x - 36.0 - bw + 12.0, y0 + 28.0, bw, 9.0)
		draw_rect(r.grow(2.0), Color(0, 0, 0, 0.8))
		draw_rect(Rect2(r.position, Vector2(bw * clampf(wn.arrest, 0.0, 1.0), r.size.y)), Color(1.0, 0.55, 0.1))
		draw_string(ThemeDB.fallback_font, Vector2(r.position.x, r.position.y + 28.0), "TE ESTÁN DETENIENDO", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.8, 0.5))
	# vida del vehiculo
	if w.in_car:
		var f: float = w.car.damage.fraction()
		_hp_shown = move_toward(_hp_shown, f, 1.2 * get_process_delta_time())
		var bw2 := 230.0
		var r2 := Rect2(size.x - 30.0 - bw2, size.y - 52.0, bw2, 7.0)
		draw_rect(r2.grow(2.0), Color(0, 0, 0, 0.8))
		draw_rect(Rect2(r2.position, Vector2(bw2 * _hp_shown, r2.size.y)), Color(0.85, 0.85, 0.8, 0.9))
		var col2 := Color(0.36, 0.64, 0.34)
		if f < 0.3:
			col2 = Color(0.85, 0.15, 0.12).lerp(Color(1.0, 0.5, 0.3), 0.5 + 0.5 * sin(_t * 9.0))
		elif f < 0.6:
			col2 = Color(0.9, 0.7, 0.2)
		draw_rect(Rect2(r2.position, Vector2(bw2 * f, r2.size.y)), col2)
		if f < 0.25:
			draw_string(ThemeDB.fallback_font, Vector2(r2.position.x, r2.position.y - 6.0), "¡EL VEHÍCULO VA A EXPLOTAR!" if w.car.damage.health < 14.0 else "Vehículo muy dañado", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.55, 0.45))
