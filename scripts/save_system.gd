class_name SaveSystem
extends RefCounted
## Guardado y carga persistente de GTA PASTO en user://pasto_save.json.
## Conserva posicion, salud, dinero, vehiculo, hora, clima, inventario, estadisticas, reputacion y misiones.

const SAVE_PATH := "user://pasto_save.json"
const SCHEMA_VERSION := 1

static func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

static func save_game(w: Node) -> bool:
	if w == null or not w.listo or w.player == null:
		return false
	var ppos: Vector3 = w.player.global_position
	if w.interiors != null and w.interiors.in_interior:
		ppos = w.interiors.return_pos
	var payload := {
		"version": SCHEMA_VERSION,
		"timestamp": Time.get_datetime_string_from_system(),
		"player": {
			"x": ppos.x,
			"y": ppos.y,
			"z": ppos.z,
			"yaw": w.rig.yaw if w.rig != null else 0.0,
			"health": w.player.health,
		},
		"car": {
			"x": w.car.global_position.x,
			"z": w.car.global_position.z,
			"yaw": w.car.rotation.y,
			"model_id": w.car.model_id,
			"health": w.car.damage.health if w.car.damage != null else 100.0,
		},
		"wallet": {
			"cash": w.wallet.cash,
			"bank": w.wallet.bank,
		},
		"world": {
			"hour": w.daynight.hour if w.daynight != null else 9.5,
			"weather": int(w.weather.state) if w.weather != null else 0,
		},
		"missions": {
			"done_count": w.missions.done_count if w.missions != null else 0,
			"earned": w.missions.earned if w.missions != null else 0,
		},
		"stats": w.stats.to_dict() if w.stats != null else {},
		"reputation": w.reputation.to_dict() if w.reputation != null else {},
		"sectors": w.sectors.to_dict() if w.sectors != null else {},
		"story": w.story.to_dict() if w.story != null else {},
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return true

static func load_game(w: Node) -> bool:
	if w == null or not w.listo or not has_save():
		return false
	var txt := FileAccess.get_file_as_string(SAVE_PATH)
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var data: Dictionary = parsed
	if w.interiors != null and w.interiors.in_interior:
		w.interiors.exit_interior(true)
	if w.in_plane:
		w._exit_plane()
	if w.in_car:
		w._toggle_car_forced()
	if w.wanted != null:
		w.wanted.clear()
	if w.missions != null and w.missions.active():
		w.missions.fail_external("Partida cargada.")

	# Jugador
	var pd: Dictionary = data.get("player", {})
	var px := float(pd.get("x", w.player.global_position.x))
	var pz := float(pd.get("z", w.player.global_position.z))
	var py := maxf(float(pd.get("y", Ground.h(px, pz) + 1.0)), Ground.h(px, pz) + 0.8)
	w.player.revive()
	w.player.global_position = Vector3(px, py, pz)
	w.player.velocity = Vector3.ZERO
	w.player.health = clampf(float(pd.get("health", PlayerChar.MAX_HEALTH)), 10.0, PlayerChar.MAX_HEALTH)
	if w.rig != null:
		w.rig.yaw = float(pd.get("yaw", 0.0))

	# Vehiculo
	var cd: Dictionary = data.get("car", {})
	var mid := String(cd.get("model_id", ""))
	if mid != "" and mid != w.car.model_id and VehicleModels.available(mid):
		w.car.set_model(mid)
	var cx := float(cd.get("x", px + 4.0))
	var cz := float(cd.get("z", pz + 4.0))
	w.car.global_position = Vector3(cx, Ground.h(cx, cz) + 0.6, cz)
	w.car.rotation = Vector3(0.0, float(cd.get("yaw", 0.0)), 0.0)
	w.car.speed = 0.0
	w.car.vel = Vector3.ZERO
	if w.car.damage != null:
		w.car.damage.repair()
		w.car.damage.health = clampf(float(cd.get("health", 100.0)), 15.0, w.car.damage.max_health)

	# Billetera
	var wd: Dictionary = data.get("wallet", {})
	w.wallet.set_cash(int(wd.get("cash", Wallet.START_CASH)))
	w.wallet.set_bank(int(wd.get("bank", Wallet.START_BANK)))

	# Mundo
	var wrd: Dictionary = data.get("world", {})
	if w.daynight != null:
		w.daynight.hour = fposmod(float(wrd.get("hour", 9.5)), 24.0)
	if w.weather != null:
		w.weather.set_state(clampi(int(wrd.get("weather", 0)), 0, WeatherSystem.NAMES.size() - 1), true)

	# Progreso
	var md: Dictionary = data.get("missions", {})
	if w.missions != null:
		w.missions.done_count = int(md.get("done_count", 0))
		w.missions.earned = int(md.get("earned", 0))
	if w.stats != null and typeof(data.get("stats")) == TYPE_DICTIONARY:
		w.stats.from_dict(data["stats"])
	if w.reputation != null and typeof(data.get("reputation")) == TYPE_DICTIONARY:
		w.reputation.from_dict(data["reputation"])
	if w.sectors != null and typeof(data.get("sectors")) == TYPE_DICTIONARY:
		w.sectors.from_dict(data["sectors"])
	if w.story != null and typeof(data.get("story")) == TYPE_DICTIONARY:
		w.story.from_dict(data["story"])
	return true
