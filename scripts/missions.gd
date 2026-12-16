class_name Missions
extends Node
## Trabajos cortos con pago (tecla J):
##   - TAXI (en el taxi Spark): recoges un pasajero y lo llevas a su destino.
##   - DOMICILIO (en la moto): recoges el pedido en un restaurante y lo entregas a tiempo.
##   - ENCARGO (a pie o en cualquier otro carro): recoges un paquete y lo llevas a otro barrio.
## Usan el GPS del juego (destino y ruta) y pagan en efectivo (Wallet). Pagan mas si llegas rapido y
## con el carro sano; no pagan si se acaba el tiempo, destruyes el vehiculo, te arrestan o te derriban.
## Ajustes: constantes de abajo.

const PICKUP_COL := Color(1.0, 0.8, 0.1)
const DROP_COL := Color(0.25, 1.0, 0.45)
const ARRIVE_CAR := 7.5
const ARRIVE_FOOT := 3.6
const TAXI_BASE := 6000
const TAXI_PER_50M := 1100
const MOTO_BASE := 9000
const MOTO_PER_50M := 900
const ERRAND_BASE := 14000
const ERRAND_PER_50M := 1200

var w: Node
var rng := RandomNumberGenerator.new()
var kind := ""                 # "" = sin trabajo | taxi | moto | encargo
var phase := 0                 # 0 = ir a recoger, 1 = entregar
var spot := Vector2.ZERO
var pickup := Vector2.ZERO
var drop := Vector2.ZERO
var pay := 0
var time_left := 0.0
var time_total := 0.0
var done_count := 0
var earned := 0
var _marker: Node3D
var _beam_mat: StandardMaterial3D
var _msg := ""
var _msg_t := 0.0
var _label_from := ""
var _label_to := ""
var _spin := 0.0

func setup(world: Node) -> void:
	w = world
	rng.randomize()
	_marker = Node3D.new()
	add_child(_marker)
	var beam := CylinderMesh.new()
	beam.top_radius = 1.4
	beam.bottom_radius = 1.4
	beam.height = 36.0
	beam.cap_top = false
	beam.cap_bottom = false
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.albedo_color = Color(PICKUP_COL, 0.28)
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = beam
	mi.material_override = _beam_mat
	mi.position.y = 18.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.add_child(mi)
	var ring := TorusMesh.new()
	ring.inner_radius = 1.5
	ring.outer_radius = 1.9
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(1, 1, 1, 0.9)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var rm := MeshInstance3D.new()
	rm.mesh = ring
	rm.material_override = rmat
	rm.position.y = 0.25
	rm.name = "ring"
	_marker.add_child(rm)
	_marker.visible = false

func active() -> bool:
	return kind != ""

# ---------------------------------------------------------------- inicio / cancelar
func toggle() -> void:
	if active():
		_end(false, "Trabajo cancelado.")
		return
	_start()

func _can_work() -> String:
	if w.player.dead or w.in_plane:
		return "No puedes trabajar ahora."
	if Wanted.inst != null and Wanted.inst.level > 0:
		return "Con la policía encima no te dan trabajo.  Piérdela primero."
	return ""

func _street(lo: float, hi: float, net: RoadNet, from: Vector2) -> Vector2:
	var best := from
	for i in 400:
		var p: Vector2 = net.pos(net.random_key(rng))
		var d := p.distance_to(from)
		best = p
		if d > lo and d < hi:
			break
	return best

func _start() -> void:
	var why := _can_work()
	if why != "":
		_toast(why)
		return
	var me: Node3D = w.actor()
	var mp := Vector2(me.global_position.x, me.global_position.z)
	if w.in_car and w.car.model_id == "taxi_spark":
		kind = "taxi"
	elif w.in_car and w.car.model_id == "moto":
		kind = "moto"
	else:
		kind = "encargo"
	phase = 0
	var net: RoadNet = w.net_walk if kind == "encargo" else w.net_veh
	if kind == "moto":
		var rest := _poi("restaurant")
		pickup = rest if rest != Vector2.INF and rest.distance_to(mp) < 1500.0 else _street(70.0, 260.0, net, mp)
		_label_from = "el restaurante" if rest != Vector2.INF else "el restaurante (punto marcado)"
	elif kind == "taxi":
		pickup = _street(60.0, 230.0, net, mp)
		_label_from = "el pasajero"
	else:
		pickup = _street(70.0, 240.0, net, mp)
		var pois: Array = ["pharmacy", "library", "school", "community"]
		var pp := _poi(pois[rng.randi() % pois.size()])
		if pp != Vector2.INF and pp.distance_to(mp) < 700.0:
			pickup = pp
		_label_from = "el paquete"
	_set_phase_target(pickup, PICKUP_COL, "Recoger %s" % _label_from)
	var nm: String = {"taxi": "TAXI", "moto": "DOMICILIO", "encargo": "ENCARGO"}[kind]
	_toast("%s  -  ve a recoger %s" % [nm, _label_from])

func _poi(kind_name: String) -> Vector2:
	var list: Array = []
	for p in w.gps.pois:
		if String(p["kind"]) == kind_name:
			list.append(p["p"])
	if list.is_empty():
		return Vector2.INF
	var c := Vector2.ZERO
	var me: Node3D = w.actor()
	var mp := Vector2(me.global_position.x, me.global_position.z)
	var best: Vector2 = list[0]
	for q in list:
		if (q as Vector2).distance_to(mp) < best.distance_to(mp):
			best = q
	return best

func _set_phase_target(p: Vector2, col: Color, label: String) -> void:
	spot = p
	_marker.visible = true
	_marker.position = Vector3(p.x, Ground.h(p.x, p.y), p.y)
	_beam_mat.albedo_color = Color(col, 0.28)
	w.gps.set_dest(p, label)
	if w.sectors != null:
		w.sectors._sync_city_streaming()

# ---------------------------------------------------------------- bucle
func _process(delta: float) -> void:
	_msg_t -= delta
	if not active() or w == null or w.player == null:
		return
	_spin += delta
	var ring: Node3D = _marker.get_node("ring")
	ring.scale = Vector3.ONE * (1.0 + 0.12 * sin(_spin * 4.0))
	if w.player.dead:
		_end(false, "Misión fallida: te derribaron.")
		return
	if phase == 1:
		time_left -= delta
		if time_left <= 0.0:
			_end(false, "Misión fallida: se te acabó el tiempo.")
			return
	if kind != "encargo" and not _vehicle_ok():
		return
	var me: Node3D = w.actor()
	var mp := Vector2(me.global_position.x, me.global_position.z)
	var near := mp.distance_to(spot) < (ARRIVE_CAR if w.in_veh() else ARRIVE_FOOT)
	var slow := true
	if w.in_car:
		slow = absf(w.car.speed) < 4.0
	if kind == "taxi" and not w.in_car:
		near = false
	if kind == "moto" and not (w.in_car and w.car.model_id == "moto"):
		near = false
	if near and slow:
		if phase == 0:
			_picked_up(mp)
		else:
			_delivered()

func _vehicle_ok() -> bool:
	if w.car.damage.wrecked:
		_end(false, "Misión fallida: destruiste el vehículo.")
		return false
	return true

func _picked_up(mp: Vector2) -> void:
	phase = 1
	var net: RoadNet = w.net_walk if kind == "encargo" else w.net_veh
	var lo := 250.0 if kind != "encargo" else 300.0
	var hi := 700.0 if kind != "encargo" else 850.0
	drop = _street(lo, hi, net, mp)
	var dist := mp.distance_to(drop)
	match kind:
		"taxi":
			pay = TAXI_BASE + int(dist / 50.0) * TAXI_PER_50M
			time_total = dist / 6.5 + 40.0
			_label_to = "el destino del pasajero"
		"moto":
			pay = MOTO_BASE + int(dist / 50.0) * MOTO_PER_50M
			time_total = dist / 8.0 + 35.0
			_label_to = "la casa del cliente"
		_:
			pay = ERRAND_BASE + int(dist / 50.0) * ERRAND_PER_50M
			time_total = dist / (7.0 if w.in_veh() else 2.6) + 60.0
			_label_to = "la dirección del encargo"
	time_left = time_total
	_set_phase_target(drop, DROP_COL, "Entregar en %s" % w.gps.describe(drop))
	var who: String = {"taxi": "Pasajero: ¡Buenas! Lléveme, por favor.", "moto": "Pedido recogido.  ¡Que no se enfríe!", "encargo": "Tienes el paquete."}[kind]
	_toast(who + "   Paga %s" % Wallet.fmt(pay))

func _delivered() -> void:
	var ratio := time_left / maxf(time_total, 1.0)
	var tip := 0
	if ratio > 0.45:
		tip = int(pay * 0.35)
	elif ratio > 0.2:
		tip = int(pay * 0.15)
	var dmg_cut := 0.0
	if kind != "encargo" or w.in_car:
		dmg_cut = clampf((100.0 - w.car.damage.health) / 100.0, 0.0, 0.6)
		if dmg_cut > 0.05:
			tip = 0
	var barrio: String = w.sectors.current_barrio if w.sectors != null else ""
	if tip > 0 and w.reputation != null:
		tip = int(roundf(float(tip) * w.reputation.tip_multiplier(barrio)))
	var total := int((pay + tip) * (1.0 - dmg_cut))
	w.wallet.add_cash(total)
	if w.reputation != null:
		w.reputation.record_job_completed(barrio)
	done_count += 1
	earned += total
	var extra := ""
	if tip > 0:
		extra = "  (propina %s)" % Wallet.fmt(tip)
	elif dmg_cut > 0.05:
		extra = "  (descuento por daños)"
	_end(true, "¡Trabajo terminado!  +%s%s" % [Wallet.fmt(total), extra])

func _end(ok: bool, text: String) -> void:
	kind = ""
	phase = 0
	_marker.visible = false
	w.gps.clear_dest()
	_toast(text)

func fail_external(text: String) -> void:
	if active():
		_end(false, text)

func _toast(t: String) -> void:
	_msg = t
	_msg_t = 5.0
	w._show_toast(t)

# ---------------------------------------------------------------- HUD
func hud_title() -> String:
	if not active():
		return "[J]  Buscar trabajo"
	var nm: String = {"taxi": "TAXI", "moto": "DOMICILIO", "encargo": "ENCARGO"}[kind]
	if phase == 0:
		return "%s  -  Recoge %s" % [nm, _label_from]
	return "%s  -  Entrega %s" % [nm, _label_to]

func hud_detail() -> String:
	if not active():
		return "Hechos: %d   |   Ganado: %s" % [done_count, Wallet.fmt(earned)] if done_count > 0 else ""
	var me: Node3D = w.actor()
	var d := Vector2(me.global_position.x, me.global_position.z).distance_to(spot)
	var s := "%s   |   Paga %s" % [GPS.fmt_dist(d), Wallet.fmt(pay)] if phase == 1 else GPS.fmt_dist(d)
	if phase == 1:
		var t := int(maxf(time_left, 0.0))
		s += "   |   %d:%02d" % [t / 60, t % 60]
	s += "      [J] cancelar"
	return s

func timer_urgent() -> bool:
	return active() and phase == 1 and time_left < 20.0
