extends SceneTree
## Prueba sin pantalla de la avioneta: despegue, ascenso, giro, perdida. Uso:
##  godot --headless --fixed-fps 120 --path . -s res://tools/plane_test.gd
var w
var t := 0.0
func _log(tag: String) -> void:
	var p = w.plane
	print("%s t=%5.1f pos=(%.0f,%.0f,%.0f) v=%.1f km/h=%d agl=%.1f gnd=%s thr=%.2f pit=%.1f roll=%.0f yaw=%.0f stall=%s wreck=%s" % [tag, t, p.global_position.x, p.global_position.y, p.global_position.z, p.speed, p.kmh(), p.agl, str(p.on_ground), p.throttle, rad_to_deg(p.pitch), rad_to_deg(p.roll), rad_to_deg(p.yaw), str(p.stalled), str(p.wrecked)])
func _step(sec: float, every := 1.0, tag := "") -> void:
	var n := int(sec * 120.0)
	var acc := 0.0
	for i in n:
		await physics_frame
		t += 1.0 / 120.0
		acc += 1.0 / 120.0
		if acc >= every:
			acc = 0.0
			_log(tag)
		if w.plane.wrecked:
			_log("WRECK")
			return
func _initialize() -> void:
	w = load("res://main.tscn").instantiate()
	root.add_child(w)
	while not w.listo:
		await process_frame
	print("MUNDO LISTO")
	root.disable_3d = true
	w.hud.visible = false
	await create_timer(0.5).timeout
	_log("PARKED")
	w._goto_plane()
	await physics_frame
	w._use_pressed()
	print("in_plane=", w.in_plane)
	# --- despegue
	Input.action_press("throttle_up")
	await _step(2.4, 0.8, "TAXI ")
	Input.action_release("throttle_up")
	await _step(8.0, 2.0, "ROLL ")
	# --- aterrizaje de prueba sobre la avenida
	Input.action_release("throttle_up")
	var p = w.plane
	var gx := 907.0
	var gz := -1666.0
	p.global_position = Vector3(gx, Ground.h(gx, gz) + 5.0, gz)
	p.yaw = deg_to_rad(165.0)
	p.pitch = 0.02
	p.roll = 0.0
	p.throttle = 0.0
	var f: Vector3 = Vector3(-sin(p.yaw), 0.0, -cos(p.yaw))
	p.vel = f * 34.0
	p.speed = p.vel.length()
	await _step(14.0, 1.0, "LAND ")
	Input.action_press("jump")
	await _step(6.0, 1.0, "BRAKE")
	Input.action_release("jump")
	print("FIN")
	quit()
