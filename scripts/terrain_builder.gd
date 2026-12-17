class_name TerrainBuilder
extends Node3D
## Terreno 3D real SRTM con streaming por chunks de 250x250 m, bordes compartidos sin costuras,
## colision HeightMapShape3D por chunk y horizonte del Volcan Galeras (scripts/horizon.gd).

const CHUNK_M := 250.0

var horizon: Horizon
var center := Vector2.ZERO
var half := Vector2.ZERO
var loaded_chunks: Dictionary = {}   # Vector2i -> {node, build_ms, verts}
var unloaded_chunk_count := 0
var _mat: ShaderMaterial
var _chunks_root: Node3D
var _terrain_ready := false
var _chunk_queue: Array = []          # cola con prioridad por distancia (1 chunk/frame)
var _chunk_queued_set: Dictionary = {}
var _chunk_unload_queue: Array = []   # descarga escalonada (max 1 chunk/frame)
var _last_chunk_center := Vector2i(999999, 999999)
var _last_chunk_unload_r := 4
var _bg_chunk_task := -1
var _bg_chunk_sec := Vector2i(999999, 999999)
var _bg_chunk_data: Dictionary = {}

func _exit_tree() -> void:
	if _bg_chunk_task != -1:
		WorkerThreadPool.wait_for_task_completion(_bg_chunk_task)
		_bg_chunk_task = -1

func build(data: Dictionary, initial_pos := Vector2.INF) -> void:
	var b: Array = data["bounds"]
	center = Vector2((b[0] + b[1]) * 0.5, (b[2] + b[3]) * 0.5)
	half = Vector2((b[1] - b[0]) * 0.5 + 600.0, (b[3] - b[2]) * 0.5 + 600.0)
	_init_material()
	_chunks_root = Node3D.new()
	_chunks_root.name = "TerrainChunks"
	add_child(_chunks_root)
	_build_border_walls()
	_terrain_ready = Ground.loaded
	var start_p := initial_pos if initial_pos != Vector2.INF else center
	ensure_area_loaded(start_p, 2)
	horizon = Horizon.new()
	add_child(horizon)
	horizon.build(center)

func _init_material() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/terrain.gdshader")
	var splat_tex := load("res://data/splat.png") as Texture2D
	_mat.set_shader_parameter("splat", splat_tex)
	_mat.set_shader_parameter("grass_tex", Tex.get_tex("grass2.png"))
	_mat.set_shader_parameter("dirt_tex", Tex.get_tex("dirt2.png"))
	_mat.set_shader_parameter("conc_tex", Tex.get_tex("concrete.png"))
	_mat.set_shader_parameter("grass_n", Tex.get_tex("grass2_n.png"))
	_mat.set_shader_parameter("dirt_n", Tex.get_tex("dirt2_n.png"))
	_mat.set_shader_parameter("conc_n", Tex.get_tex("concrete_n.png"))

func _chunk_bounds_cells(sec: Vector2i) -> Array:
	var x_a := float(sec.x) * CHUNK_M
	var x_b := x_a + CHUNK_M
	var z_a := float(sec.y) * CHUNK_M
	var z_b := z_a + CHUNK_M
	var i0 := clampi(floori((x_a - Ground.x0) / Ground.cell), 0, Ground.nx - 1)
	var i1 := clampi(floori((x_b - Ground.x0) / Ground.cell), 0, Ground.nx - 1)
	var j0 := clampi(floori((z_a - Ground.z0) / Ground.cell), 0, Ground.nz - 1)
	var j1 := clampi(floori((z_b - Ground.z0) / Ground.cell), 0, Ground.nz - 1)
	return [i0, i1, j0, j1]

func is_chunk_loaded(sec: Vector2i) -> bool:
	return loaded_chunks.has(sec)

func ensure_area_loaded(pos: Vector2, radius: int = 2) -> void:
	if not _terrain_ready:
		return
	var c := SectorManager.world_to_sector(pos)
	for dx in range(-radius, radius + 1):
		for dy in range(-radius, radius + 1):
			ensure_chunk_loaded(Vector2i(c.x + dx, c.y + dy))

func request_chunks(c: Vector2i, load_r: int, unload_r: int, pinned: Dictionary = {}) -> void:
	if not _terrain_ready:
		return
	_last_chunk_center = c
	_last_chunk_unload_r = unload_r
	# Cancelacion segura de chunks en cola que ya quedaron fuera del radio de descarga
	if not _chunk_queue.is_empty():
		var kept: Array = []
		for q in _chunk_queue:
			var s: Vector2i = q
			if pinned.has(s) or maxi(absi(s.x - c.x), absi(s.y - c.y)) <= load_r:
				kept.append(s)
			else:
				_chunk_queued_set.erase(s)
		_chunk_queue = kept
	# Encolar descargas lejanas para ejecutarlas escalonadas (max 1/frame)
	for sec in loaded_chunks.keys():
		var s: Vector2i = sec
		if pinned.has(s):
			continue
		if maxi(absi(s.x - c.x), absi(s.y - c.y)) > unload_r:
			if not (s in _chunk_unload_queue):
				_chunk_unload_queue.append(s)
	# Asegurar de inmediato solo si hubo teletransporte (mas de 2 sectores desde el ultimo centro)
	if not loaded_chunks.has(c) and (loaded_chunks.is_empty() or _last_chunk_center.x == 999999 or maxi(absi(c.x - _last_chunk_center.x), absi(c.y - _last_chunk_center.y)) > 2):
		ensure_chunk_loaded(c)
	# Encolar el resto del anillo por prioridad de distancia
	var added := false
	for dx in range(-load_r, load_r + 1):
		for dy in range(-load_r, load_r + 1):
			var s := Vector2i(c.x + dx, c.y + dy)
			if not loaded_chunks.has(s) and not _chunk_queued_set.has(s):
				_chunk_queued_set[s] = true
				_chunk_queue.append(s)
				added = true
	if added:
		_chunk_queue.sort_custom(func(a: Vector2i, b: Vector2i): return a.distance_squared_to(c) < b.distance_squared_to(c))

func _worker_build_chunk(sec: Vector2i) -> void:
	var t0 := Time.get_ticks_usec()
	var b := _chunk_bounds_cells(sec)
	var i0: int = b[0]; var i1: int = b[1]; var j0: int = b[2]; var j1: int = b[3]
	if i1 <= i0 or j1 <= j0:
		_bg_chunk_data = {"sec": sec, "empty": true, "build_ms": 0.0}
		return
	var w_n := i1 - i0 + 1
	var d_n := j1 - j0 + 1
	var cs_ := Ground.cell
	var nx := Ground.nx
	var nz := Ground.nz
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var hdata := PackedFloat32Array()
	verts.resize(w_n * d_n)
	norms.resize(w_n * d_n)
	uvs.resize(w_n * d_n)
	hdata.resize(w_n * d_n)
	for lj in range(d_n):
		var gj := j0 + lj
		var row_g := gj * nx
		var row_l := lj * w_n
		var z := Ground.z0 + gj * cs_
		var v_uv := float(gj) / float(nz - 1)
		for li in range(w_n):
			var gi := i0 + li
			var x := Ground.x0 + gi * cs_
			var h := Ground.hs[row_g + gi]
			var k := row_l + li
			verts[k] = Vector3(x, h, z)
			hdata[k] = h
			var hl := Ground.hs[row_g + maxi(gi - 1, 0)]
			var hr := Ground.hs[row_g + mini(gi + 1, nx - 1)]
			var hd := Ground.hs[maxi(gj - 1, 0) * nx + gi]
			var hu := Ground.hs[mini(gj + 1, nz - 1) * nx + gi]
			norms[k] = Vector3(hl - hr, 2.0 * cs_, hd - hu).normalized()
			uvs[k] = Vector2(float(gi) / float(nx - 1), v_uv)
	var idx := PackedInt32Array()
	idx.resize((w_n - 1) * (d_n - 1) * 6)
	var wi := 0
	for lj in range(d_n - 1):
		var row := lj * w_n
		for li in range(w_n - 1):
			var a := row + li
			var cc := a + w_n
			idx[wi] = a; idx[wi + 1] = a + 1; idx[wi + 2] = cc
			idx[wi + 3] = a + 1; idx[wi + 4] = cc + 1; idx[wi + 5] = cc
			wi += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var shape := HeightMapShape3D.new()
	shape.map_width = w_n
	shape.map_depth = d_n
	shape.map_data = hdata
	var cx := Ground.x0 + (float(i0 + i1) * 0.5) * cs_
	var cz := Ground.z0 + (float(j0 + j1) * 0.5) * cs_
	_bg_chunk_data = {
		"sec": sec, "empty": false, "arrays": arrays, "shape": shape,
		"cx": cx, "cz": cz, "cs": cs_, "verts": verts.size(),
		"build_ms": (Time.get_ticks_usec() - t0) / 1000.0,
	}

func _process(_delta: float) -> void:
	if not _terrain_ready:
		return
	if not _chunk_unload_queue.is_empty():
		var u: Vector2i = _chunk_unload_queue.pop_front()
		if maxi(absi(u.x - _last_chunk_center.x), absi(u.y - _last_chunk_center.y)) > _last_chunk_unload_r:
			unload_chunk(u)
	if _bg_chunk_task != -1 and WorkerThreadPool.is_task_completed(_bg_chunk_task):
		WorkerThreadPool.wait_for_task_completion(_bg_chunk_task)
		_bg_chunk_task = -1
		var d := _bg_chunk_data
		_bg_chunk_data = {}
		var done_s := _bg_chunk_sec
		_bg_chunk_sec = Vector2i(999999, 999999)
		if not d.is_empty() and not loaded_chunks.has(done_s):
			if bool(d.get("empty", false)):
				loaded_chunks[done_s] = {"node": null, "build_ms": 0.0, "verts": 0}
			elif maxi(absi(done_s.x - _last_chunk_center.x), absi(done_s.y - _last_chunk_center.y)) <= _last_chunk_unload_r:
				var mesh := ArrayMesh.new()
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d["arrays"] as Array)
				mesh.surface_set_material(0, _mat)
				var holder := Node3D.new()
				holder.name = "TerrainChunk_%d_%d" % [done_s.x, done_s.y]
				_chunks_root.add_child(holder)
				var mi := MeshInstance3D.new()
				mi.mesh = mesh
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				holder.add_child(mi)
				var body := StaticBody3D.new()
				var cs := CollisionShape3D.new()
				cs.shape = d["shape"] as HeightMapShape3D
				var sc: float = float(d["cs"])
				cs.scale = Vector3(sc, 1.0, sc)
				cs.position = Vector3(float(d["cx"]), 0.0, float(d["cz"]))
				body.add_child(cs)
				holder.add_child(body)
				loaded_chunks[done_s] = {"node": holder, "build_ms": float(d["build_ms"]), "verts": int(d["verts"])}
	if _bg_chunk_task == -1 and not _chunk_queue.is_empty():
		var sec: Vector2i = _chunk_queue.pop_front()
		_chunk_queued_set.erase(sec)
		if not loaded_chunks.has(sec):
			_bg_chunk_sec = sec
			_bg_chunk_task = WorkerThreadPool.add_task(_worker_build_chunk.bind(sec))

func unload_chunk(sec: Vector2i) -> bool:
	if not loaded_chunks.has(sec):
		return false
	var rec: Dictionary = loaded_chunks[sec]
	var node: Node = rec.get("node")
	if node != null and is_instance_valid(node):
		node.queue_free()
	loaded_chunks.erase(sec)
	unloaded_chunk_count += 1
	return true

func ensure_chunk_loaded(sec: Vector2i) -> bool:
	if not _terrain_ready or loaded_chunks.has(sec):
		return loaded_chunks.has(sec)
	var t0 := Time.get_ticks_usec()
	var b := _chunk_bounds_cells(sec)
	var i0: int = b[0]; var i1: int = b[1]; var j0: int = b[2]; var j1: int = b[3]
	if i1 <= i0 or j1 <= j0:
		loaded_chunks[sec] = {"node": null, "build_ms": 0.0, "verts": 0}
		return true

	var w_n := i1 - i0 + 1
	var d_n := j1 - j0 + 1
	var cs_ := Ground.cell
	var nx := Ground.nx
	var nz := Ground.nz
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var hdata := PackedFloat32Array()
	verts.resize(w_n * d_n)
	norms.resize(w_n * d_n)
	uvs.resize(w_n * d_n)
	hdata.resize(w_n * d_n)

	for lj in range(d_n):
		var gj := j0 + lj
		var row_g := gj * nx
		var row_l := lj * w_n
		var z := Ground.z0 + gj * cs_
		var v_uv := float(gj) / float(nz - 1)
		for li in range(w_n):
			var gi := i0 + li
			var x := Ground.x0 + gi * cs_
			var h := Ground.hs[row_g + gi]
			var k := row_l + li
			verts[k] = Vector3(x, h, z)
			hdata[k] = h
			var hl := Ground.hs[row_g + maxi(gi - 1, 0)]
			var hr := Ground.hs[row_g + mini(gi + 1, nx - 1)]
			var hd := Ground.hs[maxi(gj - 1, 0) * nx + gi]
			var hu := Ground.hs[mini(gj + 1, nz - 1) * nx + gi]
			norms[k] = Vector3(hl - hr, 2.0 * cs_, hd - hu).normalized()
			uvs[k] = Vector2(float(gi) / float(nx - 1), v_uv)

	var idx := PackedInt32Array()
	idx.resize((w_n - 1) * (d_n - 1) * 6)
	var wi := 0
	for lj in range(d_n - 1):
		var row := lj * w_n
		for li in range(w_n - 1):
			var a := row + li
			var c := a + w_n
			idx[wi] = a; idx[wi + 1] = a + 1; idx[wi + 2] = c
			idx[wi + 3] = a + 1; idx[wi + 4] = c + 1; idx[wi + 5] = c
			wi += 6

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _mat)

	var holder := Node3D.new()
	holder.name = "Terrain_%d_%d" % [sec.x, sec.y]
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)

	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var hm := HeightMapShape3D.new()
	hm.map_width = w_n
	hm.map_depth = d_n
	hm.map_data = hdata
	cs.shape = hm
	body.add_child(cs)
	body.scale = Vector3(cs_, 1.0, cs_)
	body.position = Vector3(
		Ground.x0 + (float(i0) + float(w_n - 1) * 0.5) * cs_,
		0.0,
		Ground.z0 + (float(j0) + float(d_n - 1) * 0.5) * cs_
	)
	holder.add_child(body)
	_chunks_root.add_child(holder)

	loaded_chunks[sec] = {
		"node": holder,
		"build_ms": (Time.get_ticks_usec() - t0) / 1000.0,
		"verts": w_n * d_n,
	}
	return true

func _build_border_walls() -> void:
	if not Ground.loaded:
		return
	var cs_ := Ground.cell
	var minx := Ground.x0 + 60.0
	var maxx := Ground.x0 + (Ground.nx - 1) * cs_ - 60.0
	var minz := Ground.z0 + 60.0
	var maxz := Ground.z0 + (Ground.nz - 1) * cs_ - 60.0
	var size := Vector2(maxx - minx, maxz - minz)
	var cx := (minx + maxx) * 0.5
	var cz := (minz + maxz) * 0.5
	var t := 2.0
	var hh := 3000.0
	var walls := [
		[Vector3(cx, 0.0, minz), Vector3(size.x, hh, t)],
		[Vector3(cx, 0.0, maxz), Vector3(size.x, hh, t)],
		[Vector3(minx, 0.0, cz), Vector3(t, hh, size.y)],
		[Vector3(maxx, 0.0, cz), Vector3(t, hh, size.y)]]
	for wl in walls:
		var sb := StaticBody3D.new()
		sb.position = wl[0]
		sb.add_to_group("map_wall")
		var c2 := CollisionShape3D.new()
		var s2 := BoxShape3D.new()
		s2.size = wl[1]
		c2.shape = s2
		sb.add_child(c2)
		add_child(sb)
