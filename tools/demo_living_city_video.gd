extends SceneTree
## Escenario de captura de video real (2 minutos, 1280x720, GPU real) para Bloque D: Ciudad Viva Conectada.
## Muestra:
##  1) 0-42s: Interseccion semaforizada en el Centro (ciclo Verde/Amarillo/Rojo, trafico y peatones obedeciendo).
##  2) 42-86s: Seguimiento a bus urbano Ruta T1 sobre vias reales hasta parada con abordaje visible.
##  3) 86-122s: Recorrido por Plaza de Narino y corredor Torobajo/Udenar al atardecer con ciudad activa.

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene: PackedScene = load("res://main.tscn")
	var w: Node = scene.instantiate()
	root.add_child(w)
	var guard := 0
	while not w.listo and guard < 3600:
		await process_frame
		guard += 1
	if not w.listo:
		push_error("Mundo no cargo a tiempo")
		quit(1)
		return

	GraphicsProfiles.apply(w, 0) # BAJO para video fluido en Vega
	if w.daynight != null:
		w.daynight.hour = 10.5
		w.daynight.day_minutes = 99999.0
	if w.weather != null:
		w.weather.set_state(0, true)
	if w.hud != null:
		w.hud.visible = true

	var tl: TrafficLights = w.traffic_lights
	var bt: BusTransit = w.bus_transit
	var it0: Vector2 = tl.intersections[0]["pos"] if tl.intersections.size() > 0 else Vector2(-30.0, -20.0)

	# Crear camara cinematografica temporal para mostrar claridad de calle, semaforos y buses
	var cam := Camera3D.new()
	cam.fov = 62.0
	cam.near = 0.2
	cam.far = 2500.0
	w.add_child(cam)
	cam.current = true

	print("DEMO_LIVING_CITY_READY t=", Time.get_ticks_msec())
	var t0 := Time.get_ticks_msec()
	var dur_ms := 122000

	# Colocar jugador cerca de it0 para streaming y spawn activo de peatones/trafico
	w.player.global_position = Vector3(it0.x + 8.0, Ground.h(it0.x + 8.0, it0.y + 8.0) + 0.5, it0.y + 8.0)
	var bus_prepared := false

	while Time.get_ticks_msec() - t0 < dur_ms:
		var elapsed := float(Time.get_ticks_msec() - t0) / 1000.0
		if elapsed < 42.0:
			# Segmento 1: Interseccion semaforizada viva (ciclo completo de 24s+)
			var ang := elapsed * 0.14
			var cx := it0.x + cos(ang) * 24.0
			var cz := it0.y + sin(ang) * 24.0
			var cy := Ground.h(cx, cz) + 7.5
			var look_p := Vector3(it0.x, Ground.h(it0.x, it0.y) + 2.5, it0.y)
			cam.global_position = Vector3(cx, cy, cz)
			cam.look_at(look_p, Vector3.UP)
		elif elapsed < 86.0 and bt != null and bt.buses.size() > 0:
			# Segmento 2: Seguir Bus Ruta T1 acercandose a paradero Centro / Plaza de Narino
			var b0: Dictionary = bt.buses[0]
			if not bus_prepared:
				bus_prepared = true
				var mk_idx := 2 if bt._stop_markers.size() > 2 else 0
				var target_stop_idx := int(bt._stop_markers[mk_idx]["idx"])
				var pre := (target_stop_idx - 5 + bt._route_pts.size()) % bt._route_pts.size()
				b0["idx"] = pre
				b0["wait_t"] = 0.0
				var bp0: Vector2 = bt._route_pts[pre]
				(b0["node"] as Node3D).position = Vector3(bp0.x, Ground.h(bp0.x, bp0.y), bp0.y)
			var bn: Node3D = b0["node"]
			var bp := bn.global_position
			w.player.global_position = Vector3(bp.x + 6.0, Ground.h(bp.x + 6.0, bp.z + 6.0) + 0.5, bp.z + 6.0)
			var ang2 := (elapsed - 42.0) * 0.12 + 0.8
			var cam_p := bp + Vector3(cos(ang2) * 16.0, 5.8, sin(ang2) * 16.0)
			cam_p.y = maxf(cam_p.y, Ground.h(cam_p.x, cam_p.z) + 3.0)
			cam.global_position = cam_p
			cam.look_at(bp + Vector3(0.0, 1.8, 0.0), Vector3.UP)
		else:
			# Segmento 3: Plaza de Narino al atardecer con vida urbana y halos nocturnos
			if w.daynight != null:
				w.daynight.hour = clampf(16.5 + (elapsed - 86.0) * 0.09, 16.5, 19.8)
			var pz := Vector2(-34.5, -17.1)
			w.player.global_position = Vector3(pz.x, Ground.h(pz.x, pz.y) + 0.5, pz.y + 18.0)
			var ang3 := (elapsed - 86.0) * 0.16
			var cx3 := pz.x + cos(ang3) * 34.0
			var cz3 := pz.y + sin(ang3) * 34.0
			cam.global_position = Vector3(cx3, Ground.h(cx3, cz3) + 10.5, cz3)
			cam.look_at(Vector3(pz.x, Ground.h(pz.x, pz.y) + 3.5, pz.y), Vector3.UP)
		await process_frame

	print("DEMO_LIVING_CITY_DONE veh_stops=%d ped_stops=%d bus_stops=%d bus_boarded=%d" % [
		tl.vehicles_stopped_events, tl.peds_stopped_events,
		bt.stops_completed if bt != null else 0,
		bt.total_boarded if bt != null else 0
	])
	quit(0)
