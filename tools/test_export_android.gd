extends SceneTree
## Suite de pruebas Bloque E: Preparacion Android, ciclo de vida movil, controles tactiles y presets de exportacion.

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
	print("=== TEST BLOQUE E: ANDROID Y EXPORTACION ===")
	# 1. Configuracion de project.godot para multiplataforma + Android
	var stretch_mode := String(ProjectSettings.get_setting("display/window/stretch/mode", ""))
	var stretch_aspect := String(ProjectSettings.get_setting("display/window/stretch/aspect", ""))
	var r_desk := String(ProjectSettings.get_setting("rendering/renderer/rendering_method", ""))
	var r_mob := String(ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile", ""))
	_check(stretch_mode == "canvas_items" and stretch_aspect == "expand",
		"Escalado responsivo configurado (%s / %s)" % [stretch_mode, stretch_aspect])
	_check(r_desk == "gl_compatibility" and r_mob == "gl_compatibility",
		"Renderer unificado gl_compatibility en desktop y mobile")

	# 2. Plantilla de presets de exportacion (Linux, Windows, Android)
	var cf := ConfigFile.new()
	var err := cf.load("res://tools/export_presets.template.cfg")
	_check(err == OK, "tools/export_presets.template.cfg valido y parseable")
	if err == OK:
		var n0 := String(cf.get_value("preset.0", "name", ""))
		var n1 := String(cf.get_value("preset.1", "name", ""))
		var n2 := String(cf.get_value("preset.2", "name", ""))
		var pkg := String(cf.get_value("preset.2.options", "package/unique_name", ""))
		var arm64 := bool(cf.get_value("preset.2.options", "architectures/arm64-v8a", false))
		var inet := bool(cf.get_value("preset.2.options", "permissions/internet", true))
		_check(n0 == "Linux/X11" and n1 == "Windows Desktop" and n2 == "Android",
			"3 presets definidos: %s, %s, %s" % [n0, n1, n2])
		_check(pkg == "co.gtapasto.sanjuandepasto" and arm64 and not inet,
			"Android preset: arm64-v8a, paquete %s, offline (sin permiso internet)" % pkg)

	# 3. Instanciar mundo y validar TouchControls + ciclo de vida Android (pausa y boton atras)
	var scene: PackedScene = load("res://main.tscn")
	var w: Node = scene.instantiate()
	root.add_child(w)
	var guard := 0
	while not w.listo and guard < 2400:
		await process_frame
		guard += 1
	_check(w.listo, "Mundo cargado para pruebas de ciclo de vida movil")

	var tc: TouchControls = w.touch_controls
	_check(tc != null, "TouchControls instanciado en mundo")
	tc.set_enabled(true)
	_check(tc.enabled and tc.visible, "TouchControls activable en modo tactil")
	tc.set_enabled(false)

	# Simular paso a segundo plano Android (NOTIFICATION_APPLICATION_PAUSED)
	_check(not w.pause_menu.is_open, "Menu de pausa cerrado inicialmente")
	w.handle_mobile_lifecycle(Node.NOTIFICATION_APPLICATION_PAUSED)
	_check(w.pause_menu.is_open, "NOTIFICATION_APPLICATION_PAUSED abre menu de pausa de forma segura")

	# Simular boton fisico Atras de Android (NOTIFICATION_WM_GO_BACK_REQUEST)
	w.handle_mobile_lifecycle(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	_check(not w.pause_menu.is_open, "NOTIFICATION_WM_GO_BACK_REQUEST cierra menu de pausa y reanuda")

	# Verificar que el menu de pausa tiene control para activar controles tactiles
	_check(w.pause_menu._touch_chk != null, "Toggle de controles tactiles disponible en PauseMenu")

	print("RESUMEN BLOQUE E: %d PASS, %d FAIL" % [ok, fail])
	quit(0 if fail == 0 else 1)
