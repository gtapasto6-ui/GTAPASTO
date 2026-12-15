class_name GangAnims
extends RefCounted
## Animaciones de pandilla (de pie, charla, vigilar) generadas por codigo para los esqueletos Mixamo
## de los peatones: el proyecto solo trae "walk" y las de pelea, y quedarse parado con la caminata
## congelada se ve mal.
##   - Piernas y cadera: pose de reposo del esqueleto (de pie, rectas, juntas).
##   - Tronco, cabeza y brazos: pose de la caminata en el instante en que los brazos cuelgan.
##   - Encima se suman balanceos suaves (respiracion, cambio de peso, mirar a los lados, gestos).
## Se agregan al AnimationPlayer como libreria "gang":  anim.play("gang/g_idle")

const LIB := "gang"
const LEN := 4.0
const STEPS := 16
const ARM_POSE_T := 0.0          # instante de "walk" del que se copian tronco y brazos (ajustado a ojo)
static var _cache: Dictionary = {}

static func attach(ap: AnimationPlayer, sk: Skeleton3D) -> bool:
	if ap == null or sk == null or sk.get_bone_count() < 20:
		return false
	if ap.has_animation_library(LIB):
		return true
	var hips := sk.get_bone_name(0)
	if not hips.ends_with("Hips") or not ap.has_animation("walk"):
		return false
	var walk := ap.get_animation("walk")
	if walk.get_track_count() == 0:
		return false
	var node_path := String(walk.track_get_path(0)).get_slice(":", 0)
	var prefix := hips.replace("Hips", "")
	var key := "%s|%s" % [prefix, node_path]
	if not _cache.has(key):
		var lib := AnimationLibrary.new()
		lib.add_animation("g_idle", _make(walk, sk, prefix, node_path, {}))
		lib.add_animation("g_talk", _make(walk, sk, prefix, node_path, {
			"Head": [Vector3.UP, 0.16, 1.0, 0.0], "Spine2": [Vector3.UP, 0.07, 1.0, 1.0],
			"RightArm": [Vector3.RIGHT, 0.22, 2.0, 0.0, 0.30], "RightForeArm": [Vector3.RIGHT, 0.35, 2.0, 1.2, 0.55],
			"LeftArm": [Vector3.RIGHT, 0.06, 1.0, 2.0, 0.08]}))
		lib.add_animation("g_look", _make(walk, sk, prefix, node_path, {
			"Head": [Vector3.UP, 0.75, 1.0, 0.0], "Neck": [Vector3.UP, 0.20, 1.0, 0.0],
			"Spine2": [Vector3.UP, 0.12, 1.0, 0.0]}))
		_cache[key] = lib
	ap.add_animation_library(LIB, _cache[key])
	return true

static func _is_lower(bone: String) -> bool:
	return bone == "Hips" or bone.contains("Leg") or bone.contains("Foot") or bone.contains("Toe")

## mods: hueso -> [eje, amplitud (rad), frecuencia (ciclos por LEN), fase, (desplazamiento fijo, opcional)]
static func _make(walk: Animation, sk: Skeleton3D, prefix: String, node_path: String, mods: Dictionary) -> Animation:
	var a := Animation.new()
	a.length = LEN
	a.loop_mode = Animation.LOOP_LINEAR
	# respiracion y cambio de peso en todos
	var base_mods := {
		"Spine1": [Vector3.RIGHT, 0.014, 2.0, 0.0],
		"Spine2": [Vector3(0, 0, 1), 0.018, 1.0, 0.5],
		"Head": [Vector3.UP, 0.05, 1.0, 0.0],
		"LeftArm": [Vector3(0, 0, 1), 0.02, 2.0, 0.0],
		"RightArm": [Vector3(0, 0, 1), 0.02, 2.0, 1.5],
	}
	for k in base_mods:
		if not mods.has(k):
			mods[k] = base_mods[k]
	for i in walk.get_track_count():
		var tt := walk.track_get_type(i)
		if tt != Animation.TYPE_POSITION_3D and tt != Animation.TYPE_ROTATION_3D:
			continue
		var bone := String(walk.track_get_path(i)).get_slice(":", 1).trim_prefix(prefix)
		var bi := sk.find_bone(prefix + bone)
		if bi < 0:
			continue
		var t := a.add_track(tt)
		a.track_set_path(t, NodePath("%s:%s%s" % [node_path, prefix, bone]))
		a.track_set_interpolation_type(t, Animation.INTERPOLATION_LINEAR)
		var lower := _is_lower(bone)
		if tt == Animation.TYPE_POSITION_3D:
			var p: Vector3 = sk.get_bone_rest(bi).origin if lower else walk.position_track_interpolate(i, ARM_POSE_T)
			a.position_track_insert_key(t, 0.0, p)
			if bone == "Hips":                                 # sube y baja un poco al respirar
				a.position_track_insert_key(t, LEN * 0.5, p + Vector3(0.0, 0.004, 0.0))
			a.position_track_insert_key(t, LEN, p)
			continue
		var q: Quaternion = sk.get_bone_rest(bi).basis.get_rotation_quaternion() if lower else walk.rotation_track_interpolate(i, ARM_POSE_T)
		if not mods.has(bone):
			a.rotation_track_insert_key(t, 0.0, q)
			a.rotation_track_insert_key(t, LEN, q)
			continue
		var m: Array = mods[bone]
		for s in range(STEPS + 1):
			var u := float(s) / STEPS
			var ang: float = float(m[1]) * sin(TAU * (u * float(m[2])) + float(m[3])) + (float(m[4]) if m.size() > 4 else 0.0)
			a.rotation_track_insert_key(t, u * LEN, q * Quaternion(m[0], ang))
	return a
