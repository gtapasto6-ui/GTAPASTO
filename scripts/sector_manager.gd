class_name SectorManager
extends Node
## Particion espacial por sectores para el mundo abierto de Pasto (escalable hasta 48 km2).
## Indexa barrios y lugares por celda de SECTOR_SIZE metros, gestiona anillos de activacion
## alrededor del jugador (focus_node) y registra el descubrimiento de barrios reales de Pasto.

signal sector_changed(sector: Vector2i, barrio: String)
signal barrio_discovered(barrio: String, discovered_count: int, total_count: int)

const SECTOR_SIZE := 250.0
const ACTIVE_RING := 2       # radio de sectores activos (5x5 = 1,25 km x 1,25 km alrededor)
const PRELOAD_RING := 3      # radio de precarga logica

var w: Node
var active_ring := ACTIVE_RING
var unload_ring := ACTIVE_RING + 1
var current_sector := Vector2i(999999, 999999)
var current_barrio := ""
var active_sectors: Dictionary = {}      # Vector2i -> true
var places_by_sector: Dictionary = {}    # Vector2i -> Array[Dictionary]
var barrios_data: Array = []             # [{name, pos: Vector2}]
var discovered_barrios: Dictionary = {}  # String -> true
var _check_t := 0.0

func setup(world: Node) -> void:
	w = world
	_index_world_data()

func _index_world_data() -> void:
	barrios_data.clear()
	places_by_sector.clear()
	for b in w.data.get("barrios", []):
		var p := Vector2(float(b["p"][0]), float(b["p"][1]))
		barrios_data.append({"name": String(b["name"]), "pos": p})
	for pl in w.data.get("places", []):
		var pts: Array = pl.get("pts", [])
		if pts.is_empty():
			continue
		var c := Vector2.ZERO
		for q in pts:
			c += Vector2(float(q[0]), float(q[1]))
		c /= float(pts.size())
		var sec := world_to_sector(c)
		if not places_by_sector.has(sec):
			places_by_sector[sec] = []
		(places_by_sector[sec] as Array).append({
			"name": String(pl.get("name", "")),
			"kind": String(pl.get("kind", "")),
			"pos": c,
		})

static func world_to_sector(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / SECTOR_SIZE), floori(p.y / SECTOR_SIZE))

func nearest_barrio(p: Vector2) -> String:
	var best := ""
	var bd := INF
	for b in barrios_data:
		var d := p.distance_squared_to(b["pos"] as Vector2)
		if d < bd:
			bd = d
			best = String(b["name"])
	return best

func places_near(p: Vector2, radius: float = 300.0) -> Array:
	var out: Array = []
	var c := world_to_sector(p)
	var span := maxi(1, ceili(radius / SECTOR_SIZE))
	var r2 := radius * radius
	for dx in range(-span, span + 1):
		for dy in range(-span, span + 1):
			var k := Vector2i(c.x + dx, c.y + dy)
			if not places_by_sector.has(k):
				continue
			for pl in places_by_sector[k]:
				if p.distance_squared_to(pl["pos"] as Vector2) <= r2:
					out.append(pl)
	return out

func is_sector_active(sec: Vector2i) -> bool:
	return active_sectors.has(sec)

func is_point_active(p: Vector2) -> bool:
	return active_sectors.has(world_to_sector(p))

func _process(delta: float) -> void:
	if w == null or w.focus_node == null:
		return
	_check_t -= delta
	if _check_t > 0.0:
		return
	_check_t = 0.35
	var fp: Vector3 = w.focus_node.global_position
	var p := Vector2(fp.x, fp.z)
	var sec := world_to_sector(p)
	var barrio := nearest_barrio(p)
	if barrio != "" and not discovered_barrios.has(barrio):
		discovered_barrios[barrio] = true
		barrio_discovered.emit(barrio, discovered_barrios.size(), barrios_data.size())
	if sec != current_sector or barrio != current_barrio:
		current_sector = sec
		current_barrio = barrio
		_rebuild_active_ring(sec)
		_sync_city_streaming()
		sector_changed.emit(sec, barrio)
	elif w.city != null and current_sector.x != 999999:
		# Precalentado progresivo de sectores adyacentes cuando el jugador va lento o detenido
		var spd := 0.0
		if "velocity" in w.focus_node:
			spd = (w.focus_node.velocity as Vector3).length()
		if spd < 10.0:
			w.city.request_prewarm(current_sector, active_ring + 1)

func set_active_ring(r: int) -> void:
	active_ring = clampi(r, 1, PRELOAD_RING)
	unload_ring = active_ring + 1
	if current_sector.x != 999999:
		_rebuild_active_ring(current_sector)
		_sync_city_streaming()

func pinned_sectors() -> Dictionary:
	var pin: Dictionary = {}
	if current_sector.x != 999999:
		pin[current_sector] = true
	if w == null:
		return pin
	if w.interiors != null and w.interiors.in_interior:
		var rp: Vector3 = w.interiors.return_pos
		pin[world_to_sector(Vector2(rp.x, rp.z))] = true
	if w.missions != null and w.missions.active():
		pin[world_to_sector(w.missions.spot)] = true
	if w.story != null and w.story.active:
		pin[world_to_sector(w.story.target_pos)] = true
	return pin

func _sync_city_streaming() -> void:
	if w == null or current_sector.x == 999999:
		return
	var pin := pinned_sectors()
	if w.terrain != null:
		w.terrain.request_chunks(current_sector, active_ring + 1, unload_ring + 1, pin)
	if w.city != null:
		w.city.request_sectors(current_sector, active_ring, unload_ring, pin)

func _rebuild_active_ring(center: Vector2i) -> void:
	active_sectors.clear()
	for dx in range(-active_ring, active_ring + 1):
		for dy in range(-active_ring, active_ring + 1):
			active_sectors[Vector2i(center.x + dx, center.y + dy)] = true

func telemetry() -> Dictionary:
	var loaded: int = w.city.loaded_sectors.size() if w != null and w.city != null else 0
	var queued: int = w.city._load_queue.size() if w != null and w.city != null else 0
	var blds: int = w.city.active_building_count if w != null and w.city != null else 0
	var hits: int = w.city.cache.hits if w != null and w.city != null else 0
	var misses: int = w.city.cache.misses if w != null and w.city != null else 0
	var unloaded: int = w.city.unloaded_sector_count if w != null and w.city != null else 0
	return {
		"sector": current_sector,
		"barrio": current_barrio,
		"active_sectors": active_sectors.size(),
		"active_ring": active_ring,
		"unload_ring": unload_ring,
		"loaded_sectors": loaded,
		"queued_sectors": queued,
		"active_buildings": blds,
		"cache_hits": hits,
		"cache_misses": misses,
		"unloaded_sectors": unloaded,
		"discovered": discovered_barrios.size(),
		"total_barrios": barrios_data.size(),
	}

func discovered_count() -> int:
	return discovered_barrios.size()

func total_barrios() -> int:
	return barrios_data.size()

func to_dict() -> Dictionary:
	return {
		"discovered_barrios": discovered_barrios.keys(),
	}

func from_dict(d: Dictionary) -> void:
	discovered_barrios.clear()
	for b in d.get("discovered_barrios", []):
		discovered_barrios[String(b)] = true
