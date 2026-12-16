extends SceneTree
## Validacion Bloque J: comprueba que todos los .glb generados por Blender 4.2.23 LTS
## se importan, cargan e instancian en Godot 4.7.2 con mallas validas y colisiones -colonly.

const ASSETS := [
	{"path": "res://assets/blender/landmarks/monumento_narino.glb", "expect_col": true},
	{"path": "res://assets/blender/landmarks/udenar_totem.glb", "expect_col": true},
	{"path": "res://assets/blender/props/banca_plaza_narino.glb", "expect_col": true},
	{"path": "res://assets/blender/props/farol_republicano.glb", "expect_col": false},
	{"path": "res://assets/blender/props/semaforo_pasto.glb", "expect_col": true},
]

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	print("=== TEST BLOQUE J: VALIDACION GLB BLENDER -> GODOT 4.7.2 ===")
	var ok := 0
	var fail := 0
	for a in ASSETS:
		var p: String = a["path"]
		var expect_col: bool = a["expect_col"]
		var ps := ResourceLoader.load(p)
		if ps == null or not (ps is PackedScene):
			print("  [FAIL] No se pudo cargar PackedScene: ", p)
			fail += 1
			continue
		var inst: Node = (ps as PackedScene).instantiate()
		var meshes := inst.find_children("*", "MeshInstance3D", true, false)
		var cols := inst.find_children("*", "CollisionShape3D", true, false)
		var mats := 0
		for m in meshes:
			var mi := m as MeshInstance3D
			if mi.mesh != null:
				mats += mi.mesh.get_surface_count()
		var col_ok := (not expect_col) or (cols.size() >= 1)
		if meshes.size() >= 1 and mats >= 1 and col_ok:
			print("  [PASS] %s | meshes=%d | surfaces=%d | col_shapes=%d" % [p, meshes.size(), mats, cols.size()])
			ok += 1
		else:
			print("  [FAIL] %s | meshes=%d | surfaces=%d | col_shapes=%d (expect_col=%s)" % [p, meshes.size(), mats, cols.size(), str(expect_col)])
			fail += 1
		inst.free()
	print("RESUMEN BLOQUE J: %d PASS, %d FAIL" % [ok, fail])
	quit(0 if fail == 0 else 1)
