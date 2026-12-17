class_name Rider
extends Node3D
## Gilberto dentro del carro o sobre la moto (hijo de PlayerCar).

const LIB := "res://models/drive/drive_anims.res"
const SPEED := 2.0                 # las animaciones de subir/bajar duran 5 s: se reproducen al doble
const YAW := {"drive": PI, "enter": PI * 0.5, "exit": PI}
const ANCHOR := {"drive": Vector3(-0.01, 0.61, 0.0), "enter": Vector3(-0.15, 0.83, 1.85), "exit": Vector3(0.0, 0.83, 0.0)}
const EXIT_END := Vector3(1.89, 0.99, 0.2)
## cadera del conductor en cada carro (x izquierda, y altura, z adelante negativo)
const SEATS := {
	"taxi_spark": Vector3(-0.36, 0.66, 0.05), "mazda_demio": Vector3(-0.38, 0.60, 0.10),
	"kia_picanto": Vector3(-0.36, 0.55, 0.12), "kia_sportage": Vector3(-0.42, 0.78, 0.10),
	"toyota_prius": Vector3(-0.38, 0.60, 0.10), "chevrolet_onix": Vector3(-0.40, 0.66, 0.10),
}
const MOTO_HIPS := Vector3(0.0, 1.00, 0.24)

static var _scene_cache: Dictionary = {}
static var _src_lib: AnimationLibrary = null
static var _lib_cache: Dictionary = {}

var model_path := "res://models/gilberto.glb"   # otro .glb = otro conductor (los del trafico usan peatones)
var vehicle := "taxi_spark"
var busy := false                  # subiendo o bajando
var _body: Node3D
var _anim: AnimationPlayer
var _sk: Skeleton3D
var _clip := ""
var _done: Callable

func _ready() -> void:
	if not _scene_cache.has(model_path):
		_scene_cache[model_path] = load(model_path)
	var ps: PackedScene = _scene_cache[model_path]
	_body = ps.instantiate()
	add_child(_body)
	PedMaterials.solidify(_body)
	_anim = _body.find_children("*", "AnimationPlayer", true, false)[0]
	_sk = _body.find_children("*", "Skeleton3D", true, false)[0]
	var ref_name := "idle" if _anim.has_animation("idle") else "walk"
	var node_path := String(_anim.get_animation(ref_name).track_get_path(0)).get_slice(":", 0)
	var hips := _sk.get_bone_name(0)
	var ckey := "%s|%s" % [hips, node_path]
	if not _lib_cache.has(ckey):
		if _src_lib == null:
			_src_lib = load(LIB)
		var lib := AnimationLibrary.new()
		for n in _src_lib.get_animation_list():
			var a := FightAnims._retarget(_src_lib.get_animation(n), hips, node_path, _sk.get_bone_rest(0))
			a.loop_mode = Animation.LOOP_LINEAR if n == "drive" else Animation.LOOP_NONE
			if n == "drive":                # las piernas van aparte para que los pies no atraviesen el piso
				for i in range(a.get_track_count() - 1, -1, -1):
					var path := String(a.track_get_path(i))
					if path.ends_with("Leg") or path.ends_with("Foot") or path.ends_with("ToeBase"):
						a.remove_track(i)
			lib.add_animation(n, a)
		_lib_cache[ckey] = lib
	_anim.add_animation_library("car", _lib_cache[ckey])
	visible = false

func _play(clip: String) -> void:
	_clip = clip
	_anim.speed_scale = 1.0 if clip == "drive" else SPEED
	_anim.play("car/" + clip, 0.0)
	_anim.advance(0.0)
	_place()
	if clip == "drive":
		_fold_legs()

func _fold_legs() -> void:
	var seat: Vector3 = SEATS.get(vehicle, SEATS["taxi_spark"])
	for side in [["Left", -1.0], ["Right", 1.0]]:
		var n: String = side[0]
		var x: float = side[1]
		_reach(n + "UpLeg", n + "Leg", n + "Foot", Vector3(seat.x + 0.13 * x, seat.y - 0.22, seat.z - 0.55), Vector3(0.1 * x, 1.0, -0.3))
		_aim(n + "Foot", n + "ToeBase", Vector3(0.0, -0.25, -1.0))

## Sentado manejando (o en la pose de la moto).
func sit(id: String) -> void:
	vehicle = id
	busy = false
	visible = true
	if id == "moto":
		_moto_pose()
	else:
		_play("drive")

func enter(id: String, done: Callable) -> void:
	vehicle = id
	if id == "moto":
		sit(id)
		done.call()
		return
	busy = true
	visible = true
	_done = done
	_play("enter")

func leave(done: Callable) -> void:
	busy = true
	visible = true
	_done = done
	_play("exit")

func hide_rider() -> void:
	busy = false
	visible = false
	_clip = ""
	_anim.stop()

func _process(_d: float) -> void:
	if not visible or _clip == "" or vehicle == "moto":
		return
	_place()
	if busy and (not _anim.is_playing() or _anim.current_animation_position >= _anim.current_animation_length - 0.03):
		busy = false
		var f := _done
		if _clip == "enter":
			_play("drive")
		else:
			hide_rider()
		f.call()

## La cadera sentada cae en el asiento; de pie, los pies quedan en el piso.
func _place() -> void:
	var seat: Vector3 = SEATS.get(vehicle, SEATS["taxi_spark"])
	var yaw: float = YAW[_clip]
	var anchor: Vector3 = ANCHOR[_clip]
	var flat := Basis(Vector3.UP, yaw) * Vector3(anchor.x, 0.0, anchor.z)
	var sitting := 1.0
	if _clip != "drive":
		var hips_y := (_sk.global_transform * _sk.get_bone_global_pose(0).origin).y - global_position.y
		sitting = clampf((1.0 - hips_y) / (1.0 - anchor.y), 0.0, 1.0)
	_body.rotation = Vector3(0.0, yaw, 0.0)
	_body.position = Vector3(seat.x - flat.x, (seat.y - anchor.y) * sitting, seat.z - flat.z)

# ---------------------------------------------------------------- moto
func _bone(n: String) -> int:
	for i in _sk.get_bone_count():
		if _sk.get_bone_name(i).ends_with("_" + n) or _sk.get_bone_name(i).ends_with(":" + n):
			return i
	return -1

## Gira `bone` para que su hijo `child` apunte hacia `dir` (direccion en el espacio del vehiculo).
func _aim(bone: String, child: String, dir: Vector3) -> void:
	var b := _bone(bone)
	var c := _bone(child)
	var to_sk := (global_transform.affine_inverse() * _sk.global_transform).basis.orthonormalized().inverse()
	var pose := _sk.get_bone_global_pose(b)
	var cur := (_sk.get_bone_global_pose(c).origin - pose.origin).normalized()
	var want := (to_sk * dir).normalized()
	var q := Quaternion(cur, want) * pose.basis.get_rotation_quaternion()
	var parent := _sk.get_bone_global_pose(_sk.get_bone_parent(b)).basis.get_rotation_quaternion()
	_sk.set_bone_pose_rotation(b, parent.inverse() * q)

## Brazo o pierna: dos huesos que llegan al punto `target`, doblando hacia `pole`.
func _reach(a: String, b: String, c: String, target: Vector3, pole: Vector3) -> void:
	var inv := global_transform.affine_inverse() * _sk.global_transform
	var pa := inv * _sk.get_bone_global_pose(_bone(a)).origin
	var l1 := pa.distance_to(inv * _sk.get_bone_global_pose(_bone(b)).origin)
	var l2 := (inv * _sk.get_bone_global_pose(_bone(b)).origin).distance_to(inv * _sk.get_bone_global_pose(_bone(c)).origin)
	var d := target - pa
	var dist := clampf(d.length(), 0.05, l1 + l2 - 0.005)
	var n := d.normalized()
	var x := (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
	var side := (pole - n * pole.dot(n)).normalized()
	var mid := pa + n * x + side * sqrt(maxf(l1 * l1 - x * x, 0.0))
	_aim(a, b, mid - pa)
	_aim(b, c, pa + n * dist - mid)

func _moto_pose() -> void:
	_clip = ""
	_anim.stop()
	_sk.reset_bone_poses()
	_body.rotation = Vector3(0.0, PI, 0.0)
	_body.position = Vector3.ZERO
	var hips := global_transform.affine_inverse() * (_sk.global_transform * _sk.get_bone_global_pose(0).origin)
	_body.position = MOTO_HIPS - hips
	for p in [["Spine", "Spine1", 0.42], ["Spine1", "Spine2", 0.45], ["Spine2", "Neck", 0.38], ["Neck", "Head", 0.20], ["Head", "HeadTop_End", 0.05]]:
		_aim(p[0], p[1], Vector3(0.0, cos(p[2]), -sin(p[2])))
	for s in [["Left", -1.0], ["Right", 1.0]]:
		var n: String = s[0]
		var x: float = s[1]
		_reach(n + "Arm", n + "ForeArm", n + "Hand", Vector3(0.30 * x, 1.17, -0.22), Vector3(x, -0.6, 0.3))
		_aim(n + "Hand", n + "HandMiddle1", Vector3(0.15 * x, -0.25, -1.0))
		_reach(n + "UpLeg", n + "Leg", n + "Foot", Vector3(0.22 * x, 0.46, 0.04), Vector3(0.35 * x, 0.2, -1.0))
		_aim(n + "Foot", n + "ToeBase", Vector3(0.0, -0.35, -1.0))

## Conductor de adorno (trafico): se sienta una vez y se queda quieto, sin gastar nada por cuadro.
func sit_static(id: String) -> void:
	sit(id)
	if id != "moto":
		_anim.advance(0.0)
		_anim.pause()
	set_process(false)
