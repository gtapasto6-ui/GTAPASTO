extends SceneTree
## Convierte los FBX de Mixamo (peleas, reaccion, empujon) en UNA libreria de animaciones liviana.
## Uso: godot --headless -s conv.gd   (con los FBX en res://src/)
const SRC := {"fight_a": "peleas", "fight_b": "peleas2", "hit": "reaction", "shove": "shoved_spin"}
func _init() -> void:
	var lib := AnimationLibrary.new()
	for key in SRC:
		var n: Node = (load("res://src/%s.fbx" % SRC[key]) as PackedScene).instantiate()
		var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
		var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
		var src: Animation = ap.get_animation("mixamo_com")
		var a := src.duplicate(true) as Animation
		a.loop_mode = Animation.LOOP_NONE
		a.set_meta("prefix", sk.get_bone_name(0).replace("Hips", ""))
		a.set_meta("hips_rest", sk.get_bone_rest(0).origin)
		lib.add_animation(key, a)
		print(key, " len=", a.length, " tracks=", a.get_track_count(), " prefix=", a.get_meta("prefix"))
		n.free()
	var err := ResourceSaver.save(lib, "res://out/fight_anims.res")
	print("guardado err=", err)
	quit()
