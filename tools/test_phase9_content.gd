extends SceneTree
## Suite de pruebas Bloque F: Cierre de contenido GTA (Misiones + Streaming pinning, Economia sin duplicacion,
## 6 Interiores estables y Recuperacion de guardados antiguos/corruptos).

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
	print("=== TEST BLOQUE F: CIERRE CONTENIDO GTA ===")
	var scene: PackedScene = load("res://main.tscn")
	var w: Node = scene.instantiate()
	root.add_child(w)
	var guard := 0
	while not w.listo and guard < 2400:
		await process_frame
		guard += 1
	_check(w.listo, "Mundo inicializado correctamente")

	# 1. Misiones + SectorManager pinning
	w.story.step_idx = 1  # Capitulo 2: Hospital Civil (sector distante)
	w.story.start_current()
	var target_sec := SectorManager.world_to_sector(w.story.target_pos)
	var pins: Dictionary = w.sectors.pinned_sectors()
	_check(w.story.active and pins.has(target_sec), "StoryMission fija su sector destino en SectorManager.pinned_sectors() (%s)" % str(target_sec))

	# Recompensa sin duplicacion (doble llamada a _complete_current)
	var cash_before: int = w.wallet.cash
	var expected_reward: int = int(StoryMissions.CHAPTERS[1]["reward"])
	w.story._complete_current()
	w.story._complete_current()  # debe ser ignorada por guardia de re-entrada
	_check(w.wallet.cash == cash_before + expected_reward and w.story.step_idx == 2,
		"Recompensa de historia se paga exactamente una vez (+%d, sin duplicacion)" % expected_reward)

	# 2. Auditoria economica: banco (conservacion), compras y proteccion contra saldo negativo
	var total_wealth_0: int = w.wallet.cash + w.wallet.bank
	w.wallet.add_cash(-100000)
	w.wallet.add_bank(100000)
	_check(w.wallet.cash + w.wallet.bank == total_wealth_0, "Transferencia bancaria conserva patrimonio total exacto")

	var emp0: int = w.stats.item_count("empanada")
	var spent0: int = w.stats.total_spent
	var c0: int = w.wallet.cash
	var bought: bool = w.stats.buy_item("empanada", 1.0)
	_check(bought and w.stats.item_count("empanada") == emp0 + 1 and w.wallet.cash == c0 - 3500 and w.stats.total_spent == spent0 + 3500,
		"Compra de consumible descuenta exacto, suma inventario y registra total_spent")

	w.wallet.add_cash(-999999999)
	_check(w.wallet.cash == 0, "Wallet.set_cash impide saldos negativos (clamped a 0)")
	w.wallet.set_cash(Wallet.START_CASH)

	# 3. Estabilidad de los 6 tipos de interiores (entrar -> servicio -> salir)
	var kinds_tested := 0
	var kinds_ok := 0
	var tested_map: Dictionary = {}
	for kind in ["tienda", "restaurant", "pharmacy", "hospital", "bank", "workshop"]:
		var portal: Dictionary = {}
		for pr in w.interiors.portals:
			if String(pr["kind"]) == kind:
				portal = pr
				break
		if portal.is_empty():
			continue
		kinds_tested += 1
		var p2: Vector2 = portal["pos"]
		var ext_pos := Vector3(p2.x, Ground.h(p2.x, p2.y) + 0.5, p2.y)
		w.player.global_position = ext_pos
		w.rig.yaw = 0.75
		w.interiors.enter_interior(portal)
		await process_frame
		var inside_ok: bool = w.interiors.in_interior and w.interiors._room != null
		w.interiors._open_service_menu()
		var menu_ok: bool = w.interiors._menu_open and w.interiors._menu_vbox.get_child_count() >= 2
		w.interiors.exit_interior(true)
		await process_frame
		var exit_ok: bool = (not w.interiors.in_interior) and (w.interiors._room == null) and (w.player.global_position.distance_to(ext_pos) < 0.1)
		if inside_ok and menu_ok and exit_ok:
			kinds_ok += 1
			tested_map[kind] = true
	_check(kinds_tested == 6 and kinds_ok == 6, "Los 6 tipos de interiores entran, abren servicios y restauran exterior (%d/6)" % kinds_ok)

	# 4. Compatibilidad con guardado heredado (version=1 minimo sin bloques opcionales)
	var legacy_path := "user://test_legacy_save_f.json"
	var legacy_json := JSON.stringify({
		"version": 1,
		"player": {"x": -34.5, "z": -17.1},
		"wallet": {"cash": 450000, "bank": 900000}
	})
	var lf := FileAccess.open(legacy_path, FileAccess.WRITE)
	lf.store_string(legacy_json)
	lf.close()
	var loaded_legacy := SaveSystem.load_game(w, legacy_path)
	_check(loaded_legacy and w.wallet.cash == 450000 and w.wallet.bank == 900000,
		"Guardado heredado minimo (version=1 sin stats/car/story) carga limpiamente sin perder progreso")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(legacy_path))

	# 5. Recuperacion ante guardado principal corrupto usando respaldo .bak
	var real_save_bak := ""
	if FileAccess.file_exists(SaveSystem.SAVE_PATH):
		real_save_bak = FileAccess.get_file_as_string(SaveSystem.SAVE_PATH)
	w.wallet.set_cash(777000)
	SaveSystem.save_game(w)
	# Guardar una segunda vez para garantizar que SAVE_BAK contiene estado valido
	SaveSystem.save_game(w)
	# Corromper archivo principal
	var cf := FileAccess.open(SaveSystem.SAVE_PATH, FileAccess.WRITE)
	cf.store_string("{corrupto_json!!!")
	cf.close()
	w.wallet.set_cash(123)
	var recovered := SaveSystem.load_game(w)
	_check(recovered and w.wallet.cash == 777000, "Recuperacion automatica desde .bak.json ante archivo principal corrupto")
	# Restaurar guardado original del usuario si existia
	if real_save_bak != "":
		var rf := FileAccess.open(SaveSystem.SAVE_PATH, FileAccess.WRITE)
		rf.store_string(real_save_bak)
		rf.close()

	print("RESUMEN BLOQUE F: %d PASS, %d FAIL" % [ok, fail])
	quit(0 if fail == 0 else 1)
