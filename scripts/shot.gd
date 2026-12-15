extends Node
## Utilidad de desarrollo: guarda capturas de pantalla y sale. Uso: godot --path . -- --shot=/ruta/prefijo

var prefix := ""
var world: Node
var frame := 0
var views := []
const PER := 10

func start(p: String, w: Node) -> void:
	prefix = p
	world = w
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# yaw: 1.64 = mirando al oeste (Galeras), 0.0 = norte, -1.57 = este
	views = [
		{"hour": 10.5, "pos": Vector2(1504.0, -2255.0), "yaw": 1.64, "elev": 0.22, "oc": 0.2},
		{"hour": 12.0, "pos": Vector2(1169.0, -2308.0), "yaw": 1.64, "elev": 0.22, "oc": 0.85},
		{"hour": 10.5, "pos": Vector2(1504.0, -2255.0), "yaw": 0.0, "elev": 0.22, "oc": 0.2},
		{"hour": 17.6, "pos": Vector2(1169.0, -2308.0), "yaw": 1.64, "elev": 0.22, "oc": 0.25},
	]
	world.player.visible = false
	world.hud.set("visible", false)

func _process(_d: float) -> void:
	frame += 1
	var idx := frame / PER
	if idx >= views.size():
		get_tree().quit()
		return
	var v: Dictionary = views[idx]
	world.daynight.hour = v["hour"]
	world.daynight.day_minutes = 100000.0
	world.daynight.overcast = v.get("oc", 0.2)
	world.rig.yaw = v["yaw"]
	world.rig.elevation = v["elev"]
	world.rig._idle = 0.0
	if frame % PER == 1:
		world.player.global_position = Vector3(v["pos"].x, Ground.h(v["pos"].x, v["pos"].y) + 1.0, v["pos"].y)
		world.player.velocity = Vector3.ZERO
	if frame % PER == PER - 1:
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s_%d.png" % [prefix, idx])
