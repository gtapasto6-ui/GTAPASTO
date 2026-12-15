extends SceneTree
## Perfilador de tiempo de carga por etapa (ms) para GTA PASTO.
## Uso: godot --headless --path . --rendering-method gl_compatibility --script res://tools/profile_load.gd

func _initialize() -> void:
	var w = load("res://main.tscn").instantiate()
	root.add_child(w)
	while not w.listo:
		await process_frame
	print("=== GTA PASTO LOAD PROFILE ===")
	var keys: Array = w.load_profile.keys()
	keys.sort()
	for k in keys:
		print("  %-22s : %6d ms" % [k, int(w.load_profile[k])])
	if w.city != null and "build_profile" in w.city:
		print("--- CityBuilder breakdown ---")
		var ckeys: Array = w.city.build_profile.keys()
		ckeys.sort()
		for k in ckeys:
			print("  %-22s : %6d ms" % [k, int(w.city.build_profile[k])])
	print("RAM static: %.1f MB" % (OS.get_static_memory_usage() / 1048576.0))
	quit(0)
