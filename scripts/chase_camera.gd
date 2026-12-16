class_name ChaseCam
extends Node3D
## Camara en tercera persona: mouse para orbitar; en el carro se recentra sola detras.

var yaw := 0.0
var elevation := 0.32
var sens_mult := 1.0
var arm: SpringArm3D
var cam: Camera3D
var target: Node3D
var _idle := 0.0
var _pos := Vector3.ZERO
var _first := true

func _ready() -> void:
	arm = SpringArm3D.new()
	arm.spring_length = 7.0
	arm.margin = 0.3
	add_child(arm)
	cam = Camera3D.new()
	cam.near = 0.1
	cam.far = 26000.0
	cam.fov = 70.0
	cam.current = true
	arm.add_child(cam)

func set_target(t: Node3D) -> void:
	target = t
	arm.clear_excluded_objects()
	if t is CollisionObject3D:
		arm.add_excluded_object(t.get_rid())
	arm.spring_length = 13.0 if "is_plane" in t else (5.4 if "driving" in t else 2.8)
	arm.position.x = 0.0 if "driving" in t else 0.35
	if "driving" in t:
		yaw = t.rotation.y
	_idle = 2.0

func snap_to_target(indoor := false) -> void:
	if target == null:
		return
	var is_plane: bool = "is_plane" in target
	_pos = target.global_position + Vector3(0, 2.4 if is_plane else 1.35, 0)
	global_position = _pos
	_first = false
	if not is_plane and not ("driving" in target):
		arm.spring_length = 2.1 if indoor else 2.8

func set_sensitivity(s: float) -> void:
	sens_mult = clampf(s, 0.3, 2.5)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.003 * sens_mult
		elevation = clampf(elevation + event.relative.y * 0.003 * sens_mult, 0.05, 1.3)
		_idle = 0.0
	elif event is InputEventScreenDrag:
		yaw -= event.relative.x * 0.005 * sens_mult
		elevation = clampf(elevation + event.relative.y * 0.005 * sens_mult, 0.05, 1.3)
		_idle = 0.0

func _process(delta: float) -> void:
	if target == null:
		return
	var spd_now: float = absf(target.speed) if "speed" in target else 0.0
	var is_plane: bool = "is_plane" in target
	var focus := target.global_position + Vector3(0, 2.4 if is_plane else 1.35, 0)
	if _first:
		_pos = focus
		_first = false
	_pos = _pos.lerp(focus, 1.0 - exp(-(60.0 if is_plane else (45.0 if spd_now > 3.0 else 16.0)) * delta))
	global_position = _pos
	_idle += delta
	var driving: bool = "driving" in target and target.driving
	var spd := 0.0
	if "speed" in target:
		spd = absf(target.speed)
	if "driving" in target and _idle > 0.8 and spd > 1.0:
		var heading: float = target.rotation.y
		if target.speed < 0.0:
			heading += PI
		yaw = lerp_angle(yaw, heading, 1.0 - exp(-4.5 * delta))
	if is_plane and _idle > 0.8:
		# en vuelo la camara se va para atras siguiendo el rumbo y la inclinacion de la nariz
		yaw = lerp_angle(yaw, target.rotation.y, 1.0 - exp(-3.5 * delta))
		elevation = lerpf(elevation, clampf(0.2 - target.pitch * 0.7, 0.05, 1.2), 1.0 - exp(-2.5 * delta))
	rotation = Vector3(-elevation, yaw, 0)
	var fov_t := 68.0 + clampf(spd / (70.0 if is_plane else 32.0), 0.0, 1.0) * 10.0 if driving else 70.0
	cam.fov = lerpf(cam.fov, fov_t, 4.0 * delta)
