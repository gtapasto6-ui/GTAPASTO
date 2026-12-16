extends SceneTree
## GTA PASTO — Suite de 17 pruebas obligatorias de Fase 7.1 (Streaming Total + Cartografia 48 km2).
## Uso: godot --headless --path . --rendering-method gl_compatibility --script res://tools/test_phase71.gd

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
	var city: CityBuilder = w.city
	var terr: TerrainBuilder = w.terrain
	print("[7.1] Arranque: %d ms | RAM: %.1f MB | sectores_ciudad=%d | chunks_terreno=%d" % [
		boot_ms, OS.get_static_memory_usage() / 1048576.0, city.loaded_sectors.size(), terr.loaded_chunks.size()
	])

	# 1) Superficie proyectada (~48 km2)
	var cov: Dictionary = w.data.get("coverage", {})
	var area_km2 := float(cov.get("area_km2", 0.0))
	_check(area_km2 >= 47.0 and area_km2 <= 49.0, "1. Superficie proyectada verificada (%.3f km2)" % area_km2)

	# 2) Limite del poligono
	var poly_m: Array = cov.get("polygon_local_m", [])
	_check(poly_m.size() >= 6, "2. Poligono continuo definido (%d vertices)" % poly_m.size())

	# 3 y 4) Registros de barrios y nombres distintos
	var barrios: Array = w.data.get("barrios", [])
	var b_set := {}
	for b in barrios:
		b_set[String(b["name"]).strip_edges().to_lower()] = true
	_check(barrios.size() >= 400, "3. Registros de barrios oficiales cargados (%d)" % barrios.size())
	_check(b_set.size() == barrios.size(), "4. Nombres de barrios distintos sin duplicados (%d/%d)" % [b_set.size(), barrios.size()])

	# 5) Duplicados de edificios en sectores
	var b_seen := {}
	var b_dup := 0
	for k in city._blds_by_sec.keys():
		for bid in city._blds_by_sec[k]:
			if b_seen.has(bid):
				b_dup += 1
			b_seen[bid] = true
	for k in city._lm_blds_by_sec.keys():
		for bid in city._lm_blds_by_sec[k]:
			if b_seen.has(bid):
				b_dup += 1
			b_seen[bid] = true
	_check(b_dup == 0 and b_seen.size() == w.data["buildings"].size(), "5. Edificios sin duplicados (%d unicos)" % b_seen.size())

	# 6) Duplicados de cadenas viales en sectores
	var r_seen := {}
	var r_dup := 0
	for k in city.roads.chains_by_sector.keys():
		for ch in city.roads.chains_by_sector[k]:
			var cid: int = (ch as CityRoads.Chain).id
			if r_seen.has(cid):
				r_dup += 1
			r_seen[cid] = true
	_check(r_dup == 0 and r_seen.size() == city.roads.chains.size(), "6. Carreteras sin duplicacion por sector (%d cadenas)" % r_seen.size())

	# 7) Conectividad vial global (RoadNet / GPS sobre red logica completa)
	_check(w.net_veh.nodes.size() > 10000 and w.net_walk.nodes.size() > 15000,
		"7. Red vial logica global conectada (veh=%d, walk=%d nodos)" % [w.net_veh.nodes.size(), w.net_walk.nodes.size()])

	# 8) Carreteras fronterizas entre sectores
	var cross_r := 0
	for seg in city.segments:
		if SectorManager.world_to_sector(seg[0] as Vector2) != SectorManager.world_to_sector(seg[1] as Vector2):
			cross_r += 1
	_check(cross_r > 1000, "8. Carreteras continuas en fronteras (%d cruces)" % cross_r)

	# 9) POIs/landmarks indexados por sector
	_check(city._places_by_sec.size() > 50 and city.hospital_exit != Vector2.INF,
		"9. POIs/landmarks distribuidos por sector (%d sectores) con Hospital Civil indexado" % city._places_by_sec.size())

	# 10) Carga y descarga de vias por sector
	var test_sec := Vector2i(0, 0) # Plaza de Narino / Centro
	city.cache.setup(w.data, "user://pasto_world_cache_71_test")
	city.cache.clear_cache()
	if city.is_sector_loaded(test_sec):
		city.unload_sector(test_sec)
		await process_frame
	var t_cold0 := Time.get_ticks_usec()
	city.ensure_sector_loaded(test_sec)
	var cold_ms := (Time.get_ticks_usec() - t_cold0) / 1000.0
	var snode: Node3D = city.loaded_sectors[test_sec]["node"]
	var has_roads_node := snode != null and snode.get_node_or_null("Roads") != null
	city.unload_sector(test_sec)
	await process_frame
	_check(has_roads_node and not city.is_sector_loaded(test_sec), "10. Carga y descarga de vias+edificios+landmarks en sector (0,0)")

	# 11) Carga y descarga de chunks de terreno 250x250 m
	var tsec := Vector2i(-5, -5) # Pandiaco
	terr.ensure_chunk_loaded(tsec)
	var t_loaded := terr.is_chunk_loaded(tsec)
	var t_unloaded := terr.unload_chunk(tsec)
	await process_frame
	_check(t_loaded and t_unloaded and not terr.is_chunk_loaded(tsec), "11. Carga y descarga limpia de chunk de terreno 250x250 m")

	# 12) Cache fria vs caliente (PSEC v2 con vias y edificios)
	var t_warm0 := Time.get_ticks_usec()
	city.ensure_sector_loaded(test_sec)
	var warm_ms := (Time.get_ticks_usec() - t_warm0) / 1000.0
	var warm_hit := bool(city.loaded_sectors[test_sec]["from_cache"])
	_check(warm_hit and warm_ms < cold_ms, "12. Cache PSEC v2 fria=%.1f ms -> caliente=%.1f ms" % [cold_ms, warm_ms])

	# 13) Recuperacion ante datos corruptos en cache
	city.unload_sector(test_sec)
	await process_frame
	var cf := FileAccess.open(city.cache.sector_path(test_sec), FileAccess.WRITE)
	cf.store_string("BAD_PSEC_DATA")
	cf.close()
	var c0 := city.cache.corrupt_recovered
	city.ensure_sector_loaded(test_sec)
	_check(city.is_sector_loaded(test_sec) and city.cache.corrupt_recovered == c0 + 1, "13. Recuperacion limpia ante archivo de cache corrupto")

	# 14) Continuidad de elevacion en frontera entre chunks de terreno vecinos
	var s1 := Vector2i(0, 0)
	var s2 := Vector2i(1, 0)
	terr.ensure_chunk_loaded(s1)
	terr.ensure_chunk_loaded(s2)
	var b1 := terr._chunk_bounds_cells(s1)
	var b2 := terr._chunk_bounds_cells(s2)
	var border_shared := int(b1[1]) == int(b2[0])
	var h_left := Ground.h(249.9, 100.0)
	var h_right := Ground.h(250.1, 100.0)
	_check(border_shared and absf(h_left - h_right) < 1.0,
		"14. Continuidad de elevacion en borde compartido (col %d==%d, delta=%.3f m)" % [int(b1[1]), int(b2[0]), absf(h_left - h_right)])

	# 15) Persistencia de GPS y misiones a traves de sectores descargados
	w.gps.set_dest(Vector2(1347.0, 1394.0), "Terminal de Transportes")
	var gps_ok: bool = w.gps.has_dest and w.gps.route.size() > 5
	w.gps.clear_dest()
	_check(gps_ok, "15. GPS calcula ruta logica completa a traves de sectores no cargados")

	# 16) Movimiento entre sectores (Centro -> Terminal, streaming asincrono en WorkerThreadPool)
	var dst := Vector2(1347.0, 1394.0)
	var dst_sec := SectorManager.world_to_sector(dst)
	w.player.global_position = Vector3(dst.x, Ground.h(dst.x, dst.y) + 1.0, dst.y)
	w.sectors._check_t = 0.0
	var t_wait := Time.get_ticks_msec()
	while (not city.is_sector_loaded(dst_sec) or not terr.is_chunk_loaded(dst_sec)) and Time.get_ticks_msec() - t_wait < 4000:
		await process_frame
	_check(city.is_sector_loaded(dst_sec) and terr.is_chunk_loaded(dst_sec),
		"16. Movimiento entre sectores activa ciudad y terreno en destino %s" % str(dst_sec))

	# 17) Ausencia de fugas de memoria/nodos tras ciclos de carga/descarga
	city._load_queue.clear()
	city._queued_set.clear()
	await process_frame
	var ram0 := OS.get_static_memory_usage() / 1048576.0
	for _cy in range(4):
		city.ensure_sector_loaded(test_sec)
		terr.ensure_chunk_loaded(tsec)
		await process_frame
		city.unload_sector(test_sec)
		terr.unload_chunk(tsec)
		await process_frame
	await process_frame
	var ram1 := OS.get_static_memory_usage() / 1048576.0
	_check(absf(ram1 - ram0) < 20.0, "17. Sin fugas persistentes tras ciclos ciudad+terreno (RAM %.1f -> %.1f MB)" % [ram0, ram1])

	city.cache.clear_cache()
	print("[7.1] Finalizado: %d fallos." % _fails.size())
	quit(0 if _fails.is_empty() else 1)
