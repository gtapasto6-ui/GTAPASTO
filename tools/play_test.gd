extends SceneTree
## Prueba automatica de jugabilidad. Uso: godot ... -s res://tools/play_test.gd -- escenario prefijo_capturas
var w: Node
var out := ""

func shot(n: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, n])

func wait(s: float) -> void:
	await create_timer(s).timeout

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var sc: String = a[0]
	out = a[1]
	w = load("res://main.tscn").instantiate()
	root.add_child(w)
	while not w.listo:
		await process_frame
	print("LISTO escenario ", sc)
	w.hud.lbl_help.visible = false
	call(sc)

func _cop_near() -> void:
	var cops: Array = w.peds.filter(func(p): return p.is_cop())
	var me: Vector3 = w.player.global_position
	var best: Node3D = cops[0]
	for c in cops:
		if (c as Node3D).global_position.distance_to(me) < best.global_position.distance_to(me):
			best = c
	var p: Vector3 = best.global_position
	w.player.global_position = Vector3(p.x + 9.0, Ground.h(p.x + 9.0, p.z) + 1.0, p.z)
	print("cop en ", p, " jugador ", w.player.global_position)

func police() -> void:
	_cop_near()
	await wait(2.5)
	var n := 0
	for p in Pedestrian.active:
		if (p as Pedestrian).is_cop():
			n += 1
	print("cops activos: ", n)
	Wanted.report("hit_cop", w.player.global_position, w.peds.filter(func(p): return p.is_cop())[0])
	w.wanted.add_heat(75.0)
	print("nivel ", w.wanted.level)
	for i in 6:
		await wait(1.0)
		var modes := []
		for p in Pedestrian.active:
			if (p as Pedestrian).is_cop():
				modes.append((p as Pedestrian)._mode)
		print("t", i, " modos cops ", modes, " cars ", w.wanted.cars.size(), " arrest ", w.wanted.arrest, " seen ", w.wanted.seen)
		if i == 2:
			await shot("police_a")
	await shot("police_b")
	quit()

func car() -> void:
	# choque contra pared + atropello
	var me: Vector3 = w.player.global_position
	w._toggle_car()
	await wait(2.0)
	print("in_car ", w.in_car, " model ", w.car.model_id)
	var c: PlayerCar = w.car
	c.damage.crash(c.global_position + Vector3(0, 0.6, -2), Vector3(0, 0, -1), 14.0)
	c.damage.crash(c.global_position + Vector3(1, 0.6, 0), Vector3(1, 0, 0), 12.0)
	await wait(0.5)
	await shot("car_dent")
	c.damage.damage(60.0)
	await wait(2.0)
	await shot("car_smoke")
	c.damage.damage(30.0)
	await wait(1.5)
	await shot("car_fire")
	await wait(2.5)
	await shot("car_boom")
	print("health ", c.damage.health, " wrecked ", c.damage.wrecked)
	quit()

func mission() -> void:
	w._toggle_car()
	await wait(2.0)
	w.missions.toggle()
	await wait(0.5)
	print("mision ", w.missions.kind, " ", w.missions.hud_title(), " | ", w.missions.hud_detail())
	var m: Missions = w.missions
	w.car.global_position = Vector3(m.spot.x, Ground.h(m.spot.x, m.spot.y) + 0.6, m.spot.y)
	await wait(2.0)
	print("fase ", m.phase, " ", m.hud_title(), " | ", m.hud_detail())
	w.car.global_position = Vector3(m.spot.x, Ground.h(m.spot.x, m.spot.y) + 0.6, m.spot.y)
	await wait(2.0)
	print("kind '", m.kind, "' cash ", w.wallet.cash, " hechos ", m.done_count)
	await shot("mission")
	quit()

func combo() -> void:
	w._toggle_car()
	await wait(2.0)
	var m: Missions = w.missions
	m.toggle()
	print("A mision ", m.kind, " | ", m.hud_title(), " | ", m.hud_detail())
	w.car.global_position = Vector3(m.spot.x, Ground.h(m.spot.x, m.spot.y) + 0.6, m.spot.y)
	w.car.speed = 0.0
	await wait(2.5)
	print("B fase ", m.phase, " | ", m.hud_title(), " | ", m.hud_detail())
	var cash0: int = w.wallet.cash
	w.car.global_position = Vector3(m.spot.x, Ground.h(m.spot.x, m.spot.y) + 0.6, m.spot.y)
	w.car.speed = 0.0
	await wait(2.5)
	print("C fin kind='", m.kind, "' cash ", cash0, " -> ", w.wallet.cash, " hechos ", m.done_count)
	# atropello
	var ped: Pedestrian = null
	for p in Pedestrian.active:
		if (p as Pedestrian).can_be_hit() and not (p as Pedestrian).is_cop():
			ped = p
			break
	if ped != null:
		var c: PlayerCar = w.car
		var fwd := -c.global_transform.basis.z
		ped.global_position = c.global_position + fwd * 4.5
		c.speed = 11.0
		c.vel = fwd * 11.0
		var h0 := c.damage.health
		await wait(1.2)
		print("D atropello: ped modo ", ped._mode, " hp ", ped.hp, " carro ", h0, " -> ", c.damage.health, " heat ", w.wanted.heat, " nivel ", w.wanted.level)
	print("E conductores activos ", Traffic.drivers_active, " trafico ", w.traffic.size())
	for t in w.traffic:
		if is_instance_valid(t) and (t as Traffic).driver != null:
			var tp: Vector3 = (t as Node3D).global_position
			w.player.global_position = tp + Vector3(0, 6, 0)
			w.car.global_position = tp + Vector3(0, 6, 0)
			w.rig.cam.global_position = tp + Vector3(2.2, 1.6, -3.2)
			w.rig.cam.look_at(tp + Vector3(0, 1.1, 0))
			break
	await wait(0.5)
	await shot("driver")
	quit()

func final() -> void:
	var tr: Traffic = null
	for t in w.traffic:
		if is_instance_valid(t) and (t as Traffic).model_id != "":
			tr = t
			break
	var tp: Vector3 = tr.global_position
	w.player.global_position = tp + Vector3(5, 3, 0)
	await wait(3.0)
	print("conductores activos ", Traffic.drivers_active, " en este carro ", tr.driver != null)
	_cop_near()
	await wait(2.0)
	w.wanted.add_heat(70.0)
	for i in 10:
		await wait(2.0)
		var n_unit := 0
		for p in Pedestrian.active:
			if (p as Pedestrian)._is_unit:
				n_unit += 1
		print("t", i, " nivel ", w.wanted.level, " patrullas ", w.wanted.cars.size(), " unidades a pie ", n_unit, " arrest ", snappedf(w.wanted.arrest, 0.01), " hp jugador ", w.player.hp if "hp" in w.player else "?")
	await shot("final")
	quit()

func terreno() -> void:
	var spots := {"inicio": w.player.global_position, "pista": Vector3(922, 0, -1720), "empinada": Vector3(705.930000, 0, -1846.070000)}
	for k in spots:
		var p: Vector3 = spots[k]
		w.player.global_position = Vector3(p.x, Ground.h(p.x, p.z) + 1.5, p.z)
		await wait(2.5)
		await shot("t_" + k)
	# subir la cuesta en carro
	w._toggle_car()
	await wait(1.5)
	var c: PlayerCar = w.car
	var start: Vector3 = Vector3(705.930000, 0, -1846.070000)
	c.global_position = Vector3(start.x, Ground.h(start.x, start.z) + 0.8, start.z)
	c.rotation.y = 0.651998
	c.speed = 0.0
	Input.action_press("forward")
	var y0 := c.global_position.y
	await wait(5.0)
	Input.action_release("forward")
	print("cuesta: avanzo ", c.global_position.distance_to(Vector3(start.x, c.global_position.y, start.z)), " m, sube ", c.global_position.y - y0, " m, velocidad ", c.speed)
	quit()

func cuesta() -> void:
	w._toggle_car()
	var t := 0.0
	while not w.car.driving and t < 20.0:
		await wait(0.5)
		t += 0.5
	print("driving ", w.car.driving, " tras ", t, " s; modelo ", w.car.model_id)
	var c: PlayerCar = w.car
	var tests := {"empinada27": [Vector3(705.930000, 0, -1846.070000), 0.651998], "pista5": [Vector3(922, 0, -1720), 0.0]}
	for k in tests:
		var p: Vector3 = tests[k][0]
		c.global_position = Vector3(p.x, Ground.h(p.x, p.z) + 0.8, p.z)
		c.rotation.y = tests[k][1] if k != "pista5" else atan2(-(827.0 - 922.0), -(-1372.0 + 1720.0)) + PI
		c.speed = 0.0
		c.vel = Vector3.ZERO
		await wait(1.0)
		var p0 := c.global_position
		Input.action_press("forward")
		await wait(6.0)
		Input.action_release("forward")
		print(k, ": avanzo ", snappedf(c.global_position.distance_to(p0), 0.1), " m, dy ", snappedf(c.global_position.y - p0.y, 0.1), " velocidad ", snappedf(c.speed, 0.1))
	quit()
