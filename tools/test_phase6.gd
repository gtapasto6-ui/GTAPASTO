extends SceneTree
## GTA PASTO — Suite de integracion Fase 6 (ejecutable en Godot 4.3+).
## Uso:
##   godot --path . --rendering-driver opengl3 -s res://tools/test_phase6.gd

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
	print("[test_phase6] Mundo cargado en %d ms" % (Time.get_ticks_msec() - t0))

	# 1) Verificar cableado de los 15 sistemas integrados
	_check(w.sectors != null, "SectorManager inicializado")
	_check(w.stats != null, "PlayerStats inicializado")
	_check(w.reputation != null, "ReputationSystem inicializado")
	_check(w.dialogue != null, "NPCDialogue inicializado")
	_check(w.interiors != null, "InteriorManager inicializado")
	_check(w.ai_director != null, "AIDirector inicializado")
	_check(w.story != null, "StoryMissions inicializado")
	_check(w.pause_menu != null, "PauseMenu inicializado")
	_check(w.touch_controls != null, "TouchControls inicializado")
	_check(w.missions != null and w.wanted != null and w.weather != null and w.daynight != null and w.hud != null and w.gps != null, "Sistemas base conectados")

	# 2) Probar los 6 tipos de interiores (geometria, colision, luz, menu y salida)
	var kinds := ["tienda", "restaurant", "pharmacy", "hospital", "bank", "workshop"]
	for k in kinds:
		var portal := {"id": "test_" + k, "name": "Test " + k, "kind": k, "barrio": "Nueva Aranda", "pos": Vector2.ZERO}
		var before_pos: Vector3 = w.player.global_position
		w.interiors.enter_interior(portal)
		await process_frame
		var has_room: bool = w.interiors._room != null
		var cols: int = w.interiors._room.find_children("*", "StaticBody3D", true, false).size() if has_room else 0
		var lights: int = w.interiors._room.find_children("*", "OmniLight3D", true, false).size() if has_room else 0
		w.interiors._open_service_menu()
		await process_frame
		var menu_ok: bool = w.interiors._menu_open and w.interiors._menu_vbox.get_child_count() >= 2
		w.interiors.close_service_menu()
		w.interiors.exit_interior(true)
		await process_frame
		var restored: bool = w.player.global_position.distance_to(before_pos) < 0.05 and not w.interiors.in_interior
		_check(has_room and cols >= 6 and lights >= 1 and menu_ok and restored, "Interior '%s' funcional (col=%d, luces=%d)" % [k, cols, lights])

	# 3) Economia, inventario, reputacion y dialogo contextual
	var cash0: int = w.wallet.cash
	w.player.health = 50.0
	var bought: bool = w.stats.buy_item("empanada", 1.0)
	var used: bool = w.stats.use_item("empanada")
	_check(bought and used and w.wallet.cash < cash0 and w.player.health > 50.0, "Compra y uso de Empanada Pastusa funcional")
	w.reputation.add_barrio("Nueva Aranda", 50.0)
	_check(w.reputation.price_multiplier("Nueva Aranda") < 1.0, "Reputacion alta aplica descuento en el barrio")
	var greet: String = w.dialogue.shop_greeting("tienda", "Nueva Aranda")
	_check(greet.length() > 15, "NPCDialogue genera saludo contextual offline")

	# 4) IA Urbana y respuesta al clima
	w.weather.set_state(WeatherSystem.State.HEAVY_RAIN, true)
	w.ai_director._evaluate_city_state()
	_check(w.ai_director.ped_speed_mult > 1.0 and w.ai_director.traffic_speed_mult < 1.0, "AIDirector adapta peatones y trafico a lluvia intensa")

	# 5) Guardado, carga y resistencia a archivos corruptos
	var tmp_save := "user://pasto_test_phase6.json"
	w.wallet.set_cash(1234567)
	w.story.step_idx = 2
	var saved: bool = SaveSystem.save_game(w, tmp_save)
	w.wallet.set_cash(500)
	w.story.step_idx = 0
	var loaded: bool = SaveSystem.load_game(w, tmp_save)
	_check(saved and loaded and w.wallet.cash == 1234567 and w.story.step_idx == 2, "SaveSystem guarda y restaura estado completo")
	_check(not SaveSystem.validate_save_dict({}), "SaveSystem rechaza diccionario vacio")
	_check(not SaveSystem.validate_save_dict({"version": 99, "player": {"x": 0, "z": 0}}), "SaveSystem rechaza version incompatible")
	_check(not SaveSystem.validate_save_dict({"version": 1, "player": {"x": NAN, "z": 0}}), "SaveSystem rechaza coordenadas NaN")

	# 6) Menu de pausa y controles tactiles
	w.pause_menu.open_menu()
	var paused_ok: bool = w.pause_menu.is_open and paused
	w.pause_menu.close_menu()
	_check(paused_ok and not paused, "PauseMenu pausa y reanuda limpiamente")
	w.touch_controls.set_enabled(true)
	_check(w.touch_controls.enabled and w.touch_controls.visible, "TouchControls se activa correctamente")

	# 7) Perfiles graficos BAJO..ULTRA
	for lv in range(4):
		GraphicsProfiles.apply(w, lv)
	_check(GraphicsProfiles.level == 3, "GraphicsProfiles aplica BAJO/MEDIO/ALTO/ULTRA sin errores")

	print("[test_phase6] Finalizado: %d fallos." % _fails.size())
	quit(0 if _fails.is_empty() else 1)
