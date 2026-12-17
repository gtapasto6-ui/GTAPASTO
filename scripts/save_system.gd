class_name SaveSystem
extends RefCounted
## Guardado y carga persistente de GTA PASTO en user://pasto_save.json.
## Conserva posicion, salud, dinero, vehiculo, hora, clima, inventario, estadisticas, reputacion y misiones.
## Incluye escritura atomica (archivo temporal + respaldo .bak) y validacion defensiva contra datos corruptos.

const SAVE_PATH := "user://pasto_save.json"
const SAVE_TMP := "user://pasto_save.json.tmp"
const SAVE_BAK := "user://pasto_save.bak.json"
const SCHEMA_VERSION := 1

static func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(SAVE_BAK)

static func validate_save_dict(data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = data
	var ver := int(d.get("version", 0))
	if ver < 1 or ver > SCHEMA_VERSION:
		return false
	if typeof(d.get("player")) != TYPE_DICTIONARY:
		return false
	var pd: Dictionary = d["player"]
	for k in ["x", "z"]:
		if not pd.has(k) or (typeof(pd[k]) != TYPE_FLOAT and typeof(pd[k]) != TYPE_INT):
			return false
		var v := float(pd[k])
		if is_nan(v) or is_inf(v):
			return false
	return true

static func _clamp_to_bounds(w: Node, x: float, z: float) -> Vector2:
	if w != null and typeof(w.data) == TYPE_DICTIONARY and w.data.has("bounds"):
		var b: Array = w.data["bounds"]
		if b.size() == 4:
			var min_x := minf(float(b[0]), float(b[1]))
			var max_x := maxf(float(b[0]), float(b[1]))
			var min_z := minf(float(b[2]), float(b[3]))
			var max_z := maxf(float(b[2]), float(b[3]))
			return Vector2(clampf(x, min_x + 5.0, max_x - 5.0), clampf(z, min_z + 5.0, max_z - 5.0))
	return Vector2(x, z)

static func save_game(w: Node, path := SAVE_PATH) -> bool:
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
	var json_str := JSON.stringify(payload, "\t")
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(json_str)
	f.close()
	# Respaldar guardado anterior si existia
	if FileAccess.file_exists(path) and path == SAVE_PATH:
		DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(SAVE_BAK))
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))
	if err != OK:
		# Fallback directo si rename falla en algun sistema de archivos
		var f2 := FileAccess.open(path, FileAccess.WRITE)
		if f2 == null:
			return false
		f2.store_string(json_str)
		f2.close()
	return true

static func _read_valid_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var txt := FileAccess.get_file_as_string(path)
	if txt.strip_edges() == "":
		return {}
	var parsed = JSON.parse_string(txt)
	if not validate_save_dict(parsed):
		return {}
	return parsed as Dictionary

static func load_game(w: Node, path := SAVE_PATH) -> bool:
	if w == null or not w.listo:
		return false
	var data := _read_valid_file(path)
	if data.is_empty() and path == SAVE_PATH:
		data = _read_valid_file(SAVE_BAK)
	if data.is_empty():
		return false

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

	# Jugador (con limites geograficos de Pasto y proteccion contra edificios)
	var pd: Dictionary = data.get("player", {})
	var p2 := _clamp_to_bounds(w, float(pd.get("x", w.player.global_position.x)), float(pd.get("z", w.player.global_position.z)))
	if w.city != null and w.city.point_in_building(p2) and w.net_walk != null:
		var best := p2
		var bd := 1e18
		for k in w.net_walk.nodes:
			var q: Vector2 = w.net_walk.pos(k)
			var dd := q.distance_squared_to(p2)
			if dd < bd:
				bd = dd
				best = q
		p2 = best
	var py := maxf(float(pd.get("y", Ground.h(p2.x, p2.y) + 1.0)), Ground.h(p2.x, p2.y) + 0.8)
	if w.terrain != null:
		w.terrain.ensure_area_loaded(p2, 2)
	if w.city != null:
		w.city.ensure_area_loaded(p2, 1)
	w.player.revive()
	w.player.global_position = Vector3(p2.x, py, p2.y)
	w.player.velocity = Vector3.ZERO
	w.player.health = clampf(float(pd.get("health", PlayerChar.MAX_HEALTH)), 10.0, PlayerChar.MAX_HEALTH)
	if w.rig != null:
		w.rig.yaw = float(pd.get("yaw", 0.0))
		w.rig.snap_to_target(false)

	# Vehiculo
	var cd: Dictionary = data.get("car", {}) if typeof(data.get("car")) == TYPE_DICTIONARY else {}
	var mid := String(cd.get("model_id", ""))
	if mid != "" and mid != w.car.model_id and VehicleModels.available(mid):
		w.car.set_model(mid)
	var c2 := _clamp_to_bounds(w, float(cd.get("x", p2.x + 4.0)), float(cd.get("z", p2.y + 4.0)))
	w.car.global_position = Vector3(c2.x, Ground.h(c2.x, c2.y) + 0.6, c2.y)
	w.car.rotation = Vector3(0.0, float(cd.get("yaw", 0.0)), 0.0)
	w.car.speed = 0.0
	w.car.vel = Vector3.ZERO
	if w.car.damage != null:
		w.car.damage.repair()
		w.car.damage.health = clampf(float(cd.get("health", 100.0)), 15.0, w.car.damage.max_health)

	# Billetera
	var wd: Dictionary = data.get("wallet", {}) if typeof(data.get("wallet")) == TYPE_DICTIONARY else {}
	w.wallet.set_cash(maxi(int(wd.get("cash", Wallet.START_CASH)), 0))
	w.wallet.set_bank(maxi(int(wd.get("bank", Wallet.START_BANK)), 0))

	# Mundo
	var wrd: Dictionary = data.get("world", {}) if typeof(data.get("world")) == TYPE_DICTIONARY else {}
	if w.daynight != null:
		w.daynight.hour = fposmod(float(wrd.get("hour", 9.5)), 24.0)
	if w.weather != null:
		w.weather.set_state(clampi(int(wrd.get("weather", 0)), 0, WeatherSystem.NAMES.size() - 1), true)

	# Progreso
	var md: Dictionary = data.get("missions", {}) if typeof(data.get("missions")) == TYPE_DICTIONARY else {}
	if w.missions != null:
		w.missions.done_count = maxi(int(md.get("done_count", 0)), 0)
		w.missions.earned = maxi(int(md.get("earned", 0)), 0)
	if w.stats != null and typeof(data.get("stats")) == TYPE_DICTIONARY:
		w.stats.from_dict(data["stats"])
	if w.reputation != null and typeof(data.get("reputation")) == TYPE_DICTIONARY:
		w.reputation.from_dict(data["reputation"])
	if w.sectors != null and typeof(data.get("sectors")) == TYPE_DICTIONARY:
		w.sectors.from_dict(data["sectors"])
	if w.story != null and typeof(data.get("story")) == TYPE_DICTIONARY:
		w.story.from_dict(data["story"])
	return true
