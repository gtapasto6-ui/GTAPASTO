extends SceneTree
## Convierte los FBX de Mixamo del carro a models/drive/drive_anims.res (liviano).
## Uso: copiar manejar.fbx, Entering_Car.fbx y Exiting_Car.fbx a la raiz del proyecto y correr
##   godot --headless --import && godot --headless --script res://tools/convert_drive_anims.gd
## Despues se pueden borrar los .fbx.
const FILES := {"drive": "manejar", "enter": "Entering_Car", "exit": "Exiting_Car"}

func _init() -> void:
	var lib := AnimationLibrary.new()
	for key in FILES:
		var s: Node = load("res://%s.fbx" % FILES[key]).instantiate()
		var sk: Skeleton3D = s.find_children("*", "Skeleton3D", true, false)[0]
		var ap: AnimationPlayer = s.find_children("*", "AnimationPlayer", true, false)[0]
		var a: Animation = ap.get_animation("mixamo_com").duplicate()
		for i in range(a.get_track_count() - 1, -1, -1):
			var p := String(a.track_get_path(i))
			var t := a.track_get_type(i)
			if t != Animation.TYPE_ROTATION_3D and not (t == Animation.TYPE_POSITION_3D and p.ends_with("Hips")):
				a.remove_track(i)
		a.set_meta("prefix", sk.get_bone_name(0).replace("Hips", ""))
		a.set_meta("hips_rest", sk.get_bone_rest(0).origin)
		lib.add_animation(key, a)
		s.free()
	print("guardado: ", ResourceSaver.save(lib, "res://models/drive/drive_anims.res", ResourceSaver.FLAG_COMPRESS))
	quit()
