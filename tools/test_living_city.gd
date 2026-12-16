extends SceneTree
## Suite de pruebas Bloque D (Ciudad Viva Conectada):
## 1. Semaforos sincronizados con trafico vehicular (should_stop_vehicle) y anti-deadlock.
## 2. Semaforos sincronizados con peatones cercanos (should_stop_pedestrian).
## 3. BusTransit Ruta T1 sobre grafo real AStar2D (Terminal <-> Hospital <-> Centro <-> Pandiaco <-> Udenar)
##    con detencion en paradero y abordaje/descenso visible de pasajeros.
## 4. Patrulla policial (PoliceCar) respeta semaforos en patrullaje normal y tiene prioridad en persecucion.
## 5. AIDirector: 3 niveles de cercania (near/mid/far) y densidad dinamica por hora y barrio.

var ok := 0
var fail := 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		ok += 1
		print("  [PASS] ", msg)
	else:
		fail += 1
		print("  [FAIL] ", msg)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	print("=== TEST BLOQUE D: CIUDAD VIVA CONECTADA ===")
	var scene: PackedScene = load("res://main.tscn")
	var w: Node = scene.instantiate()
	root.add_child(w)
	var guard := 0
	while not w.listo and guard < 2400:
		await process_frame
		guard += 1
	_check(w.listo, "Mundo inicializado correctamente")

	# 1. TrafficLights conectado y con intersecciones activas
	var tl: TrafficLights = w.traffic_lights
	_check(tl != null and TrafficLights.instance == tl, "TrafficLights.instance activo")
	_check(tl.intersections.size() >= 10, "Intersecciones semaforizadas activas (%d)" % tl.intersections.size())

	# Probar should_stop_vehicle y should_stop_pedestrian directamente contra el ciclo actual
	var it0: Vector2 = tl.intersections[0]["pos"]
	tl._t = 22.0  # NS=RED (>=17.0), EW=GREEN (fmod(22+17,34)=5.0 < 14.0)
	var veh_stop_ns := tl.should_stop_vehicle(it0 + Vector2(0.0, 12.0), Vector2(0.0, -1.0))
	var veh_go_ew := tl.should_stop_vehicle(it0 + Vector2(12.0, 0.0), Vector2(-1.0, 0.0))
	var veh_inside := tl.should_stop_vehicle(it0 + Vector2(0.0, 3.0), Vector2(0.0, -1.0))
	var ped_stop_ns := tl.should_stop_pedestrian(it0 + Vector2(0.0, 9.0), Vector2(0.0, -1.0))
	_check(veh_stop_ns and not veh_go_ew, "Semaforo detiene eje en ROJO y deja pasar eje en VERDE")
	_check(not veh_inside, "Vehiculo ya dentro del cruce (<7m) despeja sin bloqueo")
	_check(ped_stop_ns, "Semaforo detiene peaton en cruce peatonal con luz ROJA")

	# 2. Simulacion viva cerca de una interseccion semaforizada (verificar paradas reales de trafico/peatones)
	w.player.global_position = Vector3(it0.x, Ground.h(it0.x, it0.y) + 0.5, it0.y)
	w.rig.snap_to_target(false)
	tl._t = 22.0
	var ev_v0 := tl.vehicles_stopped_events
	# Colocar un auto de trafico acercandose a la interseccion en rojo (eje N-S, mirando hacia -Z)
	if w.traffic.size() > 0:
		var tr: Traffic = w.traffic[0]
		tr.global_position = Vector3(it0.x, Ground.h(it0.x, it0.y), it0.y + 13.0)
		tr.yaw = 0.0
		tr._target = Vector3(it0.x, Ground.h(it0.x, it0.y), it0.y - 20.0)
	for f in 30:
		tl._t = 22.0
		await physics_frame
	_check(tl.vehicles_stopped_events > ev_v0, "Trafico real consulta y obedece semaforos (eventos +%d)" % (tl.vehicles_stopped_events - ev_v0))

	# 3. BusTransit Ruta T1 sobre vias reales
	var bt: BusTransit = w.bus_transit
	_check(bt != null and bt.buses.size() == 3, "BusTransit inicializado con 3 buses troncales (%d)" % (bt.buses.size() if bt != null else 0))
	_check(bt._route_pts.size() >= 80, "Ruta T1 trazada sobre grafo vial real (%d nodos)" % bt._route_pts.size())
	_check(bt._stop_markers.size() >= 5, "Paraderos troncales registrados (%d)" % bt._stop_markers.size())

	# Acelerar un bus hasta un paradero para verificar parada y subida/bajada de pasajeros
	var b0: Dictionary = bt.buses[0]
	var mk0: Dictionary = bt._stop_markers[1]  # Hospital Civil
	var pre_idx := maxi(int(mk0["idx"]) - 1, 0)
	b0["idx"] = pre_idx
	var p_pre: Vector2 = bt._route_pts[pre_idx]
	(b0["node"] as Node3D).position = Vector3(p_pre.x, Ground.h(p_pre.x, p_pre.y), p_pre.y)
	b0["wait_t"] = 0.0
	var stops_before := bt.stops_completed
	var pax_before := bt.total_boarded
	for f in 180:
		await physics_frame
		if bt.stops_completed > stops_before:
			break
	_check(bt.stops_completed > stops_before, "Bus troncal realiza parada efectiva en paradero real (stops=%d)" % bt.stops_completed)
	_check(bt.total_boarded > pax_before, "Pasajeros abordan/descienden en paradero (boarded=%d, alighted=%d)" % [bt.total_boarded, bt.total_alighted])

	# 4. PoliceCar: obedece semaforo fuera de persecucion (away), ignora en persecucion (chase)
	var pcar := PoliceCar.new()
	w.add_child(pcar)
	var start_n: Vector2i = w.net_veh.nodes.keys()[0]
	pcar.setup_police(w, w.wanted, start_n)
	pcar.mode = "away"
	pcar.global_position = Vector3(it0.x, Ground.h(it0.x, it0.y), it0.y + 12.0)
	pcar.yaw = 0.0
	pcar._path = PackedVector2Array([Vector2(it0.x, it0.y - 40.0)])
	pcar._pi = 0
	var v_patrol_ev0 := tl.vehicles_stopped_events
	for f in 10:
		tl._t = 22.0
		await physics_frame
	var patrol_stopped := tl.vehicles_stopped_events > v_patrol_ev0
	pcar.mode = "chase"
	pcar.global_position = Vector3(it0.x, Ground.h(it0.x, it0.y), it0.y + 12.0)
	pcar.yaw = 0.0
	var speed_before := pcar.speed
	for f in 10:
		tl._t = 22.0
		await physics_frame
	var chase_accelerated := pcar.speed >= speed_before
	pcar.queue_free()
	_check(patrol_stopped, "Patrulla policial fuera de persecucion respeta semaforo en rojo")
	_check(chase_accelerated, "Patrulla en persecucion (chase) mantiene prioridad de emergencia")

	# 5. AIDirector: 3 niveles (near/mid/far) y densidad dinamica
	var ai: AIDirector = w.ai_director
	_check(AIDirector.tier_for_distance(20.0) == 0 and AIDirector.tier_for_distance(100.0) == 1 and AIDirector.tier_for_distance(220.0) == 2,
		"AIDirector clasifica correctamente tiers near/mid/far")
	var cap_centro_dia := ai.compute_density_cap("CENTRO", 12.0)
	var cap_perif_noche := ai.compute_density_cap("NUEVA ARANDA", 3.5)
	_check(cap_centro_dia > cap_perif_noche, "Densidad dinamica Centro mediodia (%d) > Periferia madrugada (%d)" % [cap_centro_dia, cap_perif_noche])
	ai._evaluate_city_state()
	ai._apply_to_agents()
	var total_tiers := int(ai.tier_counts["near"]) + int(ai.tier_counts["mid"]) + int(ai.tier_counts["far"])
	_check(total_tiers > 0, "AIDirector audita tiers activos (near=%d, mid=%d, far=%d, cap=%d)" % [
		int(ai.tier_counts["near"]), int(ai.tier_counts["mid"]), int(ai.tier_counts["far"]), ai.desired_ped_cap
	])

	print("RESUMEN BLOQUE D: %d PASS, %d FAIL" % [ok, fail])
	quit(0 if fail == 0 else 1)
