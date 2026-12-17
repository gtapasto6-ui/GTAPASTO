extends Node3D
## Pasto (norte): une terreno, ciudad, props, trafico, peatones, dia/noche y HUD.
## Datos de mapa (c) OpenStreetMap contributors (ODbL).

const VEH_TYPES := ["tertiary", "secondary", "primary", "trunk", "residential", "unclassified", "living_street", "service"]
const CAR_COLORS := [Color(0.80, 0.12, 0.12), Color(0.15, 0.30, 0.65), Color(0.92, 0.92, 0.92), Color(0.12, 0.12, 0.14),
	Color(0.55, 0.57, 0.60), Color(0.15, 0.50, 0.30), Color(0.85, 0.50, 0.12), Color(0.45, 0.10, 0.18)]

var data: Dictionary
var _android_frames := 0
var listo := false          # true cuando termina de cargar
var load_profile: Dictionary = {}   # tiempos de carga por etapa (ms)
var _carga: LoadingScreen
var terrain: TerrainBuilder
var city: CityBuilder
var props: PropsBuilder
var slices: VerticalSliceManager
var traffic_lights: TrafficLights
var bus_transit: BusTransit
var daynight: DayNight
var hud: Hud
var gps: GPS
var radio: Radio
var focus_node: Node3D     # sigue a quien manejas (a pie o en carro): trafico y gente se activan alrededor suyo
var player: PlayerChar
var car: PlayerCar
var rig: ChaseCam
var in_car := false
var plane: PlayerPlane
var in_plane := false
var _plane_layers := [1, 1]
var _dying := false
var net_veh := RoadNet.new()
var net_walk := RoadNet.new()
var rng := RandomNumberGenerator.new()
var stations: Array = []
var st_idx := 0
var toast: Label
var toast_t := 0.0
var traffic: Array = []
var peds: Array = []
var wallet := Wallet.new()          # dinero del jugador (efectivo y banco); lo muestra Hud.money
var gangs: GangManager              # pandillas de todos los barrios
var wanted: Wanted                  # estrellas de busqueda y patrullas
var missions: Missions              # trabajos con pago (J)
var weather: WeatherSystem           # clima: nublado, lluvia, niebla
var sectors: SectorManager           # particion espacial por sectores y barrios descubiertos
var stats: PlayerStats               # estadisticas e inventario consumible pastuso
var reputation: ReputationSystem     # reputacion comunitaria por barrio
var dialogue: NPCDialogue            # dialogo contextual pastuso offline
var interiors: InteriorManager       # interiores 3D accesibles instanciados bajo demanda
var ai_director: AIDirector          # rutinas urbanas horarias y adaptacion climatica
var story: StoryMissions             # cadena narrativa original de Pasto (N)
var pause_menu: PauseMenu            # menu de pausa, ajustes e inventario (ESC)
var touch_controls: TouchControls    # controles tactiles adaptativos para Android
var postprocess: PostProcessManager  # postprocesado fullscreen cinematografico (Fase 12 N1)
var ambient_details: AmbientDetails  # niebla de ladera, decals y particulas ambientales (Fase 12 N1)
var light_budget: LightBudget        # Fake GI bounce lights + ReflectionProbes (Fase 12 N2)

func _ready() -> void:
	var _t_all := Time.get_ticks_msec()
	var _t := _t_all
	if OS.has_feature("android"):
		Engine.physics_ticks_per_second = 60
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	_setup_inputs()
	_pantalla_carga()
	await _aviso("Leyendo el mapa de Pasto... 5%")
	if not _load_data():
		if _carga != null:
			_carga.set_error("ERROR: no se pudo leer data/map.json — descomprime el proyecto completo.")
		return
	load_profile["01_load_data"] = Time.get_ticks_msec() - _t; _t = Time.get_ticks_msec()
	rng.seed = 2024
	Ground.load_terrain()
	load_profile["02_ground"] = Time.get_ticks_msec() - _t; _t = Time.get_ticks_msec()
	await _aviso("Levantando el terreno... 10%")
	_load_stations()
	var init_p := Vector2(float(stations[0]["x"]), float(stations[0]["z"])) if stations.size() > 0 else Vector2.INF
	terrain = TerrainBuilder.new()
	add_child(terrain)
	terrain.build(data, init_p)
	load_profile["03_terrain"] = Time.get_ticks_msec() - _t; _t = Time.get_ticks_msec()
	await _aviso("Trazando las calles... 20%")
	city = CityBuilder.new()
	add_child(city)
	city.progreso = _aviso
	await city.build(data, init_p)
	load_profile["04_city"] = Time.get_ticks_msec() - _t; _t = Time.get_ticks_msec()
	await _aviso("Postes, arboles y carros... 85%")
	props = PropsBuilder.new()
	add_child(props)
	props.build(data, city)
	traffic_lights = TrafficLights.new()
	add_child(traffic_lights)
	traffic_lights.build(city)
	load_profile["05_props"] = Time.get_ticks_msec() - _t; _t = Time.get_ticks_msec()
	print("[world] stage=05_props ms=%d" % int(load_profile["05_props"]))
	await _aviso("Trafico y gente... 92%")
	if not OS.has_feature("android"):
		Pedestrian.preload_scenes()
	_build_nets()
	_spawn_actors()
	load_profile["06_actors"] = Time.get_ticks_msec() - _t; _t = Time.get_ticks_msec()
	print("[world] stage=06_actors ms=%d veh_pre=%d veh_lazy=%d" % [int(load_profile["06_actors"]), Traffic.glb_preloaded_count, Traffic.glb_lazy_count])
	await _aviso("Pandillas de los barrios... 94%")
	gangs = GangManager.new()
	add_child(gangs)
	gangs.setup(self)
	load_profile["07_gangs"] = Time.get_ticks_msec() - _t; _t = Time.get_ticks_msec()
	print("[world] stage=07_gangs ms=%d" % int(load_profile["07_gangs"]))
	wanted = Wanted.new()
	add_child(wanted)
	wanted.setup(self)
	load_profile["08_wanted"] = Time.get_ticks_msec() - _t; _t = Time.get_ticks_msec()
	await _aviso("Dibujando el mapa... 96%")
	gps = GPS.new()
	add_child(gps)
	await gps.setup(self)
	bus_transit = BusTransit.new()
	add_child(bus_transit)
	bus_transit.setup(self)
	load_profile["09_gps"] = Time.get_ticks_msec() - _t; _t = Time.get_ticks_msec()
	print("[world] stage=09_gps ms=%d" % int(load_profile["09_gps"]))
	daynight = DayNight.new()
	add_child(daynight)
	daynight.setup(self, terrain, city, props)
	daynight.rig = rig
	weather = WeatherSystem.new()
	add_child(weather)
	weather.setup(daynight, rig)
	postprocess = PostProcessManager.new()
	add_child(postprocess)
	postprocess.setup(daynight)
	ambient_details = AmbientDetails.new()
	add_child(ambient_details)
	ambient_details.setup(self)
	light_budget = LightBudget.new()
	add_child(light_budget)
	light_budget.setup(self)
	sectors = SectorManager.new()
	add_child(sectors)
	sectors.setup(self)
	slices = VerticalSliceManager.new()
	add_child(slices)
	slices.setup(self)
	sectors.barrio_discovered.connect(func(b: String, c: int, t: int):
		if listo:
			_show_toast("Nuevo barrio descubierto: %s  (%d/%d)" % [b, c, t])
	)
	stats = PlayerStats.new()
	add_child(stats)
	stats.setup(self)
	reputation = ReputationSystem.new()
	add_child(reputation)
	dialogue = NPCDialogue.new()
	add_child(dialogue)
	dialogue.setup(self)
	interiors = InteriorManager.new()
	add_child(interiors)
	interiors.setup(self)
	ai_director = AIDirector.new()
	add_child(ai_director)
	ai_director.setup(self)
	GraphicsProfiles.apply(self, GraphicsProfiles.saved_level())
	SettingsMenu.apply_to_world(self)
	hud = Hud.new()
	add_child(hud)
	hud.setup(self)
	if OS.has_feature("android"):
		print("[world] stage=10a_hud ms=%d" % (Time.get_ticks_msec() - _t))
	radio = Radio.new()
	add_child(radio)
	radio.setup(self)
	var amb := Ambience.new()
	add_child(amb)
	amb.setup(daynight, rig, weather, interiors)
	if OS.has_feature("android"):
		print("[world] stage=10b_audio ms=%d" % (Time.get_ticks_msec() - _t))
	missions = Missions.new()
	add_child(missions)
	missions.setup(self)
	story = StoryMissions.new()
	add_child(story)
	story.setup(self)
	pause_menu = PauseMenu.new()
	add_child(pause_menu)
	pause_menu.setup(self)
	touch_controls = TouchControls.new()
	add_child(touch_controls)
	touch_controls.setup(self)
	car.damage.exploded.connect(_on_car_exploded)
	var life: Node = load("res://scripts/life.gd").new()
	add_child(life)
	life.setup(self)
	load_profile["10_ui_audio_rest"] = Time.get_ticks_msec() - _t
	if OS.has_feature("android"):
		print("[world] stage=10c_rest ms=%d" % int(load_profile["10_ui_audio_rest"]))
	# Activa la camara 3D recien cuando GraphicsProfiles, DayNight y UI estan listos (evita doble compilacion de shaders)
	if rig != null and rig.cam != null:
		rig.cam.current = true
	# Calentamiento breve de shaders en GPU bajo pantalla de carga (evita pico en el primer cuadro)
	if DisplayServer.get_name() != "headless" and rig != null:
		var old_yaw := rig.yaw
		var warmup_steps := 1 if OS.has_feature("android") else 4
		for k_w in warmup_steps:
			rig.yaw = old_yaw + float(k_w) * (PI * 0.5)
			rig.snap_to_target(false)
			await get_tree().process_frame
		rig.yaw = old_yaw
		rig.snap_to_target(false)
	load_profile["total_ms"] = Time.get_ticks_msec() - _t_all
	print("[world] listo total_ms=%d vehiculos_glb_precargados=%d vehiculos_glb_lazy=%d" % [
		int(load_profile["total_ms"]), Traffic.glb_preloaded_count, Traffic.glb_lazy_count
	])
	if _carga != null:
		_carga.finish_and_fade()
	listo = true
	if MainMenu.pending_load_save:
		MainMenu.pending_load_save = false
		if SaveSystem.has_save():
			SaveSystem.load_game(self)
	if not OS.has_feature("android"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--shot="):
			var shot := Node.new()
			shot.set_script(load("res://scripts/shot.gd"))
			add_child(shot)
			shot.call("start", a.substr(7), self)

# ---------------------------------------------------------------- entrada
func _add_key(action: String, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var e := InputEventKey.new()
	e.physical_keycode = key
	InputMap.action_add_event(action, e)

func _setup_inputs() -> void:
	_add_key("forward", KEY_W); _add_key("forward", KEY_UP)
	_add_key("back", KEY_S); _add_key("back", KEY_DOWN)
	_add_key("left", KEY_A); _add_key("left", KEY_LEFT)
	_add_key("right", KEY_D); _add_key("right", KEY_RIGHT)
	_add_key("jump", KEY_SPACE)
	_add_key("run", KEY_SHIFT)
	_add_key("use", KEY_E)
	_add_key("horn", KEY_H)
	_add_key("time", KEY_T)
	_add_key("respawn", KEY_R)
	_add_key("help", KEY_F1)
	_add_key("weather", KEY_C)
	_add_key("graphics", KEY_F9)
	_add_key("next_st", KEY_F2)
	_add_key("prev_st", KEY_F3)
	_add_key("vehicle", KEY_V)
	_add_key("next_place", KEY_F4)
	_add_key("map", KEY_M)
	_add_key("radio", KEY_Q)
	_add_key("radio_skip", KEY_Z)
	_add_key("clear_dest", KEY_X)
	_add_key("guide3d", KEY_G)
	_add_key("throttle_up", KEY_SHIFT); _add_key("throttle_up", KEY_PAGEUP)
	_add_key("throttle_down", KEY_CTRL); _add_key("throttle_down", KEY_PAGEDOWN)
	_add_key("plane_call", KEY_P)
	_add_key("plane_invert", KEY_I)
	_add_key("jobs", KEY_J)
	_add_key("story", KEY_N)
	_add_key("quicksave", KEY_F5)
	_add_key("quickload", KEY_F6)

func _notification(what: int) -> void:
	handle_mobile_lifecycle(what)

func handle_mobile_lifecycle(what: int) -> void:
	if not listo:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		if pause_menu != null and not pause_menu.is_open:
			pause_menu.open_menu()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if gps != null and gps.is_map_open():
			gps.toggle_map()
		elif pause_menu != null:
			pause_menu.toggle()

func _unhandled_input(event: InputEvent) -> void:
	if not listo:
		return
	if event.is_action_pressed("use"):
		_use_pressed()
	elif event.is_action_pressed("jobs"):
		missions.toggle()
	elif event.is_action_pressed("story"):
		story.toggle()
	elif event.is_action_pressed("quicksave"):
		if SaveSystem.save_game(self):
			_show_toast("Partida guardada  (F5)")
		else:
			_show_toast("No se pudo guardar la partida")
	elif event.is_action_pressed("quickload"):
		if SaveSystem.load_game(self):
			_show_toast("Partida cargada  (F6)")
		else:
			_show_toast("No hay partida guardada todavía")
	elif event.is_action_pressed("plane_call"):
		_goto_plane()
	elif event.is_action_pressed("plane_invert") and in_plane:
		plane.invert = not plane.invert
		_show_toast("Cabeceo: S baja la nariz, W la sube" if plane.invert else "Cabeceo: S sube la nariz, W la baja")
	elif event.is_action_pressed("time"):
		_show_toast("%s   (T para cambiar)" % daynight.next_moment())
	elif event.is_action_pressed("next_st"):
		_goto_station(1)
	elif event.is_action_pressed("prev_st"):
		_goto_station(-1)
	elif event.is_action_pressed("next_place"):
		_goto_place()
	elif event.is_action_pressed("graphics"):
		var lv := (GraphicsProfiles.level + 1) % 4
		GraphicsProfiles.apply(self, lv)
		GraphicsProfiles.save(lv)
		_show_toast("Graficos: %s   (F9 para cambiar)" % GraphicsProfiles.NAMES[lv])
	elif event.is_action_pressed("weather"):
		_show_toast("Clima: %s   (C para cambiar)" % weather.next_state())
	elif event.is_action_pressed("respawn"):
		if in_plane:
			_respawn_plane()
		else:
			_respawn_car()
	elif event.is_action_pressed("vehicle") and not in_plane:
		_cycle_vehicle()
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		if gps != null and gps.is_map_open():
			return
		if interiors != null and interiors._menu_open:
			interiors.close_service_menu()
		elif pause_menu != null:
			pause_menu.toggle()
		else:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		if (pause_menu == null or not pause_menu.is_open) and (interiors == null or not interiors._menu_open):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ---------------------------------------------------------------- pantalla de carga
func _pantalla_carga() -> void:
	_carga = LoadingScreen.new()
	add_child(_carga)

func _aviso(texto: String) -> void:
	if _carga != null:
		_carga.set_status_from_text(texto)
	await get_tree().process_frame
	await get_tree().process_frame

# ---------------------------------------------------------------- datos
func _load_data() -> bool:
	var f := FileAccess.open("res://data/map.json", FileAccess.READ)
	if f == null:
		push_error("No se encontro res://data/map.json")
		return false
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("map.json invalido")
		return false
	data = parsed
	return true

func _v2(p) -> Vector2:
	return Vector2(p[0], p[1])

func _build_nets() -> void:
	for r in data["roads"]:
		var pts: Array = []
		for p in r["pts"]:
			pts.append(_v2(p))
		var kind: String = r["type"]
		var hw: float = float(r["w"]) * 0.5
		if kind in VEH_TYPES:
			net_veh.add_polyline(pts, hw)
			net_walk.add_polyline(pts, hw)
		else:
			net_walk.add_polyline(pts, -1.0)

# ---------------------------------------------------------------- actores
func _spawn_actors() -> void:
	Traffic.glb_preloaded_count = 0
	Traffic.glb_lazy_count = 0
	var best := 0.0
	var pos := Vector2.ZERO
	var dir := Vector2(1, 0)
	for pass_i in range(2):
		for r in data["roads"]:
			if pass_i == 0 and r["type"] != "tertiary":
				continue
			var pts: Array = r["pts"]
			for i in range(pts.size() - 1):
				var a := _v2(pts[i])
				var b := _v2(pts[i + 1])
				var l := a.distance_to(b)
				if l > best:
					best = l
					pos = (a + b) * 0.5
					dir = (b - a).normalized()
		if best > 0.0:
			break
	_load_stations()
	if stations.size() > 0:
		var s0: Dictionary = stations[0]
		pos = Vector2(float(s0["x"]), float(s0["z"]))
		var yw := deg_to_rad(float(s0["yaw_deg"]))
		dir = Vector2(-sin(yw), -cos(yw))
	car = PlayerCar.new()
	car.position = Vector3(pos.x, Ground.h(pos.x, pos.y) + 0.6, pos.y)
	car.rotation.y = atan2(-dir.x, -dir.y)
	add_child(car)
	player = PlayerChar.new()
	var pp := pos - dir * 4.0      # sobre la calle, detras del carro (al lado quedaba dentro de una casa)
	player.position = Vector3(pp.x, Ground.h(pp.x, pp.y) + 1.0, pp.y)
	add_child(player)
	player.died.connect(_on_player_died)
	rig = ChaseCam.new()
	add_child(rig)
	if rig.cam != null:
		rig.cam.current = false
	rig.set_target(player)
	rig.yaw = car.rotation.y
	focus_node = Node3D.new()
	focus_node.position = player.position
	add_child(focus_node)
	_spawn_plane(pos, dir)
	Pedestrian.car_ref = car
	Pedestrian.world_ref = self
	# trafico
	var used: Array = []
	var tries := 0
	while traffic.size() < 38 and tries < 400:
		tries += 1
		var k := net_veh.random_key(rng)
		var p := net_veh.pos(k)
		if p.distance_to(pos) < 40.0:
			continue
		var ok := true
		for q in used:
			if (q as Vector2).distance_to(p) < 25.0:
				ok = false
				break
		if not ok:
			continue
		used.append(p)
		var t := Traffic.new()
		t.focus = focus_node
		add_child(t)
		var is_bus := traffic.size() % 8 == 3
		var taxi := (not is_bus) and rng.randf() < 0.25
		var col: Color = Color(0.97, 0.78, 0.08) if taxi else CAR_COLORS[rng.randi() % CAR_COLORS.size()]
		if is_bus:
			col = [Color(0.78, 0.14, 0.10), Color(0.86, 0.32, 0.10), Color(0.74, 0.12, 0.14)][rng.randi() % 3]
		var mid := "" if is_bus else VehicleModels.pick_traffic(rng, taxi)
		t.setup(net_veh, k, rng, col, taxi, is_bus, mid)
		traffic.append(t)
	var obst: Array = [player, car, plane]
	obst.append_array(traffic)
	for t in traffic:
		(t as Traffic).obstacles = obst
	# peatones
	var ped_count := 120 if OS.has_feature("android") else 260
	for i in range(ped_count):
		var k := net_walk.random_key(rng)
		var ped := Pedestrian.new()
		ped.focus = focus_node
		add_child(ped)
		ped.setup(net_walk, k, rng)
		peds.append(ped)

func _toggle_car() -> void:
	if player == null or car == null or player.dead or in_plane or car.rider.busy:
		return
	if in_car:
		var fast: bool = absf(car.speed) > 3.0
		in_car = false
		car.set_driving(false)
		var spot := _exit_spot()
		var left: bool = (car.global_transform.affine_inverse() * spot).x < -0.5
		if fast or car.model_id == "moto" or not left:
			_finish_exit(spot)
		else:
			car.speed = 0.0
			car.rider.leave(func(): _finish_exit(_exit_spot()))
	elif player.visible and player.global_position.distance_to(car.global_position) < 6.0:
		in_car = true
		player.visible = false
		player.process_mode = Node.PROCESS_MODE_DISABLED
		rig.set_target(car)
		car.speed = 0.0
		car.rider.enter(car.model_id, func(): car.set_driving(true))

func _finish_exit(spot: Vector3) -> void:
	player.global_position = spot
	player.velocity = Vector3.ZERO
	player.visible = true
	player.process_mode = Node.PROCESS_MODE_INHERIT
	rig.set_target(player)

## Lugar libre para bajarse: izquierda, derecha, atras, adelante; si no hay, encima del carro.
func _exit_spot(veh: Node3D = null, side := 2.0, back := 3.4) -> Vector3:
	if veh == null:
		veh = car
	var space := veh.get_world_3d().direct_space_state
	var from := veh.global_position + Vector3(0, 1.0, 0)
	var b := veh.global_transform.basis
	var body := CapsuleShape3D.new()
	body.radius = 0.4
	body.height = 1.7
	for off in [-b.x * side, b.x * side, b.z * back, -b.z * back]:
		var to: Vector3 = from + off
		var ray := PhysicsRayQueryParameters3D.create(from, to)
		ray.exclude = [veh.get_rid()]
		if not space.intersect_ray(ray).is_empty():
			continue
		to.y = maxf(to.y, Ground.h(to.x, to.z) + 1.1)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = body
		q.transform = Transform3D(Basis(), to)
		q.exclude = [veh.get_rid()]
		if space.intersect_shape(q, 1).is_empty():
			return to - Vector3(0, 0.8, 0)
	return veh.global_position + Vector3(0, 2.2, 0)

func _cycle_vehicle() -> void:
	var order: Array = VehicleModels.PLAYER_ORDER
	var i := order.find(car.model_id)
	var tries := 0
	while tries < order.size():
		i = (i + 1) % order.size()
		tries += 1
		if VehicleModels.available(order[i]):
			car.set_model(order[i])
			_show_toast("Vehiculo: %s   (V para cambiar)" % VehicleModels.display_name(order[i]))
			return
	_show_toast("No se encontraron modelos en res://models/cars/")

func _respawn_car() -> void:
	_repair_car_fee()
	if in_car:
		car.rotation = Vector3(0, car.rotation.y, 0)
		car.global_position += Vector3(0, 0.5, 0)
	else:
		# el carro vuelve al punto de calle mas cercano, nunca dentro de una casa
		var me := Vector2(player.global_position.x, player.global_position.z)
		var best := me
		var bd := 1e9
		for k in net_veh.nodes:
			var q: Vector2 = net_veh.pos(k)
			var d := q.distance_to(me)
			if d < bd and d > 3.0:
				bd = d
				best = q
		car.global_position = Vector3(best.x, Ground.h(best.x, best.y) + 0.6, best.y)
		car.rotation = Vector3(0, rig.yaw, 0)
		car.speed = 0.0
		car.vel = Vector3.ZERO

# ---------------------------------------------------------------- recorrido por las fotos
func _load_stations() -> void:
	if not FileAccess.file_exists("res://data/recorrido.json"):
		return
	var p = JSON.parse_string(FileAccess.get_file_as_string("res://data/recorrido.json"))
	if typeof(p) == TYPE_ARRAY:
		stations = p

func _goto_station(step: int) -> void:
	if stations.is_empty() or in_plane:
		return
	if interiors != null and interiors.in_interior:
		interiors.exit_interior(true)
	if in_car:
		_toggle_car()
	st_idx = posmod(st_idx + step, stations.size())
	var s: Dictionary = stations[st_idx]
	var x := float(s["x"])
	var z := float(s["z"])
	if terrain != null:
		terrain.ensure_area_loaded(Vector2(x, z), 2)
	if city != null:
		city.ensure_area_loaded(Vector2(x, z), 1)
	player.global_position = Vector3(x, Ground.h(x, z) + 1.0, z)
	player.velocity = Vector3.ZERO
	rig.yaw = deg_to_rad(float(s["yaw_deg"]))
	rig.elevation = 0.12
	rig._idle = 0.0
	_show_toast("Estacion %d/%d  -  %s   (fotos %s)" % [st_idx + 1, stations.size(), s["name"], s["fotos"]])

# ---------------------------------------------------------------- F4: visitar lugares
var place_idx := -1

func _goto_place() -> void:
	var list: Array = data.get("places", []).filter(func(p): return p["name"] != "")
	if list.is_empty() or in_plane:
		return
	if interiors != null and interiors.in_interior:
		interiors.exit_interior(true)
	if in_car:
		_toggle_car()
	place_idx = (place_idx + 1) % list.size()
	var p: Dictionary = list[place_idx]
	var c := Vector2.ZERO
	for q in p["pts"]:
		c += _v2(q)
	c /= p["pts"].size()
	# pararse en la calle mas cercana y mirar al lugar
	var best := c
	var bd := 1e9
	for k in net_walk.nodes:
		var q: Vector2 = net_walk.pos(k)
		var d := q.distance_to(c)
		if d < bd and d > 14.0:
			bd = d
			best = q
	if terrain != null:
		terrain.ensure_area_loaded(best, 2)
	if city != null:
		city.ensure_area_loaded(best, 1)
	player.global_position = Vector3(best.x, Ground.h(best.x, best.y) + 1.0, best.y)
	player.velocity = Vector3.ZERO
	var to := (c - best).normalized()
	rig.yaw = atan2(-to.x, -to.y)
	rig.elevation = 0.25
	rig._idle = 0.0
	_show_toast("Lugar %d/%d  -  %s   (F4 siguiente)" % [place_idx + 1, list.size(), p["name"]])

# ---------------------------------------------------------------- muerte -> Hospital Civil
func _on_player_died() -> void:
	if _dying:
		return
	_dying = true
	if stats != null:
		stats.times_wasted += 1
	if interiors != null and interiors.in_interior:
		interiors.exit_interior(true)
	hud.show_wasted(true)
	await get_tree().create_timer(3.4).timeout
	await hud.fade_to(1.0, 0.8).finished
	var spot := _hospital_spot()
	player.global_position = Vector3(spot.x, Ground.h(spot.x, spot.y) + 1.0, spot.y)
	player.velocity = Vector3.ZERO
	var out: Vector2 = city.hospital_out if city.hospital_out != Vector2.ZERO else Vector2(0, 1)
	rig.yaw = atan2(-out.x, -out.y)               # sale del hospital mirando a la calle
	rig.elevation = 0.2
	rig._idle = 0.0
	player.revive()
	player.model.rotation.y = rig.yaw
	Pedestrian.calm_all()
	wanted.clear()
	missions.fail_external("Misión fallida: te derribaron.")
	hud.show_wasted(false)
	await get_tree().create_timer(0.7).timeout
	hud.fade_to(0.0, 1.2)
	_show_toast("Despertaste en el Hospital Civil.  Ya estas recuperado.")
	_dying = false

## Punto de la calle, justo afuera del porton del Hospital Civil.
func _hospital_spot() -> Vector2:
	if city.hospital_exit != Vector2.INF and not city.point_in_building(city.hospital_exit):
		return city.hospital_exit
	var list: Array = data.get("places", []).filter(func(p): return p["kind"] == "hospital")
	for p in list:
		if String(p["name"]).to_lower().contains("civil"):
			list = [p]
			break
	if list.is_empty():
		return Vector2(player.global_position.x, player.global_position.z)
	var c := Vector2.ZERO
	for q in list[0]["pts"]:
		c += _v2(q)
	c /= list[0]["pts"].size()
	var best := c
	var bd := 1e9
	for k in net_walk.nodes:
		var q: Vector2 = net_walk.pos(k)
		var d := q.distance_to(c)
		if d < bd and d > 14.0:
			bd = d
			best = q
	return best

# ---------------------------------------------------------------- avioneta
const RUNWAY_A := Vector2(922.0, -1720.0)    # Avenida Aranda, extremo alto (la pista baja ~5 % hacia B)
const RUNWAY_B := Vector2(827.0, -1372.0)    # extremo bajo; la avenida sigue mas de 300 m despues

## Quien manejas ahora: la avioneta, el carro o Gilberto a pie.
func actor() -> Node3D:
	if in_plane and plane != null:
		return plane
	return car if in_car else player

## true si vas dentro de un vehiculo (carro o avioneta).
func in_veh() -> bool:
	return in_car or in_plane

func _spawn_plane(fallback_pos: Vector2, fallback_dir: Vector2) -> void:
	var a := RUNWAY_A
	var u := (RUNWAY_B - RUNWAY_A).normalized()
	var near := 1e9
	for k in net_veh.nodes:
		near = minf(near, (net_veh.pos(k) as Vector2).distance_to(a))
	if near > 25.0:                      # el mapa cambio: se usa la calle donde empiezas
		a = fallback_pos + fallback_dir * 6.0
		u = fallback_dir
	var p := a + u * 25.0
	plane = PlayerPlane.new()
	plane.world = self
	add_child(plane)
	plane.place(Vector3(p.x, Ground.h(p.x, p.y) + 0.05, p.y), atan2(-u.x, -u.y))
	plane.crashed.connect(_on_plane_crashed)

func _use_pressed() -> void:
	if interiors != null and interiors.try_interact():
		return
	if in_plane:
		_exit_plane()
	elif in_car:
		_toggle_car()
	elif player != null and not player.dead:
		var dp: float = player.global_position.distance_to(plane.global_position) if plane != null else 1e9
		if dp < 8.0 and dp < player.global_position.distance_to(car.global_position):
			_enter_plane()
		else:
			_toggle_car()

func _enter_plane() -> void:
	if plane.wrecked:
		_show_toast("La avioneta esta destrozada; vuelve a su pista en unos segundos")
		return
	in_plane = true
	plane.set_driving(true)
	player.visible = false
	player.process_mode = Node.PROCESS_MODE_DISABLED
	_plane_layers = [player.collision_layer, player.collision_mask]
	player.collision_layer = 0
	player.collision_mask = 0
	rig.set_target(plane)
	_show_toast("AVIONETA   Shift / Ctrl = potencia   W / S = nariz   A / D = girar\nEspacio = freno   E = bajar (detenida)   I = invertir W/S   R = volver a la pista")

func _exit_plane() -> void:
	if not (plane.on_ground and plane.speed < 5.0):
		_show_toast("Aterriza y detente para bajar  (E)")
		return
	in_plane = false
	plane.set_driving(false)
	player.collision_layer = int(_plane_layers[0])
	player.collision_mask = int(_plane_layers[1])
	player.global_position = _exit_spot(plane, 2.4, 4.4)
	player.velocity = Vector3.ZERO
	player.visible = true
	player.process_mode = Node.PROCESS_MODE_INHERIT
	rig.set_target(player)

func _on_plane_crashed(impact: float) -> void:
	if not in_plane:
		return
	in_plane = false
	player.collision_layer = int(_plane_layers[0])
	player.collision_mask = int(_plane_layers[1])
	# Gilberto queda en la calle caminable mas cercana (nunca dentro de una casa)
	var me := Vector2(plane.global_position.x, plane.global_position.z)
	var best := me
	var bd := 1e9
	for k in net_walk.nodes:
		var q: Vector2 = net_walk.pos(k)
		var d := q.distance_to(me)
		if d < bd:
			bd = d
			best = q
	if terrain != null:
		terrain.ensure_area_loaded(best, 2)
	if city != null:
		city.ensure_area_loaded(best, 1)
	player.global_position = Vector3(best.x, Ground.h(best.x, best.y) + 1.0, best.y)
	player.velocity = Vector3.ZERO
	player.visible = true
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.take_damage(clampf((impact - 6.0) * 14.0, 25.0, 220.0), plane.global_position)
	_show_toast("¡Te estrellaste!")
	await get_tree().create_timer(1.8).timeout       # la camara se queda un momento en los restos
	if not in_plane:
		rig.set_target(player)

## P = ir a donde esta la avioneta.
func _goto_plane() -> void:
	if player == null or plane == null or player.dead:
		return
	if interiors != null and interiors.in_interior:
		interiors.exit_interior(true)
	if in_plane:
		_show_toast("Ya estas en la avioneta")
		return
	if in_car:
		_toggle_car()
	var spot := _exit_spot(plane, 3.0, 5.5)
	if terrain != null:
		terrain.ensure_area_loaded(Vector2(spot.x, spot.z), 2)
	if city != null:
		city.ensure_area_loaded(Vector2(spot.x, spot.z), 1)
	player.global_position = spot
	player.velocity = Vector3.ZERO
	var to := plane.global_position - spot
	rig.yaw = atan2(-to.x, -to.z)
	rig.elevation = 0.2
	rig._idle = 0.0
	_show_toast("Avioneta: acercate y presiona E para subir  (si esta destrozada vuelve sola a su pista)")

## R en vuelo: solo con la avioneta quieta en tierra, la devuelve al inicio de la pista.
func _respawn_plane() -> void:
	if plane.on_ground and plane.speed < 3.0:
		plane.reset_home()
		plane.set_driving(true)
		_show_toast("Avioneta devuelta al inicio de la pista")
	else:
		_show_toast("R solo funciona con la avioneta detenida en tierra")

func _show_toast(t: String) -> void:
	if hud != null:
		var tag := "PASTO"
		var col := UITheme.COL_ACCENT
		var low := t.to_lower()
		if "guardad" in low or "cargad" in low:
			tag = "GUARDADO"
			col = UITheme.COL_SUCCESS
		elif "barrio" in low:
			tag = "DESCUBRIMIENTO"
			col = UITheme.COL_GOLD
		elif "clima" in low or "hora" in low:
			tag = "AMBIENTE"
			col = Color(0.38, 0.76, 0.98)
		elif "vehiculo" in low or "vehículo" in low or "avioneta" in low:
			tag = "TRANSPORTE"
			col = UITheme.COL_ACCENT
		elif "grafic" in low or "gráfic" in low:
			tag = "GRÁFICOS"
			col = Color(0.70, 0.56, 0.98)
		hud.push_notification(t, tag, col)
		return
	if toast == null:
		var cl := CanvasLayer.new()
		add_child(cl)
		toast = Label.new()
		toast.position = Vector2(20, 210)
		toast.add_theme_font_size_override("font_size", 22)
		toast.add_theme_color_override("font_outline_color", Color.BLACK)
		toast.add_theme_constant_override("outline_size", 8)
		cl.add_child(toast)
	toast.text = t
	toast.visible = true
	toast_t = 5.0

func _process(delta: float) -> void:
	if OS.has_feature("android") and listo and _android_frames < 5:
		_android_frames += 1
		print("[world] android_live_frame=%d fps=%.1f" % [_android_frames, Engine.get_frames_per_second()])
	if focus_node != null and player != null:
		if interiors != null and interiors.in_interior:
			focus_node.global_position = interiors.return_pos
		else:
			focus_node.global_position = actor().global_position
	if in_plane and plane != null:
		player.global_position = plane.global_position      # el jugador va dentro: peatones y trafico lo siguen
	if toast != null and toast.visible:
		toast_t -= delta
		if toast_t <= 0.0:
			toast.visible = false

# ---------------------------------------------------------------- reparacion, explosiones, caidas
func _repair_car_fee() -> void:
	if car.damage.health >= car.damage.max_health - 1.0 and not car.damage.wrecked:
		return
	var fee := int(clampf((100.0 - car.damage.health) * 1500.0, 20000.0, 150000.0))
	fee = mini(fee, maxi(wallet.cash, 0))
	wallet.add_cash(-fee)
	car.damage.repair()
	_show_toast("Vehículo reparado en el taller.  -%s" % Wallet.fmt(fee))

## Explosion de un carro: lastima (o noquea) a quien este cerca.
func explosion_at(pos: Vector3, radius: float) -> void:
	if player != null and not in_veh() and not player.dead:
		var d := player.global_position.distance_to(pos)
		if d < radius:
			player.take_damage(70.0 * (1.0 - d / radius), pos)
	if in_car and car.global_position.distance_to(pos) < radius and not car.damage.wrecked:
		car.damage.damage(30.0)
	for p in Pedestrian.active:
		var ped := p as Pedestrian
		if ped != null and ped.can_be_hit() and ped.global_position.distance_to(pos) < radius:
			var away: Vector3 = ped.global_position - pos
			ped.hit_by_car(away.normalized() * 8.0, 14.0, false)
	if wanted.level > 0 or pos.distance_to(actor().global_position) < 40.0:
		wanted.add_heat(12.0)

func _on_car_exploded(pos: Vector3) -> void:
	explosion_at(pos, 8.0)
	wanted.add_heat(18.0)
	if in_car:
		var was_moto: bool = car.model_id == "moto"
		car.speed = 0.0
		_toggle_car_forced()
		player.take_damage(55.0, pos)
		_show_toast("¡Tu vehículo explotó!   R = reparar en el taller")
		missions.fail_external("Misión fallida: destruiste el vehículo.")

func _toggle_car_forced() -> void:
	if not in_car:
		return
	in_car = false
	car.set_driving(false)
	var spot := _exit_spot()
	_finish_exit(spot)
	car.rider.hide_rider()

func moto_crash(impact: float) -> void:
	if not in_car:
		return
	car.speed = 0.0
	car.vel = Vector3.ZERO
	_toggle_car_forced()
	player.take_damage(clampf(impact * 3.0, 10.0, 70.0), car.global_position)
	_show_toast("¡Te caíste de la moto!")

# ---------------------------------------------------------------- arresto
func _station_spot() -> Vector2:
	var list: Array = data.get("places", []).filter(func(p): return p["kind"] == "police")
	var me := Vector2(player.global_position.x, player.global_position.z)
	var best_c := Vector2.ZERO
	var bd := 1e18
	for p in list:
		var c := Vector2.ZERO
		for q in p["pts"]:
			c += _v2(q)
		c /= p["pts"].size()
		if c.distance_to(me) < bd:
			bd = c.distance_to(me)
			best_c = c
	if list.is_empty():
		return me
	var best := best_c
	var b2 := 1e9
	for k in net_walk.nodes:
		var q: Vector2 = net_walk.pos(k)
		var d := q.distance_to(best_c)
		if d < b2 and d > 12.0:
			b2 = d
			best = q
	return best

func arrest_player() -> void:
	if _dying:
		return
	_dying = true
	if stats != null:
		stats.arrests += 1
	if interiors != null and interiors.in_interior:
		interiors.exit_interior(true)
	missions.fail_external("Misión fallida: te arrestaron.")
	hud.set_wasted_text("ARRESTADO", "Te llevan a la estación de policía...")
	hud.show_wasted(true)
	player.set_physics_process(false)
	await get_tree().create_timer(3.0).timeout
	await hud.fade_to(1.0, 0.8).finished
	if in_car:
		car.speed = 0.0
		_toggle_car_forced()
	var fine := int(clampf(wallet.cash * 0.08, 30000.0, 400000.0))
	fine = mini(fine, maxi(wallet.cash, 0))
	wallet.add_cash(-fine)
	var spot := _station_spot()
	player.global_position = Vector3(spot.x, Ground.h(spot.x, spot.y) + 1.0, spot.y)
	player.velocity = Vector3.ZERO
	player.set_physics_process(true)
	Pedestrian.calm_all()
	wanted.finished_arrest()
	hud.show_wasted(false)
	hud.set_wasted_text("TE DERRIBARON", "Te llevan al Hospital Civil...")
	await get_tree().create_timer(0.7).timeout
	hud.fade_to(0.0, 1.2)
	_show_toast("Te soltaron en la estación.  Multa: %s" % Wallet.fmt(fine))
	_dying = false
