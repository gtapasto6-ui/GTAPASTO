extends SceneTree
## Suite automatizada Fase 8.1: Vertical Slices Urbanas (Udenar, Hospital Civil, Terminal, Teatro Imperial, Plaza de Narino)
## y Semaforos Funcionales Sincronizados.

var _fails := 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		print("[PASS] %s" % msg)
	else:
		print("[FAIL] %s" % msg)
		_fails += 1

func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	var w = load("res://main.tscn").instantiate()
	root.add_child(w)
	while not w.listo:
		await process_frame
	print("[8.1] Mundo cargado en %d ms | slices=%s | semaforos=%d" % [
		Time.get_ticks_msec() - t0, str(w.slices.loaded_ids()), w.traffic_lights.intersections.size()
	])

	# 1. VerticalSliceManager y TrafficLights inicializados
	_check(w.slices != null and w.slices is VerticalSliceManager, "1. VerticalSliceManager inicializado")
	_check(w.traffic_lights != null and w.traffic_lights.intersections.size() >= 20, "2. TrafficLights construidos en intersecciones principales (%d)" % w.traffic_lights.intersections.size())

	# 2. Nunca estan cargadas las 5 vertical slices simultaneamente
	_check(w.slices.loaded_ids().size() < 5, "3. Streaming selectivo: no se cargan las 5 slices a la vez (activas=%d)" % w.slices.loaded_ids().size())

	# 3. Recorrido por las 4 nuevas Vertical Slices + descarga de lejanas
	var targets := [
		["udenar_torobajo", Vector2(-1266.0, -2092.0)],
		["hospital_civil", Vector2(1247.5, -601.5)],
		["terminal_pasto", Vector2(1318.1, 1682.0)],
		["teatro_imperial", Vector2(-100.3, 47.0)],
	]
	for t in targets:
		var sid: String = t[0]
		var p2: Vector2 = t[1]
		w.slices.update_for_pos(p2)
		await process_frame
		_check(w.slices.is_slice_loaded(sid), "4. Vertical slice '%s' cargada por proximidad" % sid)

	# 4. Verificar descarga limpia al alejarse de Terminal/Udenar/Hospital
	w.slices.update_for_pos(Vector2(0.0, 0.0))
	await process_frame
	_check(w.slices.is_slice_loaded("centro_historico") and w.slices.is_slice_loaded("teatro_imperial"), "5. Centro Historico y Teatro Imperial activos en Plaza de Narino")
	_check(not w.slices.is_slice_loaded("terminal_pasto") and not w.slices.is_slice_loaded("udenar_torobajo") and not w.slices.is_slice_loaded("hospital_civil"),
		"6. Slices lejanas descargadas automaticamente (unloads=%d)" % w.slices.unload_count)

	# 5. Logica funcional de semaforos (Verde -> Amarillo -> Rojo y fases ortogonales coherentes)
	w.traffic_lights._t = 2.0
	w.traffic_lights._apply_phase()
	var ns_g: String = w.traffic_lights.current_state_ns()
	var ew_r: String = w.traffic_lights.current_state_ew()
	w.traffic_lights._t = 15.0
	var ns_y: String = w.traffic_lights.current_state_ns()
	w.traffic_lights._t = 20.0
	var ns_r: String = w.traffic_lights.current_state_ns()
	var ew_g: String = w.traffic_lights.current_state_ew()
	_check(ns_g == "GREEN" and ew_r == "RED" and ns_y == "YELLOW" and ns_r == "RED" and ew_g == "GREEN",
		"7. Semaforos sincronizados (N-S %s/%s/%s vs E-O %s/%s)" % [ns_g, ns_y, ns_r, ew_r, ew_g])

	# 6. Sincronizacion nocturna de iluminacion en Vertical Slices
	w.slices.set_night_factor(1.0)
	_check(absf(w.slices._night - 1.0) < 0.01, "8. Iluminacion nocturna sincronizada con VerticalSliceManager")

	# 7. Hospital Civil conserva su servicio en InteriorManager
	_check(w.interiors != null and not w.interiors.portals.is_empty(), "9. Portales de InteriorManager conservados (%d)" % w.interiors.portals.size())

	print("[8.1] Finalizado: %d fallos." % _fails)
	quit(0 if _fails == 0 else 1)
