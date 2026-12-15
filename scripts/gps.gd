class_name GPS
extends Node
## Mapa tipo GTA: mapa completo (M), destino marcado con clic, ruta por las calles reales,
## distancia/tiempo, giros, baliza y linea guia en 3D, y datos para el minimapa.

const STEP := 4.0                              # separacion (m) entre muestras de la ruta
const ROUTE_COL := Color(1.0, 0.25, 0.9)
const SPEED_CAR := 9.0                         # m/s para estimar el tiempo
const SPEED_FOOT := 2.4

const KIND_ES := {"school": "Colegio", "church": "Iglesia", "shrine": "Santuario", "hospital": "Hospital",
	"police": "Policia", "park": "Parque", "pitch": "Cancha", "playground": "Parque infantil",
	"community": "Salon comunal", "restaurant": "Restaurante", "pharmacy": "Drogueria", "library": "Biblioteca",
	"prison": "Carcel", "cross": "Cruz", "music_school": "Escuela de musica", "sports_roof": "Polideportivo",
	"cemetery": "Cementerio", "water": "Agua", "pool": "Piscina"}
const KIND_COL := {"school": Color(0.30, 0.55, 1.0), "church": Color(0.75, 0.55, 1.0), "shrine": Color(0.75, 0.55, 1.0),
	"cross": Color(0.75, 0.55, 1.0), "cemetery": Color(0.6, 0.6, 0.7), "hospital": Color(1.0, 0.3, 0.3),
	"pharmacy": Color(1.0, 0.45, 0.45), "police": Color(0.2, 0.4, 0.9), "prison": Color(0.5, 0.5, 0.5),
	"park": Color(0.3, 0.8, 0.4), "playground": Color(0.3, 0.8, 0.4), "pitch": Color(0.55, 0.85, 0.3),
	"sports_roof": Color(0.55, 0.85, 0.3), "pool": Color(0.3, 0.8, 0.9), "restaurant": Color(1.0, 0.65, 0.2),
	"library": Color(0.95, 0.8, 0.3), "community": Color(0.95, 0.8, 0.3), "music_school": Color(0.95, 0.8, 0.3)}

var w: Node
var map_tex: ImageTexture
var map_origin := Vector2.ZERO
var map_size_m := Vector2.ZERO
var map_scale := 1.25

var pois: Array = []          # {name, kind, kind_es, p, col}
var streets: Array = []       # {n, p, ang, len}

var has_dest := false
var dest := Vector2.ZERO
var dest_name := ""
var route := PackedVector2Array()
var route_ok := false
var cur_i := 0
var remaining := 0.0
var turn_dist := -1.0         # metros hasta el proximo giro (-1 = no hay)
var turn_angle := 0.0         # radianes (+ derecha, - izquierda)
var _turn_idx := -1           # indice (en route) del giro detectado; se conserva hasta pasarlo
var _last_turn := -100
var guide3d := true

var _g: Dictionary = {}
var _mode_car := false
var _cd := 0.0
var _turn_cd := 0.0
var _rib_cd := 0.0
var _screen: CanvasLayer
var _full: MapView
var _overlay: GpsOverlay
var _beacon: Node3D
var _beam_mat: StandardMaterial3D
var _diamond: MeshInstance3D
var _ribbon: MeshInstance3D
var _t := 0.0

# ---------------------------------------------------------------- arranque
func setup(world: Node) -> void:
	w = world
	process_mode = Node.PROCESS_MODE_ALWAYS
	_collect_labels()
	await _bake_map()
	_build_ui()
	_build_3d()

func _v2(a) -> Vector2:
	return Vector2(a[0], a[1])

func _collect_labels() -> void:
	for p in w.data["places"]:
		if String(p["name"]) == "":
			continue
		var c := Vector2.ZERO
		for q in p["pts"]:
			c += _v2(q)
		c /= float(p["pts"].size())
		var k := String(p["kind"])
		pois.append({"name": p["name"], "kind": k, "kind_es": KIND_ES.get(k, "Lugar"), "p": c,
			"col": KIND_COL.get(k, Color(0.9, 0.9, 0.9))})
	for r in w.data["roads"]:
		var nm := String(r["name"])
		var pts: Array = r["pts"]
		if nm == "" or pts.size() < 2:
			continue
		var l := 0.0
		for i in range(pts.size() - 1):
			l += _v2(pts[i]).distance_to(_v2(pts[i + 1]))
		if l < 25.0:
			continue
		var m: int = pts.size() / 2
		var a := _v2(pts[maxi(m - 1, 0)])
		var b := _v2(pts[mini(m + 1, pts.size() - 1)])
		var ang := (b - a).angle()
		if ang > PI * 0.5 or ang < -PI * 0.5:
			ang += PI
		streets.append({"n": nm, "p": _v2(pts[m]), "ang": ang, "len": l})

func _bake_map() -> void:
	var t: Dictionary = w.data["terrain"]
	map_origin = Vector2(float(t["x0"]), float(t["z0"]))
	map_size_m = Vector2((int(t["nx"]) - 1) * float(t["cell"]), (int(t["nz"]) - 1) * float(t["cell"]))
	map_scale = minf(1.25, 2048.0 / maxf(maxf(map_size_m.x, map_size_m.y), 1.0))
	if DisplayServer.get_name() == "headless":
		return
	var vp := SubViewport.new()
	vp.size = Vector2i(ceili(map_size_m.x * map_scale), ceili(map_size_m.y * map_scale))
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var baker := MapBaker.new()
	baker.data = w.data
	baker.origin = map_origin
	baker.sc = map_scale
	vp.add_child(baker)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		push_warning("GPS: no se pudo dibujar el mapa; se usa fondo liso")
		return
	img.convert(Image.FORMAT_RGB8)
	img.generate_mipmaps()
	map_tex = ImageTexture.create_from_image(img)

func _build_ui() -> void:
	_screen = CanvasLayer.new()
	_screen.layer = 20
	_screen.visible = false
	add_child(_screen)
	_full = MapView.new()
	_full.gps = self
	_full.is_mini = false
	_full.set_anchors_preset(Control.PRESET_FULL_RECT)
	_full.mouse_filter = Control.MOUSE_FILTER_STOP
	_screen.add_child(_full)
	var ol := CanvasLayer.new()
	ol.layer = 3
	add_child(ol)
	_overlay = GpsOverlay.new()
	_overlay.gps = self
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ol.add_child(_overlay)

func _build_3d() -> void:
	_beacon = Node3D.new()
	_beacon.visible = false
	w.add_child(_beacon)
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam_mat.albedo_color = Color(1.0, 0.25, 0.9, 0.3)
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.7
	cm.bottom_radius = 0.7
	cm.height = 500.0
	cm.radial_segments = 14
	cm.rings = 1
	beam.mesh = cm
	beam.position.y = 250.0
	beam.material_override = _beam_mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon.add_child(beam)
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 4.5
	dm.bottom_radius = 4.5
	dm.height = 0.1
	dm.radial_segments = 24
	disc.mesh = dm
	disc.position.y = 0.25
	disc.material_override = _beam_mat
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon.add_child(disc)
	_diamond = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 4
	sm.rings = 2
	_diamond.mesh = sm
	_diamond.scale = Vector3(0.9, 1.5, 0.9)
	_diamond.position.y = 4.0
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.albedo_color = Color(1.0, 0.3, 0.92)
	_diamond.material_override = dmat
	_diamond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon.add_child(_diamond)
	_ribbon = MeshInstance3D.new()
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.vertex_color_use_as_albedo = true
	rm.cull_mode = BaseMaterial3D.CULL_DISABLED
	rm.render_priority = 5
	_ribbon.material_override = rm
	_ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.add_child(_ribbon)

# ---------------------------------------------------------------- consultas
func is_map_open() -> bool:
	return _screen != null and _screen.visible

func actor_pos() -> Vector2:
	var t: Node3D = w.actor()
	return Vector2(t.global_position.x, t.global_position.z)

static func fmt_dist(d: float) -> String:
	if d >= 1000.0:
		return "%.1f km" % (d / 1000.0)
	if d >= 100.0:
		return "%d m" % (int(d / 10.0) * 10)
	return "%d m" % int(d)

func eta_text() -> String:
	var d := remaining if route_ok else actor_pos().distance_to(dest)
	var sp := SPEED_CAR if w.in_veh() else SPEED_FOOT
	var mins := int(ceil(d / sp / 60.0))
	return "%d min %s" % [maxi(mins, 1), "en carro" if w.in_car else "a pie"]

## Nombre legible de un punto del mapa: lugar, calle o barrio mas cercano.
func describe(p: Vector2) -> String:
	var best := 18.0
	var nm := ""
	for s in w.city.segments:
		if String(s[2]) == "":
			continue
		var c: Vector2 = Geometry2D.get_closest_point_to_segment(p, s[0], s[1])
		var d := p.distance_to(c)
		if d < best:
			best = d
			nm = String(s[2])
	if nm != "":
		return nm
	var bn := ""
	var bd := 450.0
	for b in w.data["barrios"]:
		var d := p.distance_to(_v2(b["p"]))
		if d < bd:
			bd = d
			bn = String(b["name"])
	return "Punto marcado - %s" % bn if bn != "" else "Punto marcado"

# ---------------------------------------------------------------- destino
func set_dest(p: Vector2, nm: String) -> void:
	dest = p
	dest_name = nm if nm != "" else "Punto marcado"
	has_dest = true
	_compute_route()
	_place_beacon()
	w._show_toast("Destino: %s  (%s)" % [dest_name, fmt_dist(remaining if route_ok else actor_pos().distance_to(dest))])

func clear_dest() -> void:
	if not has_dest:
		return
	has_dest = false
	route = PackedVector2Array()
	route_ok = false
	if _beacon != null:
		_beacon.visible = false
	if _ribbon != null:
		_ribbon.mesh = null
	w._show_toast("Destino quitado")

func _place_beacon() -> void:
	_beacon.visible = true
	_beacon.position = Vector3(dest.x, Ground.h(dest.x, dest.y), dest.y)

# ---------------------------------------------------------------- rutas (A* sobre el grafo de calles)
func _graph(kind: String) -> Dictionary:
	if _g.has(kind):
		return _g[kind]
	var net: RoadNet = w.net_veh if kind == "veh" else w.net_walk
	var a := AStar2D.new()
	var ids := {}
	var keys: Array = net.nodes.keys()
	a.reserve_space(keys.size())
	for i in keys.size():
		ids[keys[i]] = i
		a.add_point(i, net.pos(keys[i]))
	for i in keys.size():
		for nb in net.nodes[keys[i]]["n"]:
			var j: int = ids[nb]
			if i < j:
				a.connect_points(i, j, true)
	var g := {"a": a, "n": keys.size()}
	_g[kind] = g
	return g

func _nearest_ids(a: AStar2D, n: int, p: Vector2, k: int) -> Array:
	var best: Array = []          # [dist, id] ordenado
	for id in range(n):
		var d := p.distance_squared_to(a.get_point_position(id))
		if best.size() < k or d < best[best.size() - 1][0]:
			best.append([d, id])
			best.sort_custom(func(x, y): return x[0] < y[0])
			if best.size() > k:
				best.pop_back()
	return best

func _compute_route() -> void:
	route = PackedVector2Array()
	route_ok = false
	cur_i = 0
	turn_dist = -1.0
	_turn_idx = -1
	_last_turn = -100
	if not has_dest:
		return
	_mode_car = w.in_car
	var start := actor_pos()
	var g := _graph("veh" if _mode_car else "walk")
	var a: AStar2D = g["a"]
	var n: int = g["n"]
	if n == 0:
		_set_straight(start)
		return
	var ss := _nearest_ids(a, n, start, 2)
	var ee := _nearest_ids(a, n, dest, 4)
	var best_cost := INF
	var best_path := PackedVector2Array()
	for s in ss:
		for e in ee:
			var path := a.get_point_path(s[1], e[1])
			if path.is_empty():
				continue
			var cost := sqrt(s[0]) + sqrt(e[0])
			for i in range(path.size() - 1):
				cost += path[i].distance_to(path[i + 1])
			if cost < best_cost:
				best_cost = cost
				best_path = path
	if best_path.is_empty():
		_set_straight(start)
		return
	var raw := PackedVector2Array([start])
	raw.append_array(best_path)
	raw.append(dest)
	route = _resample(raw)
	route_ok = true
	_update_progress(start)

func _set_straight(start: Vector2) -> void:
	route = _resample(PackedVector2Array([start, dest]))
	route_ok = false
	_update_progress(start)

func _resample(raw: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array([raw[0]])
	var carry := 0.0
	for i in range(1, raw.size()):
		var a := raw[i - 1]
		var b := raw[i]
		var seg := a.distance_to(b)
		if seg < 0.001:
			continue
		var t := STEP - carry
		while t <= seg:
			out.append(a.lerp(b, t / seg))
			t += STEP
		carry = seg - (t - STEP)
	if out[out.size() - 1].distance_to(raw[raw.size() - 1]) > 0.5:
		out.append(raw[raw.size() - 1])
	return out

# ---------------------------------------------------------------- avance por la ruta
func _update_progress(p: Vector2) -> float:
	if route.size() < 2:
		remaining = p.distance_to(dest)
		return 0.0
	var best_i := cur_i
	var bd := INF
	for i in range(maxi(cur_i - 2, 0), mini(cur_i + 30, route.size() - 1) + 1):
		var d := p.distance_squared_to(route[i])
		if d < bd:
			bd = d
			best_i = i
	cur_i = best_i
	remaining = float(route.size() - 1 - cur_i) * STEP + p.distance_to(route[cur_i])
	return sqrt(bd)

func _update_turn() -> void:
	if not route_ok or route.size() < 8:
		_turn_idx = -1
		turn_dist = -1.0
		return
	# el giro ya detectado se conserva hasta pasarlo (asi el aviso no parpadea)
	if _turn_idx >= 0 and _turn_idx <= cur_i:
		_last_turn = _turn_idx
		_turn_idx = -1
	if _turn_idx < 0:
		var last := route.size() - 4
		for j in range(maxi(cur_i + 3, _last_turn + 6), mini(cur_i + 90, last)):
			var a := route[j] - route[j - 3]
			var b := route[j + 3] - route[j]
			if a.length() < 0.5 or b.length() < 0.5:
				continue
			var da := a.angle_to(b)
			if absf(da) > 0.62:
				_turn_idx = j
				var c := route[mini(j + 6, route.size() - 1)] - route[j]
				turn_angle = a.angle_to(c) if c.length() > 0.5 else da
				break
	turn_dist = float(_turn_idx - cur_i) * STEP if _turn_idx >= 0 else -1.0

# ---------------------------------------------------------------- bucle
func _process(delta: float) -> void:
	if w == null or not w.listo:
		return
	_t += delta
	if _beacon != null and _beacon.visible:
		_diamond.rotation.y = _t * 1.6
		_diamond.position.y = 4.0 + sin(_t * 2.2) * 0.4
		_beam_mat.albedo_color.a = 0.26 + 0.1 * sin(_t * 3.0)
	if is_map_open():
		_full.actor_pos = actor_pos()
		_full.actor_yaw = w.actor().rotation.y
		return
	if _overlay != null:
		_overlay.queue_redraw()
	if not has_dest:
		return
	var p := actor_pos()
	if w.in_car != _mode_car:
		_compute_route()
	var off := _update_progress(p)
	_cd -= delta
	if off > 30.0 and _cd <= 0.0:
		_cd = 2.0
		_compute_route()
	_turn_cd -= delta
	if _turn_cd <= 0.0:
		_turn_cd = 0.2
		_update_turn()
	elif _turn_idx >= 0:
		turn_dist = maxf(float(_turn_idx - cur_i) * STEP, 0.0)
	if p.distance_to(dest) < (14.0 if w.in_car else 6.0):
		w._show_toast("Has llegado: %s" % dest_name)
		has_dest = false
		route = PackedVector2Array()
		_beacon.visible = false
		_ribbon.mesh = null
		return
	_rib_cd -= delta
	if _rib_cd <= 0.0:
		_rib_cd = 0.25
		_update_ribbon()

func _update_ribbon() -> void:
	if not guide3d or route.size() < 2:
		_ribbon.mesh = null
		return
	var i0 := cur_i
	var i1 := mini(cur_i + 60, route.size() - 1)
	if i1 - i0 < 1:
		_ribbon.mesh = null
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pl := Vector3.ZERO
	var pr := Vector3.ZERO
	var pc := Color()
	var have := false
	for i in range(i0, i1 + 1):
		var dir := route[mini(i + 1, route.size() - 1)] - route[maxi(i - 1, 0)]
		if dir.length() < 0.01:
			continue
		var nrm := Vector2(-dir.y, dir.x).normalized() * 0.9
		var c := route[i]
		var y := Ground.h(c.x, c.y) + 0.4
		var fade := 1.0 - float(i - i0) / float(i1 - i0 + 1)
		var col := Color(1.0, 0.3, 0.92, 0.75 * clampf(fade * 1.4, 0.0, 1.0))
		var l := Vector3(c.x + nrm.x, y, c.y + nrm.y)
		var r := Vector3(c.x - nrm.x, y, c.y - nrm.y)
		if have:
			st.set_color(pc); st.add_vertex(pl)
			st.set_color(pc); st.add_vertex(pr)
			st.set_color(col); st.add_vertex(l)
			st.set_color(pc); st.add_vertex(pr)
			st.set_color(col); st.add_vertex(r)
			st.set_color(col); st.add_vertex(l)
		pl = l
		pr = r
		pc = col
		have = true
	_ribbon.mesh = st.commit()

# ---------------------------------------------------------------- entrada
func _unhandled_input(event: InputEvent) -> void:
	if w == null or not w.listo:
		return
	if w.pause_menu != null and w.pause_menu.is_open:
		return
	if w.interiors != null and w.interiors._menu_open:
		return
	if event.is_action_pressed("map"):
		_toggle_map()
		get_viewport().set_input_as_handled()
	elif is_map_open() and event is InputEventKey and event.pressed:
		var k := (event as InputEventKey).physical_keycode
		if k == KEY_ESCAPE:
			_toggle_map()
		elif k == KEY_SPACE:
			_full.center = actor_pos()
		elif k == KEY_X:
			clear_dest()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("clear_dest"):
		clear_dest()
	elif event.is_action_pressed("guide3d"):
		guide3d = not guide3d
		if not guide3d:
			_ribbon.mesh = null
		w._show_toast("Guia 3D en la calle: %s" % ("si" if guide3d else "no"))

func _toggle_map() -> void:
	if is_map_open():
		_screen.visible = false
		get_tree().paused = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		_full.actor_pos = actor_pos()
		_full.actor_yaw = w.actor().rotation.y
		_full.center = _full.actor_pos
		_full.zoom = 0.55
		_full.rot = 0.0
		_full.hover_on = false
		_screen.visible = true
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
