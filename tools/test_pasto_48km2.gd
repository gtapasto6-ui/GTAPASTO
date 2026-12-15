extends SceneTree
## GTA PASTO — Prueba de recorrido real sobre el mapa expandido de 48 km2 (Fase 7).
## Recorre Centro Historico / Plaza de Narino, Pandiaco, Torobajo / Udenar, Terminal y Nueva Aranda,
## verificando carga/descarga de sectores, terreno SRTM, edificios, barrios y ausencia de errores.
## Uso: godot --headless --path . --rendering-method gl_compatibility --script res://tools/test_pasto_48km2.gd

var _fails: Array[String] = []

func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fails.append(msg)
		push_error("[FAIL] " + msg)
	else:
		print("[PASS] " + msg)

func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	var w = load("res://main.tscn").instantiate()
	root.add_child(w)
	while not w.listo:
		await process_frame
	var boot_ms := Time.get_ticks_msec() - t0
	print("[48km2] Arranque: %d ms | RAM: %.1f MB | edificios_totales=%d | vias=%d | barrios=%d" % [
		boot_ms, OS.get_static_memory_usage() / 1048576.0,
		w.data["buildings"].size(), w.data["roads"].size(), w.data["barrios"].size()
	])

	_check(float(w.data.get("coverage", {}).get("area_km2", 0.0)) >= 47.0, "Cobertura >= 47 km2 registrada en map.json")
	_check(w.data["buildings"].size() > 25000, "Mas de 25.000 edificios reales cargados en indice")
	_check(w.data["roads"].size() > 4000, "Mas de 4.000 vias reales cargadas")
	_check(w.data["barrios"].size() > 400, "Mas de 400 barrios oficiales integrados")

	# Puntos reales en coordenadas locales respecto a Plaza de Narino (0, 0)
	var tour := [
		["Plaza de Nariño / Centro Histórico", Vector2(0.0, 0.0)],
		["Pandiaco", Vector2(-1156.0, -1204.0)],
		["Torobajo / Universidad de Nariño", Vector2(-1323.0, -2033.0)],
		["Terminal de Transportes", Vector2(1347.0, 1394.0)],
		["Nueva Aranda (Norte)", Vector2(1025.0, -1350.0)],
	]

	for stop in tour:
		var label: String = stop[0]
		var pos2: Vector2 = stop[1]
		var y := Ground.h(pos2.x, pos2.y)
		w.city.ensure_area_loaded(pos2, 1)
		w.player.global_position = Vector3(pos2.x, y + 1.0, pos2.y)
		w.sectors._check_t = 0.0
		for _f in range(6):
			await process_frame
		var sec := SectorManager.world_to_sector(pos2)
		var b_name: String = w.sectors.nearest_barrio(pos2)
		var loaded: bool = w.city.is_sector_loaded(sec)
		var ok_y := not is_nan(y) and not is_inf(y) and y > -500.0 and y < 700.0
		_check(loaded and ok_y and b_name != "",
			"Recorrido '%s' -> barrio='%s', sec=%s, y=%.1f m, activos=%d sec / %d edif, RAM=%.1f MB" % [
				label, b_name, str(sec), y, w.city.loaded_sectors.size(), w.city.active_building_count,
				OS.get_static_memory_usage() / 1048576.0
			])

	_check(w.city.unloaded_sector_count > 0, "Descarga automatica de sectores durante recorrido largo (%d descargados)" % w.city.unloaded_sector_count)
	print("[48km2] Finalizado: %d fallos." % _fails.size())
	quit(0 if _fails.is_empty() else 1)
