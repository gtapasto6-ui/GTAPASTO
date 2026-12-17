class_name PlayerStats
extends Node
## Estadisticas del jugador e inventario consumible con productos tipicos de Pasto.
## Rastrea distancias recorridas, barrios visitados, economia y objetos curativos/mecanicos.

signal inventory_changed

const ITEMS := {
	"empanada": {"name": "Empanada Pastusa", "price": 3500, "heal": 20.0, "repair": 0.0, "desc": "Recupera +20 de vida"},
	"cafe": {"name": "Café Nariñense", "price": 4500, "heal": 25.0, "repair": 0.0, "desc": "Recupera +25 de vida"},
	"hervido": {"name": "Hervido de Lulo", "price": 6000, "heal": 35.0, "repair": 0.0, "desc": "Recupera +35 de vida"},
	"botiquin": {"name": "Botiquín Médico", "price": 25000, "heal": 100.0, "repair": 0.0, "desc": "Recupera toda la vida"},
	"kit_taller": {"name": "Kit de Reparación", "price": 35000, "heal": 0.0, "repair": 55.0, "desc": "Repara +55% del vehículo"},
}

var w: Node
var inventory: Dictionary = {"empanada": 2, "cafe": 1, "botiquin": 1}
var dist_walked := 0.0
var dist_driven := 0.0
var dist_flown := 0.0
var interiors_entered := 0
var arrests := 0
var times_wasted := 0
var total_spent := 0
var _last_pos := Vector3.ZERO
var _has_last := false

func setup(world: Node) -> void:
	w = world

func _process(_delta: float) -> void:
	if w == null or not w.listo or w.player == null:
		return
	var pos: Vector3 = w.actor().global_position
	if not _has_last:
		_last_pos = pos
		_has_last = true
		return
	var step := pos.distance_to(_last_pos)
	_last_pos = pos
	# Ignorar teletransportes (F2/F3/F4/hospital/estacion/interiores)
	if step > 40.0 or step < 0.02:
		return
	if w.in_plane:
		dist_flown += step
	elif w.in_car:
		dist_driven += step
	else:
		dist_walked += step

func item_count(id: String) -> int:
	return int(inventory.get(id, 0))

func add_item(id: String, qty: int = 1) -> void:
	if not ITEMS.has(id) or qty <= 0:
		return
	inventory[id] = item_count(id) + qty
	inventory_changed.emit()

func buy_item(id: String, price_mult: float = 1.0) -> bool:
	if not ITEMS.has(id) or w == null:
		return false
	var info: Dictionary = ITEMS[id]
	var cost := int(roundf(float(info["price"]) * price_mult))
	if w.wallet.cash < cost:
		w._show_toast("Efectivo insuficiente (%s)." % Wallet.fmt(cost))
		return false
	w.wallet.add_cash(-cost)
	total_spent += cost
	add_item(id, 1)
	w._show_toast("Compraste %s  (-%s)" % [info["name"], Wallet.fmt(cost)])
	return true

func use_item(id: String) -> bool:
	if not ITEMS.has(id) or item_count(id) <= 0 or w == null:
		return false
	var info: Dictionary = ITEMS[id]
	var heal := float(info["heal"])
	var repair := float(info["repair"])
	if heal > 0.0:
		if w.player.dead:
			w._show_toast("No puedes usar eso ahora.")
			return false
		if w.player.health >= PlayerChar.MAX_HEALTH - 0.5:
			w._show_toast("Ya tienes la vida completa.")
			return false
		w.player.health = minf(w.player.health + heal, PlayerChar.MAX_HEALTH)
		inventory[id] = item_count(id) - 1
		inventory_changed.emit()
		w._show_toast("Usaste %s  (+%d vida)" % [info["name"], int(heal)])
		return true
	if repair > 0.0:
		if w.car == null or w.car.damage == null:
			return false
		if w.car.damage.health >= w.car.damage.max_health - 0.5 and not w.car.damage.wrecked:
			w._show_toast("Tu vehículo ya está en perfecto estado.")
			return false
		if w.car.damage.wrecked:
			w.car.damage.repair()
		else:
			w.car.damage.health = minf(w.car.damage.health + repair, w.car.damage.max_health)
		inventory[id] = item_count(id) - 1
		inventory_changed.emit()
		w._show_toast("Usaste %s  (vehículo reparado)" % info["name"])
		return true
	return false

func summary_lines() -> Array[String]:
	var lines: Array[String] = []
	var disc: int = w.sectors.discovered_count() if w != null and w.sectors != null else 0
	var tot: int = w.sectors.total_barrios() if w != null and w.sectors != null else 38
	lines.append("Barrios de Pasto descubiertos: %d / %d" % [disc, tot])
	lines.append("Distancia a pie: %.2f km   |   En vehículo: %.2f km   |   En avioneta: %.2f km" % [dist_walked / 1000.0, dist_driven / 1000.0, dist_flown / 1000.0])
	if w != null and w.missions != null:
		lines.append("Trabajos completados: %d   |   Ganado en trabajos: %s" % [w.missions.done_count, Wallet.fmt(w.missions.earned)])
	if w != null and w.story != null:
		lines.append("Misiones de historia: %d / %d" % [w.story.completed_count(), w.story.total_count()])
	lines.append("Interiores visitados: %d   |   Arrestos: %d   |   Hospitalizaciones: %d" % [interiors_entered, arrests, times_wasted])
	lines.append("Total gastado en Pasto: %s" % Wallet.fmt(total_spent))
	return lines

func to_dict() -> Dictionary:
	return {
		"inventory": inventory.duplicate(),
		"dist_walked": dist_walked,
		"dist_driven": dist_driven,
		"dist_flown": dist_flown,
		"interiors_entered": interiors_entered,
		"arrests": arrests,
		"times_wasted": times_wasted,
		"total_spent": total_spent,
	}

func from_dict(d: Dictionary) -> void:
	if typeof(d.get("inventory")) == TYPE_DICTIONARY:
		var clean_inv: Dictionary = {}
		for k in (d["inventory"] as Dictionary).keys():
			var ks := String(k)
			if ITEMS.has(ks):
				clean_inv[ks] = clampi(int((d["inventory"] as Dictionary)[k]), 0, 99)
		inventory = clean_inv
	dist_walked = maxf(float(d.get("dist_walked", 0.0)), 0.0)
	dist_driven = maxf(float(d.get("dist_driven", 0.0)), 0.0)
	dist_flown = maxf(float(d.get("dist_flown", 0.0)), 0.0)
	interiors_entered = maxi(int(d.get("interiors_entered", 0)), 0)
	arrests = maxi(int(d.get("arrests", 0)), 0)
	times_wasted = maxi(int(d.get("times_wasted", 0)), 0)
	total_spent = maxi(int(d.get("total_spent", 0)), 0)
	inventory_changed.emit()
