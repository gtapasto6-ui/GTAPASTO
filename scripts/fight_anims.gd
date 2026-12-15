class_name FightAnims
extends RefCounted
## Animaciones de pelea (models/fight/fight_anims.res, hechas con tools/convert_fight_anims.gd).
## Vienen de Mixamo y se adaptan al esqueleto de cada personaje (peatones o Gilberto):
##   fight_a = jab + cruzado | fight_b = gancho | hit = reaccion al golpe | shove = empujon con giro
## Se agregan al AnimationPlayer como libreria "fight":  anim.play("fight/hit")

const LIB_PATH := "res://models/fight/fight_anims.res"
const LIB := "fight"

static var _src: AnimationLibrary
static var _cache: Dictionary = {}

## Instante (segundos de la animacion) en que cada golpe conecta, y hasta donde se reproduce.
const ATTACKS := {
	"fight_a": {"from": 0.14, "hits": [0.42, 0.66], "to": 1.45, "dmg": [5.0, 8.0]},
	"fight_b": {"from": 0.20, "hits": [0.74], "to": 1.50, "dmg": [9.0, 13.0]},
}

static func available() -> bool:
	return _source() != null

static func _source() -> AnimationLibrary:
	if _src == null and ResourceLoader.exists(LIB_PATH):
		_src = load(LIB_PATH)
	return _src

## Agrega la libreria "fight" al AnimationPlayer. `ref_anim` = una animacion que ya tenga el personaje
## (sirve para averiguar la ruta del esqueleto). Devuelve false si el modelo no es un esqueleto Mixamo.
static func attach(ap: AnimationPlayer, sk: Skeleton3D, ref_anim: String) -> bool:
	var src := _source()
	if src == null or ap == null or sk == null or sk.get_bone_count() < 20:
		return false
	var hips := sk.get_bone_name(0)
	if not hips.ends_with("Hips") or not ap.has_animation(ref_anim):
		return false
	var ref: Animation = ap.get_animation(ref_anim)
	if ref.get_track_count() == 0:
		return false
	var node_path := String(ref.track_get_path(0)).get_slice(":", 0)
	var key := "%s|%s" % [hips, node_path]
	if not _cache.has(key):
		var lib := AnimationLibrary.new()
		for n in src.get_animation_list():
			lib.add_animation(n, _retarget(src.get_animation(n), hips, node_path, sk.get_bone_rest(0)))
		_cache[key] = lib
	if ap.has_animation_library(LIB):
		return true
	ap.add_animation_library(LIB, _cache[key])
	return true

static func _retarget(src: Animation, tgt_hips: String, node_path: String, rest: Transform3D) -> Animation:
	var a := Animation.new()
	a.length = src.length
	a.loop_mode = Animation.LOOP_NONE
	var src_pre: String = src.get_meta("prefix")
	var src_hips: Vector3 = src.get_meta("hips_rest")
	var tgt_pre := tgt_hips.replace("Hips", "")
	# peatones: misma orientacion y escala (~1). Gilberto: esta en centimetros y con la cadera girada -90 en X.
	var scl := rest.origin.length() / maxf(src_hips.length(), 0.001)
	var rb := rest.basis
	var rq := rb.get_rotation_quaternion()
	for i in src.get_track_count():
		var tt := src.track_get_type(i)
		if tt != Animation.TYPE_POSITION_3D and tt != Animation.TYPE_ROTATION_3D:
			continue
		var bone := String(src.track_get_path(i)).get_slice(":", 1).trim_prefix(src_pre)
		var t := a.add_track(tt)
		a.track_set_path(t, NodePath("%s:%s%s" % [node_path, tgt_pre, bone]))
		a.track_set_interpolation_type(t, src.track_get_interpolation_type(i))
		for k in src.track_get_key_count(i):
			var v: Variant = src.track_get_key_value(i, k)
			if bone == "Hips":
				if tt == Animation.TYPE_POSITION_3D:
					v = rb * (v as Vector3) * scl
				else:
					v = rq * (v as Quaternion)
			a.track_insert_key(t, src.track_get_key_time(i, k), v)
	return a
