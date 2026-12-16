extends SceneTree
## GTA PASTO — Suite de 15 pruebas obligatorias de World Streaming y Cache Persistente (Fase 6.3).
## Uso: godot --headless --path . --rendering-method gl_compatibility --script res://tools/test_streaming.gd

var _fails: Array[String] = []

func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fails.append(msg)
		push_error("[FAIL] " + msg)
	else:
		print("[PASS] " + msg)

func _count_nodes(root_n: Node) -> int:
	var n := 0
	var st: Array = [root_n]
	while not st.is_empty():
		var cur: Node = st.pop_back()
		n += 1
		for c in cur.get_children():
			st.append(c)
	return n

func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	var w = load("res://main.tscn").instantiate()
	root.add_child(w)
	while not w.listo:
		await process_frame
	var boot_ms := Time.get_ticks_msec() - t0
	var city: CityBuilder = w.city
	print("[stream] Arranque inicial: %d ms | sectores=%d | edificios_activos=%d | RAM=%.1f MB" % [
		boot_ms, city.loaded_sectors.size(), city.active_building_count, OS.get_static_memory_usage() / 1048576.0
	])

	# Aislar directorio de cache para pruebas reproducibles (sin contaminar cache normal)
	var test_cache_dir := "user://pasto_world_cache_test"
	city.cache.setup(w.data, test_cache_dir)
	city.cache.clear_cache()

	# 1) Sector vacio
	var empty_sec := Vector2i(-50, -50)
	city.ensure_sector_loaded(empty_sec)
	_check(city.is_sector_loaded(empty_sec) and bool(city.loaded_sectors[empty_sec]["empty"]), "1. Generacion de sector vacio")
	city.unload_sector(empty_sec)

	# Elegir un sector urbano poblado que no este cargado aun (o recargarlo)
	var urban_sec := Vector2i(4, -6)
	for k in city._blds_by_sec.keys():
		if (city._blds_by_sec[k] as Array).size() >= 80:
			urban_sec = k
			break
	if city.is_sector_loaded(urban_sec):
		city.unload_sector(urban_sec)
		await process_frame

	# 2) Sector urbano (frio, sin cache)
	var tc0 := Time.get_ticks_usec()
	city.ensure_sector_loaded(urban_sec)
	var cold_ms := (Time.get_ticks_usec() - tc0) / 1000.0
	var rec_cold: Dictionary = city.loaded_sectors[urban_sec]
	var snode: Node3D = rec_cold["node"]
	var has_col := snode != null and snode.find_children("*", "StaticBody3D", true, false).size() >= 1
	var has_mesh := snode != null and snode.find_children("*", "MeshInstance3D", true, false).size() >= 1
	_check(not bool(rec_cold["from_cache"]) and has_col and has_mesh and int(rec_cold["building_count"]) > 0,
		"2. Generacion de sector urbano en frio (%d edif, %.1f ms)" % [int(rec_cold["building_count"]), cold_ms])

	# 3) Sectores vecinos + cola de prioridades asincrona
	var neigh := Vector2i(urban_sec.x + 1, urban_sec.y)
	city.request_sectors(urban_sec, 1, 2, {urban_sec: true})
	var t_n3 := Time.get_ticks_msec()
	while not city.is_sector_loaded(neigh) and Time.get_ticks_msec() - t_n3 < 4000:
		await process_frame
	_check(city.is_sector_loaded(neigh), "3. Sectores vecinos cargados progresivamente por cola")

	# 4) Carreteras continuas en limites de sectores
	var cross_roads := 0
	for seg in city.segments:
		var sa := SectorManager.world_to_sector(seg[0] as Vector2)
		var sb := SectorManager.world_to_sector(seg[1] as Vector2)
		if sa != sb:
			cross_roads += 1
	_check(cross_roads > 0 and w.net_veh.nodes.size() > 100, "4. Carreteras continuas en limites (%d cruces de sector)" % cross_roads)

	# 5) Edificios fronterizos (asignacion determinista unica sin duplicacion)
	var seen_ids := {}
	var dup_blds := 0
	for k in city._blds_by_sec.keys():
		for bid in city._blds_by_sec[k]:
			if seen_ids.has(bid):
				dup_blds += 1
			seen_ids[bid] = true
	for k in city._lm_blds_by_sec.keys():
		for bid in city._lm_blds_by_sec[k]:
			if seen_ids.has(bid):
				dup_blds += 1
			seen_ids[bid] = true
	_check(dup_blds == 0 and seen_ids.size() > 6000, "5. Edificios fronterizos sin duplicacion (%d unicos, 0 duplicados)" % seen_ids.size())

	# 6) Carga y descarga repetida
	var unloaded0 := city.unloaded_sector_count
	city.unload_sector(urban_sec)
	await process_frame
	_check(not city.is_sector_loaded(urban_sec) and city.unloaded_sector_count == unloaded0 + 1,
		"6. Descarga limpia de sector (%.2f ms)" % city.last_unload_ms)

	# 7) Persistencia de cache (caliente)
	var hits0 := city.cache.hits
	var tw0 := Time.get_ticks_usec()
	city.ensure_sector_loaded(urban_sec)
	var warm_ms := (Time.get_ticks_usec() - tw0) / 1000.0
	var rec_warm: Dictionary = city.loaded_sectors[urban_sec]
	_check(bool(rec_warm["from_cache"]) and city.cache.hits == hits0 + 1,
		"7. Carga desde cache persistente (frio=%.1f ms -> caliente=%.1f ms)" % [cold_ms, warm_ms])

	# 8) Invalidacion de cache por cambio de hash
	city.unload_sector(urban_sec)
	await process_frame
	var orig_hash := city.cache.data_hash
	city.cache.data_hash = "changed_dataset_hash"
	city.ensure_sector_loaded(urban_sec)
	var rec_inv: Dictionary = city.loaded_sectors[urban_sec]
	_check(not bool(rec_inv["from_cache"]), "8. Invalidacion de cache al cambiar hash del dataset")
	city.cache.data_hash = orig_hash

	# 9) Recuperacion ante archivo de cache corrupto
	city.unload_sector(urban_sec)
	await process_frame
	var cp := city.cache.sector_path(urban_sec)
	var cf := FileAccess.open(cp, FileAccess.WRITE)
	cf.store_string("CORRUPT_GARBAGE_BYTES_12345")
	cf.close()
	var corr0 := city.cache.corrupt_recovered
	city.ensure_sector_loaded(urban_sec)
	_check(city.is_sector_loaded(urban_sec) and city.cache.corrupt_recovered == corr0 + 1,
		"9. Recuperacion automatica ante archivo de cache corrupto")

	# 10) Movimiento rapido del jugador entre sectores + histeresis (streaming asincrono)
	var p_a := Vector2(600.0, -600.0)
	var p_b := Vector2(1800.0, -2400.0)
	w.player.global_position = Vector3(p_a.x, Ground.h(p_a.x, p_a.y) + 1.0, p_a.y)
	w.sectors._check_t = 0.0
	for _f in range(8):
		await process_frame
	w.player.global_position = Vector3(p_b.x, Ground.h(p_b.x, p_b.y) + 1.0, p_b.y)
	w.sectors._check_t = 0.0
	var sec_b := SectorManager.world_to_sector(p_b)
	var t_n10 := Time.get_ticks_msec()
	while not city.is_sector_loaded(sec_b) and Time.get_ticks_msec() - t_n10 < 4000:
		await process_frame
	_check(city.is_sector_loaded(sec_b) and w.sectors.unload_ring == w.sectors.active_ring + 1,
		"10. Movimiento rapido entre sectores e histeresis (load=%d, unload=%d)" % [w.sectors.active_ring, w.sectors.unload_ring])

	# 11) Misiones activas protegen (pin) sus sectores
	w.story.active = true
	w.story.target_pos = p_a
	var pin: Dictionary = w.sectors.pinned_sectors()
	var sec_a := SectorManager.world_to_sector(p_a)
	_check(pin.has(sec_a), "11. Mision activa protege su sector contra descarga")
	w.story.active = false

	# 12) Vehiculos y peatones en sectores descargados sin referencias rotas
	city.request_sectors(sec_b, 1, 2, {sec_b: true})
	for _f in range(15):
		await process_frame
	var valid_traffic := true
	for t in w.traffic:
		if not is_instance_valid(t):
			valid_traffic = false
			break
	_check(valid_traffic and w.peds.size() > 0, "12. Trafico y peatones estables tras descargar sectores lejanos")

	# 13) Guardado y recuperacion con sectores cargados
	var tmp_save := "user://pasto_stream_save_test.json"
	var sv_ok := SaveSystem.save_game(w, tmp_save)
	w.player.global_position = Vector3(p_a.x, Ground.h(p_a.x, p_a.y) + 1.0, p_a.y)
	var ld_ok := SaveSystem.load_game(w, tmp_save)
	_check(sv_ok and ld_ok and city.is_sector_loaded(sec_b), "13. Guardado y carga garantizan sectores del destino")

	# 14) Ausencia de duplicacion de recursos (idempotencia)
	var before_loaded := city.loaded_sectors.size()
	var before_far := city.far_nodes.size()
	city.ensure_sector_loaded(sec_b)
	city.ensure_sector_loaded(sec_b)
	_check(city.loaded_sectors.size() == before_loaded and city.far_nodes.size() == before_far,
		"14. Ausencia de duplicacion de recursos y far_nodes")

	# 15) Ausencia de fugas de memoria/nodos persistentes tras 5 ciclos carga/descarga
	city._load_queue.clear()
	city._queued_set.clear()
	city._prewarm_queue.clear()
	city._prewarm_set.clear()
	city._unload_queue.clear()
	city._pending_near_meshes.clear()
	city._pending_collisions.clear()
	city._pending_sign_jobs.clear()
	var t_drain := Time.get_ticks_msec()
	while city._bg_task_id != -1 and Time.get_ticks_msec() - t_drain < 2000:
		await process_frame
	for _d in range(3):
		await process_frame
	var nodes_before := _count_nodes(city)
	var ram_before := OS.get_static_memory_usage() / 1048576.0
	for _cy in range(5):
		city.ensure_sector_loaded(urban_sec)
		await process_frame
		city.unload_sector(urban_sec)
		await process_frame
	await process_frame
	var nodes_after := _count_nodes(city)
	var ram_after := OS.get_static_memory_usage() / 1048576.0
	_check(nodes_after <= nodes_before + 2 and (ram_after - ram_before) < 25.0,
		"15. Sin fugas persistentes tras 5 ciclos (nodos %d->%d, RAM %.1f->%.1f MB)" % [nodes_before, nodes_after, ram_before, ram_after])

	city.cache.clear_cache()
	print("[stream] Telemetria final: %s" % str(w.sectors.telemetry()))
	print("[stream] Finalizado: %d fallos." % _fails.size())
	quit(0 if _fails.is_empty() else 1)
