class_name ReputationSystem
extends Node
## Sistema de reputacion comunitaria y territorial en los barrios de Pasto.
## Afecta precios en tiendas locales, propinas de trabajos, saludos de NPC y tension con pandillas.

signal changed(barrio: String, value: float)

var barrio_rep: Dictionary = {}   # String -> float (-100 .. +100)
var civic_rep := 0.0              # reputacion ciudadana global (-100 .. +100)
var street_rep := 0.0             # respeto callejero / pandillas (-100 .. +100)

func get_barrio(barrio: String) -> float:
	if barrio == "":
		return civic_rep
	return float(barrio_rep.get(barrio, 0.0))

func add_barrio(barrio: String, delta: float) -> void:
	if barrio == "":
		return
	var v := clampf(get_barrio(barrio) + delta, -100.0, 100.0)
	barrio_rep[barrio] = v
	changed.emit(barrio, v)

func record_job_completed(barrio: String) -> void:
	civic_rep = clampf(civic_rep + 4.0, -100.0, 100.0)
	add_barrio(barrio, 6.0)

func record_crime(barrio: String, severity: float = 5.0) -> void:
	civic_rep = clampf(civic_rep - severity * 0.6, -100.0, 100.0)
	street_rep = clampf(street_rep + severity * 0.25, -100.0, 100.0)
	add_barrio(barrio, -severity)

func record_story_milestone(barrio: String) -> void:
	civic_rep = clampf(civic_rep + 8.0, -100.0, 100.0)
	street_rep = clampf(street_rep + 6.0, -100.0, 100.0)
	add_barrio(barrio, 12.0)

func price_multiplier(barrio: String) -> float:
	var r := get_barrio(barrio)
	if r >= 40.0:
		return 0.85   # 15% descuento por buena fama en el barrio
	if r <= -30.0:
		return 1.20   # 20% recargo si causas problemas en el sector
	return 1.0

func tip_multiplier(barrio: String) -> float:
	var r := get_barrio(barrio)
	return clampf(1.0 + r / 200.0, 0.75, 1.40)

func standing_label(barrio: String) -> String:
	var r := get_barrio(barrio)
	if r >= 60.0:
		return "Hijo Ilustre"
	if r >= 25.0:
		return "Conocido del Barrio"
	if r >= -15.0:
		return "Vecino"
	if r >= -50.0:
		return "Sospechoso"
	return "Buscado en la Cuadra"

func to_dict() -> Dictionary:
	return {
		"barrio_rep": barrio_rep.duplicate(),
		"civic_rep": civic_rep,
		"street_rep": street_rep,
	}

func from_dict(d: Dictionary) -> void:
	if typeof(d.get("barrio_rep")) == TYPE_DICTIONARY:
		barrio_rep = (d["barrio_rep"] as Dictionary).duplicate()
	civic_rep = float(d.get("civic_rep", 0.0))
	street_rep = float(d.get("street_rep", 0.0))
