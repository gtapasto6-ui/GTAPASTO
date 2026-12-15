extends Node3D
## Prueba rapida del paisaje (sin ciudad). Uso:
##   godot --path . res://tools/horizon_test.tscn -- --shot=/ruta/prefijo
var cam: Camera3D
var dn: DayNight
var views := []
var frame := 0
var prefix := ""

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			prefix = a.substr(7)
	var f := FileAccess.open("res://data/map.json", FileAccess.READ)
	var data: Dictionary = JSON.parse_string(f.get_as_text())
	Ground.load_terrain()
	var t0 := Time.get_ticks_msec()
	var terrain := TerrainBuilder.new()
	add_child(terrain)
	terrain.build(data)
	print("TERRAIN+HORIZON ms: ", Time.get_ticks_msec() - t0, "  tiles: ", terrain.horizon.tile_count, "  tris: ", terrain.horizon.tri_count)
	cam = Camera3D.new()
	cam.far = 26000.0
	cam.near = 0.1
	cam.fov = 70.0
	add_child(cam)
	cam.current = true
	dn = DayNight.new()
	add_child(dn)
	dn.setup(self, terrain, null, null)
	dn.rig = cam
	dn.day_minutes = 100000.0
	var gal := Vector3(-8658.0, 600.0, -795.0)
	var p1 := Vector2(1000.0, -1500.0)
	var p2 := Vector2(1300.0, -2100.0)
	views = [
		{"n": "oeste_manana", "p": p1, "t": gal, "hour": 8.0, "oc": 0.2},
		{"n": "oeste_mediodia", "p": p1, "t": gal, "hour": 12.0, "oc": 0.2},
		{"n": "oeste_nublado", "p": p1, "t": gal, "hour": 12.0, "oc": 0.85},
		{"n": "oeste_despejado", "p": p1, "t": gal, "hour": 11.0, "oc": 0.0},
		{"n": "oeste_atardecer", "p": p2, "t": gal, "hour": 17.7, "oc": 0.25},
		{"n": "norte", "p": p1, "t": Vector3(-1900.0, 300.0, -7300.0), "hour": 11.0, "oc": 0.3},
		{"n": "este", "p": p2, "t": Vector3(8000.0, 200.0, -1500.0), "hour": 11.0, "oc": 0.3},
		{"n": "sur", "p": p1, "t": Vector3(0.0, 200.0, 9000.0), "hour": 11.0, "oc": 0.3},
		{"n": "noche", "p": p1, "t": gal, "hour": 21.0, "oc": 0.2},
	]

func _process(_d: float) -> void:
	if views.is_empty():
		return
	frame += 1
	var idx := frame / 6
	if idx >= views.size():
		get_tree().quit()
		return
	var v: Dictionary = views[idx]
	var p: Vector2 = v["p"]
	dn.hour = v["hour"]
	dn.overcast = v["oc"]
	cam.look_at_from_position(Vector3(p.x, Ground.h(p.x, p.y) + 4.0, p.y), v["t"])
	if frame % 6 == 5 and prefix != "":
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, v["n"]])
