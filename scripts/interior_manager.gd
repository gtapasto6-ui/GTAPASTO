class_name InteriorManager
extends Node3D
## Sistema escalable de interiores accesibles para GTA PASTO.
## Registra portales en establecimientos reales de Pasto (Hospital Civil, drogueria, restaurante,
## tienda de barrio, corresponsal bancario, taller) e instancia el interior 3D bajo demanda en una
## camara aislada para no consumir memoria ni draw calls cuando el jugador esta en la calle.

signal entered_interior(portal: Dictionary)
signal exited_interior(portal: Dictionary)

const INTERIOR_ORIGIN := Vector3(0.0, -180.0, 0.0)
const ENTER_DIST := 3.2
const MARKER_SHOW_DIST := 48.0

const KIND_LABELS := {
	"tienda": "Tienda de Barrio",
	"restaurant": "Restaurante Típico",
	"pharmacy": "Droguería",
	"hospital": "Hospital Civil (Recepción)",
	"bank": "Corresponsal Bancario",
	"workshop": "Taller Mecánico",
}

const KIND_COLORS := {
	"tienda": Color(0.95, 0.72, 0.18),
	"restaurant": Color(0.92, 0.36, 0.20),
	"pharmacy": Color(0.20, 0.82, 0.55),
	"hospital": Color(0.95, 0.25, 0.25),
	"bank": Color(0.25, 0.62, 0.96),
	"workshop": Color(0.88, 0.54, 0.16),
}

var w: Node
var portals: Array = []          # [{id, name, kind, barrio, pos: Vector2, sector: Vector2i, marker: MeshInstance3D}]
var portals_by_sector: Dictionary = {}  # Vector2i -> Array[Dictionary]
var in_interior := false
var active_portal: Dictionary = {}
var return_pos := Vector3.ZERO
var return_yaw := 0.0
var _room: Node3D
var _exit_pos := Vector3.ZERO
var _counter_pos := Vector3.ZERO
var _menu_layer: CanvasLayer
var _menu_panel: PanelContainer
var _menu_title: Label
var _menu_dialogue: Label
var _menu_vbox: VBoxContainer
var _menu_open := false
var _vis_t := 0.0

var _walk_grid: Dictionary = {}   # Vector2i (120m cell) -> Array[Vector2]

func setup(world: Node) -> void:
	w = world
	_index_walk_nodes()
	_build_portals()
	_build_service_menu()

func _index_walk_nodes() -> void:
	_walk_grid.clear()
	for k in w.net_walk.nodes:
		var q: Vector2 = w.net_walk.pos(k)
		var ck := Vector2i(floori(q.x / 120.0), floori(q.y / 120.0))
		if not _walk_grid.has(ck):
			_walk_grid[ck] = []
		(_walk_grid[ck] as Array).append(q)

func _nearest_street_pos(target: Vector2, min_dist := 6.0) -> Vector2:
	var ck := Vector2i(floori(target.x / 120.0), floori(target.y / 120.0))
	var best := target
	var bd := 1e18
	for dx in range(-2, 3):
		for dy in range(-2, 3):
			var cell := Vector2i(ck.x + dx, ck.y + dy)
			if not _walk_grid.has(cell):
				continue
			for q in _walk_grid[cell]:
				var d := (q as Vector2).distance_squared_to(target)
				if d < bd and d >= min_dist * min_dist:
					bd = d
					best = q
	return best

func _add_portal(id: String, pname: String, kind: String, pos2: Vector2) -> void:
	for ex in portals:
		if (ex["pos"] as Vector2).distance_to(pos2) < 18.0:
			return
	var barrio: String = w.sectors.nearest_barrio(pos2) if w.sectors != null else "Pasto"
	var col: Color = KIND_COLORS.get(kind, Color(1, 0.85, 0.3))
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.85
	cyl.bottom_radius = 0.85
	cyl.height = 2.4
	cyl.cap_top = false
	cyl.cap_bottom = false
	mi.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(col.r, col.g, col.b, 0.34)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(pos2.x, Ground.h(pos2.x, pos2.y) + 1.2, pos2.y)
	mi.visible = false
	add_child(mi)
	var sec := SectorManager.world_to_sector(pos2)
	var pr := {
		"id": id,
		"name": pname,
		"kind": kind,
		"barrio": barrio,
		"pos": pos2,
		"sector": sec,
		"marker": mi,
	}
	portals.append(pr)
	if not portals_by_sector.has(sec):
		portals_by_sector[sec] = []
	(portals_by_sector[sec] as Array).append(pr)

func _build_portals() -> void:
	# 1) Portales basados en lugares reales de data/map.json
	var idx := 0
	for pl in w.data.get("places", []):
		var k := String(pl.get("kind", ""))
		if k not in ["hospital", "pharmacy", "restaurant", "community"]:
			continue
		var pts: Array = pl.get("pts", [])
		if pts.is_empty():
			continue
		var c := Vector2.ZERO
		for q in pts:
			c += Vector2(float(q[0]), float(q[1]))
		c /= float(pts.size())
		var sp := _nearest_street_pos(c, 8.0)
		var mapped_kind := k
		var pname := String(pl.get("name", ""))
		if k == "community":
			mapped_kind = "bank" if idx % 2 == 0 else "tienda"
			if pname == "":
				pname = "Corresponsal del Barrio" if mapped_kind == "bank" else "Tienda Comunitaria"
		elif pname == "":
			pname = KIND_LABELS.get(mapped_kind, "Establecimiento")
		_add_portal("place_%d" % idx, pname, mapped_kind, sp)
		idx += 1

	# 2) Portales garantizados cerca del inicio (Nueva Aranda) para experiencia inmediata
	var base := Vector2(w.player.global_position.x, w.player.global_position.z)
	var extra_specs := [
		["tienda_aranda", "Tienda Don Hernando", "tienda", base + Vector2(18.0, 12.0)],
		["rest_cuy", "Asadero El Galeras", "restaurant", base + Vector2(-28.0, 20.0)],
		["bank_aranda", "Corresponsal Bancario Nariño", "bank", base + Vector2(36.0, -24.0)],
		["taller_aranda", "Taller Mecánico El Volcán", "workshop", base + Vector2(-42.0, -30.0)],
	]
	for spec in extra_specs:
		var sp := _nearest_street_pos(spec[3] as Vector2, 4.0)
		_add_portal(String(spec[0]), String(spec[1]), String(spec[2]), sp)

func nearest_portal(pos3: Vector3, max_d: float = ENTER_DIST) -> Dictionary:
	if in_interior:
		return {}
	var p2 := Vector2(pos3.x, pos3.z)
	var best: Dictionary = {}
	var bd := max_d
	for pr in portals:
		var d := p2.distance_to(pr["pos"] as Vector2)
		if d < bd:
			bd = d
			best = pr
	return best

func prompt_text() -> String:
	if w == null or w.player == null or w.player.dead or w.in_veh():
		return ""
	if in_interior:
		if _menu_open:
			return "[ESC]  Cerrar mostrador"
		if w.player.global_position.distance_to(_exit_pos) < 2.2:
			return "[E]  Salir a Pasto"
		if w.player.global_position.distance_to(_counter_pos) < 2.6:
			return "[E]  Hablar / Servicios (%s)" % active_portal.get("name", "")
		return ""
	var pr := nearest_portal(w.player.global_position)
	if not pr.is_empty():
		return "[E]  Entrar a %s (%s)" % [pr["name"], KIND_LABELS.get(pr["kind"], "Local")]
	return ""

func try_interact() -> bool:
	if w == null or w.player == null or w.player.dead or w.in_veh():
		return false
	if in_interior:
		if _menu_open:
			close_service_menu()
			return true
		if w.player.global_position.distance_to(_exit_pos) < 2.2:
			exit_interior(false)
			return true
		if w.player.global_position.distance_to(_counter_pos) < 2.6:
			_open_service_menu()
			return true
		return false
	var pr := nearest_portal(w.player.global_position)
	if not pr.is_empty():
		enter_interior(pr)
		return true
	return false

func enter_interior(portal: Dictionary) -> void:
	if in_interior:
		return
	active_portal = portal
	return_pos = w.player.global_position
	return_yaw = w.rig.yaw if w.rig != null else 0.0
	_build_room(String(portal["kind"]))
	in_interior = true
	w.player.global_position = _exit_pos + Vector3(0.0, 0.2, -1.6)
	w.player.velocity = Vector3.ZERO
	if w.rig != null:
		w.rig.yaw = 0.0
		w.rig.elevation = 0.18
		w.rig.snap_to_target(true)
	if w.stats != null:
		w.stats.interiors_entered += 1
	w._show_toast("Entraste a %s   (acércate al mostrador y pulsa E)" % portal["name"])
	entered_interior.emit(portal)

func exit_interior(silent := false) -> void:
	if not in_interior:
		return
	close_service_menu()
	var old := active_portal
	in_interior = false
	active_portal = {}
	if _room != null:
		_room.queue_free()
		_room = null
	var rp2 := Vector2(return_pos.x, return_pos.z)
	if w.terrain != null:
		w.terrain.ensure_area_loaded(rp2, 1)
	if w.city != null:
		w.city.ensure_area_loaded(rp2, 1)
	w.player.global_position = return_pos
	w.player.velocity = Vector3.ZERO
	if w.rig != null:
		w.rig.yaw = return_yaw
		w.rig.snap_to_target(false)
	if not silent:
		w._show_toast("Saliste de %s" % old.get("name", "interior"))
	exited_interior.emit(old)

# ---------------------------------------------------------------- geometria 3D del interior
func _box(parent: Node3D, pos: Vector3, sz: Vector3, col: Color, with_col := true) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.82
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	if with_col:
		var sb := StaticBody3D.new()
		sb.position = pos
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = sz
		cs.shape = sh
		sb.add_child(cs)
		parent.add_child(sb)

func _build_room(kind: String) -> void:
	if _room != null:
		_room.queue_free()
	_room = Node3D.new()
	_room.position = INTERIOR_ORIGIN
	add_child(_room)

	var w_sz := 10.0
	var d_sz := 10.0
	var h_sz := 3.6
	var wall_col := Color(0.88, 0.85, 0.78)
	var floor_col := Color(0.42, 0.38, 0.34)
	var accent: Color = KIND_COLORS.get(kind, Color(0.8, 0.6, 0.2))
	if kind == "hospital" or kind == "pharmacy":
		wall_col = Color(0.92, 0.95, 0.96)
		floor_col = Color(0.76, 0.80, 0.82)
	elif kind == "workshop":
		wall_col = Color(0.55, 0.56, 0.58)
		floor_col = Color(0.28, 0.29, 0.30)

	# Piso, techo y 4 paredes
	_box(_room, Vector3(0, -0.2, 0), Vector3(w_sz, 0.4, d_sz), floor_col, true)
	_box(_room, Vector3(0, h_sz + 0.2, 0), Vector3(w_sz, 0.4, d_sz), Color(0.93, 0.93, 0.91), true)
	_box(_room, Vector3(0, h_sz * 0.5, -d_sz * 0.5), Vector3(w_sz, h_sz, 0.3), wall_col, true)
	_box(_room, Vector3(0, h_sz * 0.5, d_sz * 0.5), Vector3(w_sz, h_sz, 0.3), wall_col, true)
	_box(_room, Vector3(-w_sz * 0.5, h_sz * 0.5, 0), Vector3(0.3, h_sz, d_sz), wall_col, true)
	_box(_room, Vector3(w_sz * 0.5, h_sz * 0.5, 0), Vector3(0.3, h_sz, d_sz), wall_col, true)

	# Mostrador principal + franja de acento
	_box(_room, Vector3(0, 0.55, -2.5), Vector3(4.6, 1.1, 0.9), accent.darkened(0.35), true)
	_box(_room, Vector3(0, 1.15, -2.5), Vector3(4.8, 0.12, 1.05), Color(0.92, 0.90, 0.86), false)
	# Estanterias laterales
	_box(_room, Vector3(-4.2, 1.1, -1.0), Vector3(0.7, 2.2, 5.2), Color(0.45, 0.33, 0.22), true)
	_box(_room, Vector3(4.2, 1.1, -1.0), Vector3(0.7, 2.2, 5.2), Color(0.45, 0.33, 0.22), true)
	# Puerta de salida pintada en la pared sur (+Z) + indicador visual
	_box(_room, Vector3(0, 1.15, d_sz * 0.5 - 0.18), Vector3(1.6, 2.3, 0.12), Color(0.24, 0.16, 0.10), false)
	_box(_room, Vector3(0, 2.48, d_sz * 0.5 - 0.20), Vector3(0.9, 0.22, 0.06), Color(0.18, 0.85, 0.35), false)
	# Atendedor detras del mostrador (figura estilizada con delantal/uniforme segun local)
	var npc_col := accent.lightened(0.15)
	_box(_room, Vector3(0, 0.95, -3.35), Vector3(0.50, 0.85, 0.32), npc_col, true)
	_box(_room, Vector3(0, 1.56, -3.35), Vector3(0.28, 0.28, 0.28), Color(0.84, 0.67, 0.54), false)
	# Rebote Fake GI junto a la ventana / entrada de luz exterior (Fase 12 N2.1)
	var win_bounce := OmniLight3D.new()
	win_bounce.position = Vector3(0.0, 2.2, d_sz * 0.5 - 1.2)
	win_bounce.omni_range = 6.5
	win_bounce.light_energy = 0.65
	win_bounce.light_color = Color(0.84, 0.91, 1.0)
	win_bounce.shadow_enabled = false
	_room.add_child(win_bounce)
	# Letrero interior sobre el mostrador
	var sign_lbl := Label3D.new()
	sign_lbl.text = String(active_portal.get("name", KIND_LABELS.get(kind, "Local")))
	sign_lbl.font_size = 42
	sign_lbl.pixel_size = 0.008
	sign_lbl.modulate = Color(1.0, 0.96, 0.84)
	sign_lbl.position = Vector3(0, 2.55, -4.75)
	_room.add_child(sign_lbl)

	# Iluminacion interior calida compatible con GL Compatibility
	var light := OmniLight3D.new()
	light.position = Vector3(0, h_sz - 0.5, 0)
	light.omni_range = 14.0
	light.light_energy = 1.6
	light.light_color = Color(1.0, 0.96, 0.88)
	_room.add_child(light)

	_decorate_interior(kind, accent)

	_exit_pos = INTERIOR_ORIGIN + Vector3(0.0, 0.0, d_sz * 0.5 - 1.1)
	_counter_pos = INTERIOR_ORIGIN + Vector3(0.0, 0.0, -1.2)

func _decorate_interior(kind: String, accent: Color) -> void:
	# Zocalo perimetral decorativo (sin alterar colisiones base)
	_box(_room, Vector3(0, 0.14, -4.82), Vector3(9.6, 0.28, 0.06), accent.darkened(0.45), false)
	_box(_room, Vector3(-4.82, 0.14, 0), Vector3(0.06, 0.28, 9.6), accent.darkened(0.45), false)
	_box(_room, Vector3(4.82, 0.14, 0), Vector3(0.06, 0.28, 9.6), accent.darkened(0.45), false)
	# Lampara colgante sobre el mostrador
	_box(_room, Vector3(0, 3.15, -2.5), Vector3(0.06, 0.85, 0.06), Color(0.18, 0.18, 0.20), false)
	_box(_room, Vector3(0, 2.70, -2.5), Vector3(0.75, 0.16, 0.35), Color(0.98, 0.92, 0.72), false)

	match kind:
		"tienda":
			# Nevera de bebidas y vitrina de empanadas/mecato
			_box(_room, Vector3(-3.3, 1.05, -4.2), Vector3(1.2, 2.1, 0.9), Color(0.88, 0.16, 0.16), false)
			_box(_room, Vector3(-3.3, 1.15, -3.73), Vector3(0.95, 1.45, 0.05), Color(0.72, 0.90, 0.98), false)
			_box(_room, Vector3(1.5, 1.45, -2.4), Vector3(1.1, 0.55, 0.55), Color(0.75, 0.88, 0.92), false)
			var cols := [Color(0.92, 0.22, 0.18), Color(0.95, 0.78, 0.15), Color(0.20, 0.62, 0.34), Color(0.22, 0.45, 0.85)]
			for k in 4:
				_box(_room, Vector3(-3.82, 0.95 + (k % 2) * 0.65, -2.6 + k * 1.1), Vector3(0.25, 0.32, 0.75), cols[k], false)
				_box(_room, Vector3(3.82, 0.95 + ((k + 1) % 2) * 0.65, -2.6 + k * 1.1), Vector3(0.25, 0.32, 0.75), cols[(k + 2) % 4], false)
		"restaurant":
			# Mesas tipicas con mantel y sillas de madera
			for mx in [-2.6, 2.6]:
				_box(_room, Vector3(mx, 0.75, 1.4), Vector3(1.3, 0.08, 1.3), Color(0.86, 0.22, 0.18), false)
				_box(_room, Vector3(mx, 0.38, 1.4), Vector3(0.16, 0.74, 0.16), Color(0.28, 0.18, 0.12), false)
				for sz in [-0.95, 0.95]:
					_box(_room, Vector3(mx, 0.45, 1.4 + sz), Vector3(0.45, 0.08, 0.45), Color(0.42, 0.26, 0.15), false)
					_box(_room, Vector3(mx, 0.78, 1.4 + sz * 1.18), Vector3(0.45, 0.65, 0.07), Color(0.42, 0.26, 0.15), false)
		"pharmacy":
			# Cruz verde luminosa y vitrinas clinicas
			_box(_room, Vector3(-2.6, 2.35, -4.78), Vector3(0.85, 0.24, 0.08), Color(0.14, 0.78, 0.36), false)
			_box(_room, Vector3(-2.6, 2.35, -4.78), Vector3(0.24, 0.85, 0.08), Color(0.14, 0.78, 0.36), false)
			_box(_room, Vector3(0, 1.65, -4.45), Vector3(5.6, 1.2, 0.35), Color(0.95, 0.98, 0.98), false)
		"hospital":
			# Cruz roja de recepcion y camilla medica lateral
			_box(_room, Vector3(-2.8, 2.35, -4.78), Vector3(0.90, 0.25, 0.08), Color(0.86, 0.16, 0.16), false)
			_box(_room, Vector3(-2.8, 2.35, -4.78), Vector3(0.25, 0.90, 0.08), Color(0.86, 0.16, 0.16), false)
			_box(_room, Vector3(2.9, 0.62, 1.5), Vector3(1.1, 0.18, 2.1), Color(0.94, 0.96, 0.98), false)
			_box(_room, Vector3(2.9, 0.30, 1.5), Vector3(0.95, 0.55, 1.9), Color(0.65, 0.70, 0.74), false)
		"bank":
			# Mampara de vidrio en mostrador y cajero automatico lateral
			_box(_room, Vector3(0, 1.72, -2.1), Vector3(4.5, 1.05, 0.05), Color(0.65, 0.82, 0.92), false)
			_box(_room, Vector3(-3.3, 1.05, 1.6), Vector3(0.85, 2.1, 0.75), Color(0.14, 0.28, 0.55), false)
			_box(_room, Vector3(-2.86, 1.38, 1.6), Vector3(0.05, 0.50, 0.52), Color(0.35, 0.88, 0.96), false)
		"workshop":
			# Pila de llantas, banco de herramientas y franja de seguridad
			for ly in [0.18, 0.52, 0.86]:
				_box(_room, Vector3(-3.1, ly, 1.8), Vector3(0.72, 0.30, 0.72), Color(0.10, 0.10, 0.12), false)
			_box(_room, Vector3(3.0, 0.55, 1.4), Vector3(1.4, 1.1, 0.8), Color(0.82, 0.16, 0.14), false)
			_box(_room, Vector3(0, 0.06, -1.7), Vector3(5.2, 0.04, 0.22), Color(0.95, 0.78, 0.12), false)

# ---------------------------------------------------------------- menu de servicios del local
func _build_service_menu() -> void:
	_menu_layer = CanvasLayer.new()
	_menu_layer.layer = 14
	add_child(_menu_layer)
	_menu_panel = PanelContainer.new()
	_menu_panel.anchor_left = 0.5
	_menu_panel.anchor_right = 0.5
	_menu_panel.anchor_top = 0.5
	_menu_panel.anchor_bottom = 0.5
	_menu_panel.offset_left = -260
	_menu_panel.offset_right = 260
	_menu_panel.offset_top = -220
	_menu_panel.offset_bottom = 220
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.08, 0.11, 0.94)
	sb.border_color = Color(0.95, 0.78, 0.22, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(18)
	_menu_panel.add_theme_stylebox_override("panel", sb)
	_menu_panel.visible = false
	_menu_layer.add_child(_menu_panel)

	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 10)
	_menu_panel.add_child(root_box)

	_menu_title = Label.new()
	_menu_title.add_theme_font_size_override("font_size", 24)
	root_box.add_child(_menu_title)

	_menu_dialogue = Label.new()
	_menu_dialogue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_dialogue.add_theme_font_size_override("font_size", 15)
	_menu_dialogue.modulate = Color(0.85, 0.90, 0.96)
	root_box.add_child(_menu_dialogue)

	_menu_vbox = VBoxContainer.new()
	_menu_vbox.add_theme_constant_override("separation", 8)
	root_box.add_child(_menu_vbox)

func _add_service_btn(label: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(0, 38)
	b.pressed.connect(cb)
	_menu_vbox.add_child(b)

func _open_service_menu() -> void:
	_menu_open = true
	_menu_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for c in _menu_vbox.get_children():
		c.queue_free()
	var kind := String(active_portal.get("kind", "tienda"))
	var barrio := String(active_portal.get("barrio", "Pasto"))
	var mult: float = w.reputation.price_multiplier(barrio) if w.reputation != null else 1.0
	_menu_title.text = "%s  —  %s" % [active_portal.get("name", "Local"), barrio]
	if w.dialogue != null:
		_menu_dialogue.text = "\"%s\"" % w.dialogue.shop_greeting(kind, barrio)
	else:
		_menu_dialogue.text = "\"¡Buenas! ¿En qué le colaboro, vecino?\""

	match kind:
		"tienda":
			_add_buy_option("empanada", mult)
			_add_buy_option("cafe", mult)
			_add_buy_option("hervido", mult)
		"restaurant":
			var meal_cost := int(roundf(18000.0 * mult))
			_add_service_btn("Comer plato típico de Pasto (+60 vida)  —  %s" % Wallet.fmt(meal_cost), func():
				if w.wallet.cash >= meal_cost:
					w.wallet.add_cash(-meal_cost)
					w.stats.total_spent += meal_cost
					w.player.health = minf(w.player.health + 60.0, PlayerChar.MAX_HEALTH)
					w._show_toast("¡Qué rico! Recuperaste +60 de vida.")
				else:
					w._show_toast("Efectivo insuficiente.")
			)
			_add_buy_option("hervido", mult)
			_add_buy_option("empanada", mult)
		"pharmacy":
			_add_buy_option("botiquin", mult)
			_add_buy_option("cafe", mult)
		"hospital":
			var med_cost := int(roundf(15000.0 * mult))
			_add_service_btn("Atención médica completa (100%% vida)  —  %s" % Wallet.fmt(med_cost), func():
				if w.wallet.cash >= med_cost:
					w.wallet.add_cash(-med_cost)
					w.stats.total_spent += med_cost
					w.player.health = PlayerChar.MAX_HEALTH
					w._show_toast("Atención completada en el Hospital Civil.")
				else:
					w._show_toast("Efectivo insuficiente.")
			)
			_add_buy_option("botiquin", mult)
		"bank":
			_add_service_btn("Depositar $100.000 (Efectivo -> Banco)", func():
				if w.wallet.cash >= 100000:
					w.wallet.add_cash(-100000)
					w.wallet.add_bank(100000)
					w._show_toast("Depositaste $100.000 en tu cuenta.")
				else:
					w._show_toast("No tienes $100.000 en efectivo.")
			)
			_add_service_btn("Retirar $100.000 (Banco -> Efectivo)", func():
				if w.wallet.bank >= 100000:
					w.wallet.add_bank(-100000)
					w.wallet.add_cash(100000)
					w._show_toast("Retiraste $100.000 en efectivo.")
				else:
					w._show_toast("Fondos insuficientes en el banco.")
			)
			_add_service_btn("Depositar todo el efectivo al Banco", func():
				if w.wallet.cash > 0:
					var amt: int = w.wallet.cash
					w.wallet.add_cash(-amt)
					w.wallet.add_bank(amt)
					w._show_toast("Depositaste %s al banco." % Wallet.fmt(amt))
				else:
					w._show_toast("No tienes efectivo para depositar.")
			)
		"workshop":
			var rep_cost := int(roundf(30000.0 * mult))
			_add_service_btn("Reparación completa de tu vehículo  —  %s" % Wallet.fmt(rep_cost), func():
				if w.wallet.cash >= rep_cost:
					w.wallet.add_cash(-rep_cost)
					w.stats.total_spent += rep_cost
					w.car.damage.repair()
					w._show_toast("Vehículo reparado al 100%.")
				else:
					w._show_toast("Efectivo insuficiente.")
			)
			_add_buy_option("kit_taller", mult)

	_add_service_btn("Cerrar", close_service_menu)

func _add_buy_option(item_id: String, mult: float) -> void:
	var info: Dictionary = PlayerStats.ITEMS[item_id]
	var cost := int(roundf(float(info["price"]) * mult))
	_add_service_btn("Comprar %s (%s)  —  %s" % [info["name"], info["desc"], Wallet.fmt(cost)], func():
		w.stats.buy_item(item_id, mult)
	)

func close_service_menu() -> void:
	_menu_open = false
	_menu_panel.visible = false
	if w != null and w.listo and (w.pause_menu == null or not w.pause_menu.is_open):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(delta: float) -> void:
	if w == null or w.focus_node == null or in_interior:
		return
	_vis_t -= delta
	if _vis_t > 0.0:
		return
	_vis_t = 0.4
	var fp := Vector2(w.focus_node.global_position.x, w.focus_node.global_position.z)
	var csec := SectorManager.world_to_sector(fp)
	for pr in portals:
		var psec: Vector2i = pr["sector"]
		var mi: MeshInstance3D = pr["marker"]
		if abs(psec.x - csec.x) > 1 or abs(psec.y - csec.y) > 1:
			mi.visible = false
		else:
			mi.visible = fp.distance_to(pr["pos"] as Vector2) < MARKER_SHOW_DIST
