class_name TerrainBuilder
extends Node3D
## Suelo, paredes invisibles del mapa y (en scripts/horizon.gd) el volcan Galeras y las montanas que rodean Pasto.

var horizon: Horizon
var center := Vector2.ZERO
var half := Vector2.ZERO

func build(data: Dictionary) -> void:
	var b: Array = data["bounds"]
	center = Vector2((b[0] + b[1]) * 0.5, (b[2] + b[3]) * 0.5)
	half = Vector2((b[1] - b[0]) * 0.5 + 600.0, (b[3] - b[2]) * 0.5 + 600.0)
	_build_ground(b)
	horizon = Horizon.new()
	add_child(horizon)
	horizon.build(center)

func _build_ground(b: Array) -> void:
	if not Ground.loaded:
		return
	var nx := Ground.nx
	var nz := Ground.nz
	var cs_ := Ground.cell
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	verts.resize(nx * nz)
	norms.resize(nx * nz)
	uvs.resize(nx * nz)
	for j in range(nz):
		for i in range(nx):
			var x := Ground.x0 + i * cs_
			var z := Ground.z0 + j * cs_
			var k := j * nx + i
			verts[k] = Vector3(x, Ground.hs[k], z)
			var hl := Ground.hs[j * nx + maxi(i - 1, 0)]
			var hr := Ground.hs[j * nx + mini(i + 1, nx - 1)]
			var hd := Ground.hs[maxi(j - 1, 0) * nx + i]
			var hu := Ground.hs[mini(j + 1, nz - 1) * nx + i]
			norms[k] = Vector3(hl - hr, 2.0 * cs_, hd - hu).normalized()
			uvs[k] = Vector2(float(i) / (nx - 1), float(j) / (nz - 1))
	var idx := PackedInt32Array()
	idx.resize((nx - 1) * (nz - 1) * 6)
	var w := 0
	for j in range(nz - 1):
		for i in range(nx - 1):
			var a := j * nx + i
			var c := a + nx
			idx[w] = a; idx[w + 1] = a + 1; idx[w + 2] = c
			idx[w + 3] = a + 1; idx[w + 4] = c + 1; idx[w + 5] = c
			w += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/terrain.gdshader")
	var splat_tex := load("res://data/splat.png") as Texture2D
	sm.set_shader_parameter("splat", splat_tex)
	sm.set_shader_parameter("grass_tex", Tex.get_tex("grass2.png"))
	sm.set_shader_parameter("dirt_tex", Tex.get_tex("dirt2.png"))
	sm.set_shader_parameter("conc_tex", Tex.get_tex("concrete.png"))
	sm.set_shader_parameter("grass_n", Tex.get_tex("grass2_n.png"))
	sm.set_shader_parameter("dirt_n", Tex.get_tex("dirt2_n.png"))
	sm.set_shader_parameter("conc_n", Tex.get_tex("concrete_n.png"))
	mesh.surface_set_material(0, sm)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# colision: mapa de alturas
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var hm := HeightMapShape3D.new()
	hm.map_width = nx
	hm.map_depth = nz
	hm.map_data = Ground.hs
	cs.shape = hm
	body.add_child(cs)
	body.scale = Vector3(cs_, 1.0, cs_)
	body.position = Vector3(Ground.x0 + (nx - 1) * cs_ * 0.5, 0.0, Ground.z0 + (nz - 1) * cs_ * 0.5)
	add_child(body)
	# paredes invisibles en el borde del terreno
	var minx := Ground.x0 + 60.0
	var maxx := Ground.x0 + (nx - 1) * cs_ - 60.0
	var minz := Ground.z0 + 60.0
	var maxz := Ground.z0 + (nz - 1) * cs_ - 60.0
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
