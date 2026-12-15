class_name VehicleModels
extends RefCounted
## Catalogo de vehiculos reales (GLB en res://models/cars/).
## Cada modelo ya viene orientado (frente hacia -Z, Y arriba), a escala real y apoyado en Y=0.
## "<id>.glb" = version detallada (jugador) y "<id>_lo.glb" = version liviana (trafico y parqueados).

const DIR := "res://models/cars/"

# w = ancho, h = alto, l = largo (metros, ya escalado)
const CATALOG := {
	"taxi_spark":     {"name": "Chevrolet Spark (taxi)", "w": 2.04, "h": 1.54, "l": 3.60, "taxi": true},
	"mazda_demio":    {"name": "Mazda 2 Demio 2011",      "w": 1.89, "h": 1.45, "l": 3.90},
	"kia_picanto":    {"name": "Kia Picanto",             "w": 1.88, "h": 1.33, "l": 3.60},
	"kia_sportage":   {"name": "Kia Sportage 2022",       "w": 2.03, "h": 1.60, "l": 4.47},
	"toyota_prius":   {"name": "Toyota Prius c 2015",     "w": 1.92, "h": 1.44, "l": 4.00},
	"chevrolet_onix": {"name": "Chevrolet Onix",          "w": 2.04, "h": 1.67, "l": 4.44},
	"moto":           {"name": "Moto",                    "w": 0.82, "h": 1.23, "l": 2.10},
}

## Orden al cambiar de vehiculo con la tecla V.
const PLAYER_ORDER := ["taxi_spark", "mazda_demio", "kia_picanto", "kia_sportage", "toyota_prius", "moto"]

## Los que salen en el trafico y como carros parqueados (el Onix pesa mucho en su version liviana, solo para el jugador).
const TRAFFIC := ["mazda_demio", "toyota_prius"]

static var _cache: Dictionary = {}

static func path(id: String, lo := false) -> String:
	return DIR + id + ("_lo" if lo else "") + ".glb"

static func available(id: String, lo := false) -> bool:
	return CATALOG.has(id) and ResourceLoader.exists(path(id, lo))

static func dims(id: String) -> Vector3:
	var c: Dictionary = CATALOG[id]
	return Vector3(c["w"], c["h"], c["l"])

static func display_name(id: String) -> String:
	return CATALOG[id]["name"] if CATALOG.has(id) else id

## Devuelve una instancia nueva del modelo o null si no existe.
static func instance(id: String, lo := false) -> Node3D:
	# El Picanto de alta calidad viene roto del escaneo (sin parabrisas, huecos en puertas y techo): se usa SIEMPRE
	# la version liviana, que esta completa y limpia.
	if id == "kia_picanto" and available(id, true):
		lo = true
	if not available(id, lo):
		return null
	var key := path(id, lo)
	if not _cache.has(key):
		_cache[key] = load(key)
	var ps := _cache[key] as PackedScene
	return ps.instantiate() as Node3D if ps != null else null

## Id de un modelo para trafico/parqueados ("" si no hay GLB y se usa el carro de cajas de siempre).
static func pick_traffic(rng: RandomNumberGenerator, taxi: bool) -> String:
	if taxi:
		return "taxi_spark" if available("taxi_spark", true) else ""
	var r := rng.randf()
	if r < 0.08 and available("moto", true):
		return "moto"
	var id: String = TRAFFIC[rng.randi() % TRAFFIC.size()]
	return id if available(id, true) else ""
