class_name PropsBuilder
extends Node3D
## Postes de luz (con halo de noche) y arboles (calles y parques).

var lamp_head_mat: StandardMaterial3D
var pool_mat: StandardMaterial3D
var tree_mms: Array = []   # MultiMesh de arboles (los perfiles graficos cambian cuantos se ven)
var lamp_pos: PackedVector3Array   # posicion de cada farola (para las luces reales de StreetLamps)
var rng := RandomNumberGenerator.new()
var _lod: Array = []

func build(data: Dictionary, city: CityBuilder) -> void:
	rng.seed = 42
	_build_lamps(data, city)
	_build_trees(data, city)
	_build_street_life(data, city)
	_build_parked(city)
	for holder in _lod:
		for g in holder.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).visibility_range_end = 220.0

func _v2(p) -> Vector2:
	return Vector2(p[0], p[1])

func _multimesh(mesh: Mesh, xforms: Array, colors: Array = []) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors.size() > 0
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		if colors.size() > 0:
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	return mmi

func _append_box(st: SurfaceTool, size: Vector3, pos: Vector3) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	st.append_from(bm, 0, Transform3D(Basis(), pos))

func _box(st: SurfaceTool, c: Vector3, size: Vector3, col: Color, yaw: float = 0.0) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var h := size * 0.5
	var p := []
	for sy in [-1, 1]:
		for sz in [-1, 1]:
			for sx in [-1, 1]:
				p.append(c + bs * Vector3(h.x * sx, h.y * sy, h.z * sz))
	var f := [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]
	for q in f:
		var n: Vector3 = (p[q[2]] - p[q[0]]).cross(p[q[1]] - p[q[0]]).normalized()
		for t in [[0, 1, 2], [0, 2, 3]]:
			for k in t:
				st.set_color(col)
				st.set_normal(n)
				st.add_vertex(p[q[k]])

func _vc_mat() -> StandardMaterial3D:
	var m := Tex.flat(Color.WHITE, 0.8)
	m.vertex_color_use_as_albedo = true
	return m

## Postes de concreto con travesano, cables en catenaria (tambien cruzando la calle) y algunas lamparas.
func _build_lamps(data: Dictionary, city: CityBuilder) -> void:
	lamp_head_mat = Tex.flat(Color(0.95, 0.92, 0.8), 0.5)
	lamp_head_mat.emission_enabled = true
	lamp_head_mat.emission = Color(1.0, 0.82, 0.5)
	lamp_head_mat.emission_energy_multiplier = 0.0
	pool_mat = StandardMaterial3D.new()
	pool_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pool_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pool_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pool_mat.albedo_texture = Tex.radial_glow()
	pool_mat.albedo_color = Color(1.0, 0.8, 0.45, 0.0)
	pool_mat.disable_fog = true
	var pm := PlaneMesh.new()
	pm.size = Vector2(12, 12)
	pm.material = pool_mat
	var pole_st := SurfaceTool.new()
	pole_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var conc := Color(0.62, 0.61, 0.58)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.07
	cyl.bottom_radius = 0.13
	cyl.height = 9.0
	cyl.radial_segments = 8
	cyl.rings = 1
	pole_st.append_from(cyl, 0, Transform3D(Basis(), Vector3(0, 4.5, 0)))
	pole_st.set_material(Tex.mat("concrete.png", Color(0.95, 0.95, 0.92), 0.95))
	var pole_mesh := ArrayMesh.new()
	pole_st.commit(pole_mesh)
	var arm_st := SurfaceTool.new()
	arm_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(arm_st, Vector3(0, 8.55, 0), Vector3(0.1, 0.1, 1.7), Color(0.3, 0.3, 0.32))
	for z in [-0.75, 0.0, 0.75]:
		_box(arm_st, Vector3(0, 8.7, z), Vector3(0.07, 0.16, 0.07), Color(0.75, 0.75, 0.7))
	_box(arm_st, Vector3(0, 7.2, 0), Vector3(0.12, 0.35, 0.5), Color(0.18, 0.18, 0.2))   # caja de empalme
	_box(arm_st, Vector3(0, 6.6, 0.1), Vector3(0.05, 0.05, 0.9), Color(0.3, 0.3, 0.32))
	arm_st.set_material(_vc_mat())
	var arm_mesh := ArrayMesh.new()
	arm_st.commit(arm_mesh)
	var lamp_st := SurfaceTool.new()
	lamp_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(lamp_st, Vector3(1.0, 8.35, 0), Vector3(1.9, 0.06, 0.07), Color(0.3, 0.3, 0.32))
	_box(lamp_st, Vector3(1.95, 8.25, 0), Vector3(0.6, 0.12, 0.3), Color(0.8, 0.8, 0.78))
	lamp_st.set_material(_vc_mat())
	var lamp_mesh := ArrayMesh.new()
	lamp_st.commit(lamp_mesh)
	var head_st := SurfaceTool.new()
	head_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(head_st, Vector3(1.95, 8.17, 0), Vector3(0.5, 0.04, 0.24), Color.WHITE)
	head_st.set_material(lamp_head_mat)
	var head_mesh := ArrayMesh.new()
	head_st.commit(head_mesh)
	var xf: Array = []
	var xf_l: Array = []
	var pools: Array = []
	var poles: Array = []   # [Vector3 base, side key, chain id, yaw]
	var spacing := {"tertiary": 30.0, "secondary": 30.0, "primary": 30.0, "residential": 34.0, "unclassified": 50.0, "service": 60.0}
	for c: CityRoads.Chain in city.roads.chains:
		if not spacing.has(c.type):
			continue
		var sp: float = spacing[c.type]
		var total: float = c.cum[c.cum.size() - 1]
		var s := sp * rng.randf_range(0.3, 0.8)
		var side := 1 if rng.randf() < 0.5 else -1
		while s < total - 6.0:
			var i := 0
			while i < c.cum.size() - 2 and c.cum[i + 1] < s:
				i += 1
			var t := (s - c.cum[i]) / maxf(c.cum[i + 1] - c.cum[i], 0.01)
			var p: Vector2 = c.P[i].lerp(c.P[i + 1], t)
			var nrm: Vector2 = c.N[i].normalized()
			var sd := side
			if c.ow and c.med[i] == sd:
				sd = -sd
			var q := p + nrm * float(sd) * (c.hw + 0.55)
			var jd: float = c.jd[i]
			if not city.point_in_building(q, 0.5) and jd > c.jr[i] + 3.0:
				var dirv := (c.P[i + 1] - c.P[i]).normalized()
				var yaw := atan2(-dirv.x, -dirv.y) + (PI * 0.5 if sd > 0 else -PI * 0.5)
				# el travesano (eje Z local) queda a lo largo de la calle; la lampara mira a la calle
				var base_y := Ground.h(q.x, q.y)
				var tf := Transform3D(Basis(Vector3.UP, atan2(-dirv.x, -dirv.y)), Vector3(q.x, base_y, q.y))
				xf.append(tf)
				poles.append([Vector3(q.x, base_y, q.y), sd, c.id, tf.basis, c.hw])
				if rng.randf() < 0.5:
					var toward := -nrm * float(sd)
					var lb := Basis(Vector3.UP, atan2(-toward.x, -toward.y) + PI * 0.5 * 0.0)
					# lampara: brazo local +X debe apuntar hacia la calle
					var ang := atan2(-toward.y, toward.x)
					var lt := Transform3D(Basis(Vector3.UP, ang), Vector3(q.x, base_y, q.y))
					xf_l.append(lt)
					var g := q + toward * 1.95
					pools.append(Transform3D(Basis(), Vector3(g.x, Ground.h(g.x, g.y) + 0.1, g.y)))
					lamp_pos.append(Vector3(g.x, base_y + 8.1, g.y))
			s += sp * rng.randf_range(0.8, 1.2)
			side = -side if rng.randf() < 0.65 else side
	if xf.size() > 0:
		var mm := _multimesh(pole_mesh, xf)
		add_child(mm)
		add_child(_multimesh(arm_mesh, xf))
	if xf_l.size() > 0:
		add_child(_multimesh(lamp_mesh, xf_l))
		add_child(_multimesh(head_mesh, xf_l))
		var pmi := _multimesh(pm, pools)
		pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pmi)
	_build_wires(poles)

func _catenary(pts: PackedVector3Array, a: Vector3, b: Vector3, sag: float) -> void:
	var steps := 8
	var prev := a
	for k in range(1, steps + 1):
		var t := float(k) / steps
		var p := a.lerp(b, t)
		p.y -= sag * 4.0 * t * (1.0 - t)
		pts.append(prev)
		pts.append(p)
		prev = p

func _build_wires(poles: Array) -> void:
	var pts := PackedVector3Array()
	var grid := {}
	var by_chain := {}
	for idx in poles.size():
		var pl: Array = poles[idx]
		var base: Vector3 = pl[0]
		var key := Vector2i(floori(base.x / 20.0), floori(base.z / 20.0))
		if not grid.has(key):
			grid[key] = []
		(grid[key] as Array).append(idx)
		var ck := "%d_%d" % [int(pl[2]), int(pl[1])]
		if not by_chain.has(ck):
			by_chain[ck] = []
		(by_chain[ck] as Array).append(idx)
	var offs := [Vector3(0, 8.7, -0.75), Vector3(0, 8.7, 0.0), Vector3(0, 8.7, 0.75), Vector3(0, 6.7, 0.0), Vector3(0, 6.55, 0.2)]
	# a lo largo de la calle
	for ck in by_chain:
		var lst: Array = by_chain[ck]
		for k in range(lst.size() - 1):
			var A: Array = poles[lst[k]]
			var B: Array = poles[lst[k + 1]]
			var da: Vector3 = A[0]
			var db: Vector3 = B[0]
			if da.distance_to(db) > 60.0:
				continue
			for o in offs:
				var oa: Vector3 = (A[3] as Basis) * o
				var ob: Vector3 = (B[3] as Basis) * o
				_catenary(pts, da + oa, db + ob, da.distance_to(db) * 0.025)
	# cruzando la calle: poste -> poste mas cercano del otro lado
	for idx in poles.size():
		var pl: Array = poles[idx]
		var base: Vector3 = pl[0]
		var key := Vector2i(floori(base.x / 20.0), floori(base.z / 20.0))
		var best := -1
		var bd := 1e9
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var k2 := Vector2i(key.x + dx, key.y + dz)
				if not grid.has(k2):
					continue
				for j in grid[k2]:
					if j <= idx:
						continue
					var q: Array = poles[j]
					if int(q[2]) == int(pl[2]) and int(q[1]) == int(pl[1]):
						continue
					var dd := (q[0] as Vector3).distance_to(base)
					if dd < bd and dd > 4.0 and dd < 22.0:
						bd = dd
						best = j
		if best >= 0 and rng.randf() < 0.85:
			var q2: Array = poles[best]
			var qb: Vector3 = q2[0]
			for h in [8.6, 8.3, 6.8]:
				_catenary(pts, base + Vector3(0, h, 0), qb + Vector3(0, h - 0.05, 0), bd * 0.03)
	if pts.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.07, 0.07, 0.08)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.surface_set_material(0, m)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

## Motos y carros parqueados junto al bordillo.
func _build_parked(city: CityBuilder) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bike_cols := [Color(0.1, 0.1, 0.12), Color(0.75, 0.1, 0.1), Color(0.15, 0.3, 0.75), Color(0.85, 0.85, 0.85), Color(0.9, 0.55, 0.1)]
	var nbikes := 0
	var cars: Array = []
	for c: CityRoads.Chain in city.roads.chains:
		if not (c.type in ["residential", "tertiary", "service"]):
			continue
		var total: float = c.cum[c.cum.size() - 1]
		var s := rng.randf_range(6.0, 20.0)
		while s < total - 8.0:
			var i := 0
			while i < c.cum.size() - 2 and c.cum[i + 1] < s:
				i += 1
			var t := (s - c.cum[i]) / maxf(c.cum[i + 1] - c.cum[i], 0.01)
			var p: Vector2 = c.P[i].lerp(c.P[i + 1], t)
			var dirv := (c.P[i + 1] - c.P[i]).normalized()
			var nrm: Vector2 = c.N[i].normalized()
			var sd := 1 if rng.randf() < 0.5 else -1
			if c.jd[i] > c.jr[i] + 6.0 and not (c.ow and c.med[i] == sd and false):
				var yaw := atan2(-dirv.x, -dirv.y)
				var r := rng.randf()
				if r < 0.55:
					var q := p + nrm * float(sd) * (c.hw - 0.5)
					var y := Ground.h(q.x, q.y)
					var col: Color = bike_cols[rng.randi() % bike_cols.size()]
					_box(st, Vector3(q.x, y + 0.55, q.y), Vector3(0.28, 0.35, 1.0), col, yaw)
					_box(st, Vector3(q.x, y + 0.3, q.y), Vector3(0.14, 0.6, 0.62), Color(0.08, 0.08, 0.08), yaw)
					var fw := Vector2(-sin(yaw), -cos(yaw))
					_box(st, Vector3(q.x + fw.x * 0.7, y + 0.3, q.y + fw.y * 0.7), Vector3(0.12, 0.6, 0.6), Color(0.08, 0.08, 0.08), yaw)
					_box(st, Vector3(q.x - fw.x * 0.2, y + 0.82, q.y - fw.y * 0.2), Vector3(0.3, 0.12, 0.55), Color(0.1, 0.1, 0.1), yaw)
					_box(st, Vector3(q.x + fw.x * 0.55, y + 0.98, q.y + fw.y * 0.55), Vector3(0.6, 0.05, 0.05), Color(0.2, 0.2, 0.2), yaw)
					nbikes += 1
				elif r < 0.68:
					var q2 := p + nrm * float(sd) * (c.hw - 1.15)
					cars.append([q2, yaw])
			s += rng.randf_range(16.0, 42.0)
	if nbikes > 0:
		st.set_material(_vc_mat())
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		add_child(mi)
	var palette := [Color(0.8, 0.12, 0.12), Color(0.15, 0.3, 0.65), Color(0.9, 0.9, 0.9), Color(0.12, 0.12, 0.14), Color(0.55, 0.57, 0.6), Color(0.9, 0.78, 0.1)]
	while cars.size() > 90:     # repartidos por todo el mapa
		cars.remove_at(rng.randi() % cars.size())
	for e in cars:
		var q: Vector2 = e[0]
		var holder := Node3D.new()
		var fw := Vector2(-sin(float(e[1])), -cos(float(e[1])))
		var hf := Ground.h(q.x + fw.x * 2.0, q.y + fw.y * 2.0)
		var hb := Ground.h(q.x - fw.x * 2.0, q.y - fw.y * 2.0)
		holder.position = Vector3(q.x, (hf + hb) * 0.5, q.y)
		holder.rotation = Vector3(atan2(hf - hb, 4.0), float(e[1]), 0.0)
		add_child(holder)
		_lod.append(holder)
		var mid := VehicleModels.pick_traffic(rng, false)
		if mid == "" or CarModel.build_glb(holder, mid, false).is_empty():
			CarModel.build(holder, palette[rng.randi() % palette.size()], false, false)

## Arbolitos jovenes en el separador de la Cra 29 y puestos de venta con sombrilla en los andenes.
func _build_street_life(data: Dictionary, city: CityBuilder) -> void:
	var xf: Array = []
	var cols: Array = []
	for m in city.median_pts:
		var q: Vector2 = m[0]
		var s := rng.randf_range(0.5, 0.7)
		xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), Vector3(q.x, float(m[1]), q.y)))
		cols.append(Color(rng.randf_range(0.45, 0.62), rng.randf_range(0.6, 0.74), rng.randf_range(0.33, 0.5)))
	if xf.size() > 0:
		add_child(_multimesh(_tree_mesh(false), xf, cols))
	# puestos ambulantes
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var umb := [Color(0.85, 0.15, 0.15), Color(0.95, 0.78, 0.15), Color(0.93, 0.55, 0.65), Color(0.2, 0.45, 0.85), Color(0.2, 0.65, 0.4)]
	var count := 0
	for c: CityRoads.Chain in city.roads.chains:
		if c.type != "tertiary":
			continue
		var total: float = c.cum[c.cum.size() - 1]
		var s := rng.randf_range(12.0, 30.0)
		while s < total - 10.0:
			var i := 0
			while i < c.cum.size() - 2 and c.cum[i + 1] < s:
				i += 1
			var t := (s - c.cum[i]) / maxf(c.cum[i + 1] - c.cum[i], 0.01)
			var p: Vector2 = c.P[i].lerp(c.P[i + 1], t)
			var nrm: Vector2 = c.N[i].normalized()
			var sd := 1 if rng.randf() < 0.5 else -1
			if c.med[i] == sd:
				sd = -sd
			var q := p + nrm * float(sd) * (c.hw + 0.12 + 0.85)
			if c.jd[i] > c.jr[i] + 5.0 and not city.point_in_building(q, 0.3):
				var y := Ground.h(q.x, q.y) + 0.14
				var col: Color = umb[rng.randi() % umb.size()]
				var yaw := rng.randf() * TAU
				_box(st, Vector3(q.x, y + 0.85, q.y), Vector3(1.2, 0.07, 0.8), Color(0.85, 0.85, 0.8), yaw)
				_box(st, Vector3(q.x, y + 0.4, q.y), Vector3(1.1, 0.8, 0.7), Color(0.55, 0.45, 0.3), yaw)
				_box(st, Vector3(q.x, y + 1.0, q.y), Vector3(0.04, 2.0, 0.04), Color(0.25, 0.25, 0.25), yaw)
				_box(st, Vector3(q.x, y + 2.05, q.y), Vector3(2.2, 0.06, 2.2), col, yaw)
				_box(st, Vector3(q.x, y + 1.92, q.y), Vector3(1.6, 0.14, 1.6), col.darkened(0.15), yaw)
				_box(st, Vector3(q.x + 0.9, y + 0.25, q.y + 0.2), Vector3(0.5, 0.5, 0.5), Color(0.2, 0.4, 0.8), yaw)
				count += 1
			s += rng.randf_range(34.0, 70.0)
	if count > 0:
		st.set_material(_vc_mat())
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		add_child(mi)

func _tree_mesh_variant(v: int) -> ArrayMesh:
	if v == 0:
		return _tree_mesh(false)
	var tr := SurfaceTool.new()
	tr.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.09
	cyl.bottom_radius = 0.22
	cyl.height = 2.9 if v == 1 else 2.2
	cyl.radial_segments = 6
	cyl.rings = 1
	tr.append_from(cyl, 0, Transform3D(Basis(), Vector3(0, cyl.height * 0.5, 0)))
	tr.set_material(Tex.flat(Color(0.33, 0.23, 0.15), 0.95))
	var lf := SurfaceTool.new()
	lf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blobs: Array = []
	if v == 1:   # copa ancha y baja, tipo guayabo / sauco
		blobs = [[Vector3(0, 3.3, 0), 2.1, 0.7], [Vector3(1.3, 3.5, 0.5), 1.3, 0.7], [Vector3(-1.2, 3.6, -0.6), 1.4, 0.7], [Vector3(0.2, 3.9, -1.1), 1.2, 0.65]]
	else:        # ovalada y alta, tipo urapan
		blobs = [[Vector3(0, 3.9, 0), 1.3, 1.5], [Vector3(0.5, 5.1, 0.2), 1.05, 1.2], [Vector3(-0.5, 4.5, -0.4), 1.0, 1.3]]
	for spec in blobs:
		var sm := SphereMesh.new()
		sm.radius = spec[1]
		sm.height = spec[1] * 2.0
		sm.radial_segments = 8
		sm.rings = 5
		lf.append_from(sm, 0, Transform3D(Basis().scaled(Vector3(1, spec[2], 1)), spec[0]))
	var lm := ShaderMaterial.new()
	lm.shader = load("res://shaders/foliage.gdshader")
	lm.set_shader_parameter("albedo_tex", Tex.get_tex("foliage.png"))
	lf.set_material(lm)
	var mesh := ArrayMesh.new()
	tr.commit(mesh)
	lf.commit(mesh)
	return mesh

func _tree_mesh(tall: bool) -> ArrayMesh:
	var st_trunk := SurfaceTool.new()
	st_trunk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.1
	cyl.bottom_radius = 0.2
	cyl.height = 2.6 if not tall else 3.4
	cyl.radial_segments = 6
	cyl.rings = 1
	st_trunk.append_from(cyl, 0, Transform3D(Basis(), Vector3(0, cyl.height * 0.5, 0)))
	st_trunk.set_material(Tex.flat(Color(0.35, 0.24, 0.15), 0.95))
	var st_leaf := SurfaceTool.new()
	st_leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blobs: Array = []
	if tall:   # forma de eucalipto / cipres
		blobs = [[Vector3(0, 4.6, 0), 1.2, 1.7], [Vector3(0.2, 6.2, 0.1), 1.0, 1.5], [Vector3(-0.2, 7.5, 0), 0.7, 1.2], [Vector3(0.3, 5.2, -0.3), 0.9, 1.3]]
	else:
		blobs = [[Vector3(0, 3.6, 0), 1.7, 0.85], [Vector3(0.9, 4.2, 0.3), 1.2, 0.9], [Vector3(-0.8, 4.3, -0.5), 1.25, 0.9],
			[Vector3(0.1, 5.0, 0.3), 1.0, 0.9], [Vector3(-0.3, 3.4, 0.9), 1.1, 0.85]]
	for spec in blobs:
		var sm := SphereMesh.new()
		sm.radius = spec[1]
		sm.height = spec[1] * 2.0
		sm.radial_segments = 9
		sm.rings = 6
		st_leaf.append_from(sm, 0, Transform3D(Basis().scaled(Vector3(1, spec[2] / spec[1] if tall else spec[2], 1)), spec[0]))
	var lm := ShaderMaterial.new()
	lm.shader = load("res://shaders/foliage.gdshader")
	lm.set_shader_parameter("albedo_tex", Tex.get_tex("foliage.png"))
	st_leaf.set_material(lm)
	var mesh := ArrayMesh.new()
	st_trunk.commit(mesh)
	st_leaf.commit(mesh)
	return mesh

func _build_trees(data: Dictionary, city: CityBuilder) -> void:
	var spots: Array = []
	# arboles de calle
	for r in data["roads"]:
		if r["type"] != "residential" and r["type"] != "tertiary":
			continue
		var pts: Array = r["pts"]
		var hw: float = float(r["w"]) * 0.5
		var cum := 0.0
		var nxt := rng.randf_range(5.0, 15.0)
		for i in range(pts.size() - 1):
			var a := _v2(pts[i])
			var b := _v2(pts[i + 1])
			var l := a.distance_to(b)
			if l < 0.01:
				continue
			var d := (b - a) / l
			var right := Vector2(-d.y, d.x)
			while nxt <= cum + l:
				var p := a + d * (nxt - cum)
				var q := p + right * (hw + 0.75) * (1.0 if rng.randf() < 0.5 else -1.0)
				if rng.randf() < 0.4 and not city.point_in_building(q, 1.0) and not city.near_junction(q, 9.0):
					spots.append(q)
				nxt += rng.randf_range(16.0, 26.0)
			cum += l
	# arboles en parques
	for ar in data["areas"]:
		if ar["kind"] != "park":
			continue
		var poly := PackedVector2Array()
		for p in ar["pts"]:
			poly.append(_v2(p))
		if poly.size() < 3:
			continue
		var mn := poly[0]
		var mx := poly[0]
		var area := 0.0
		for i in poly.size():
			mn = Vector2(minf(mn.x, poly[i].x), minf(mn.y, poly[i].y))
			mx = Vector2(maxf(mx.x, poly[i].x), maxf(mx.y, poly[i].y))
			var q2 := poly[(i + 1) % poly.size()]
			area += poly[i].x * q2.y - q2.x * poly[i].y
		area = absf(area) * 0.5
		if area < 500.0:
			continue
		var want := mini(int(area / 170.0), 35)
		var tries := 0
		while want > 0 and tries < 300:
			tries += 1
			var q := Vector2(rng.randf_range(mn.x, mx.x), rng.randf_range(mn.y, mx.y))
			if Geometry2D.is_point_in_polygon(q, poly) and not city.point_in_building(q, 1.0):
				spots.append(q)
				want -= 1
	if spots.size() > 2600:
		while spots.size() > 2600:
			spots.remove_at(rng.randi() % spots.size())
	if spots.is_empty():
		return
	var xf: Array = []
	var cols: Array = []
	var xf_t: Array = []
	var cols_t: Array = []
	var body := StaticBody3D.new()
	for q in spots:
		var s := rng.randf_range(0.8, 1.35)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.2), s))
		var col := Color(rng.randf_range(0.34, 0.62), rng.randf_range(0.48, 0.70), rng.randf_range(0.26, 0.48))
		if rng.randf() < 0.3:
			xf_t.append(Transform3D(basis, Vector3(q.x, Ground.h(q.x, q.y), q.y)))
			cols_t.append(col)
		else:
			xf.append(Transform3D(basis, Vector3(q.x, Ground.h(q.x, q.y), q.y)))
			cols.append(col)
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = 0.25
		cy.height = 3.0
		cs.shape = cy
		cs.position = Vector3(q.x, Ground.h(q.x, q.y) + 1.5, q.y)
		body.add_child(cs)
	add_child(body)
	# variantes de forma (copa redonda, ancha y ovalada) para que no se repitan; mismo conteo total
	var groups: Array = [[], [], []]
	var gcols: Array = [[], [], []]
	for i in xf.size():
		var v := rng.randi() % 3
		groups[v].append(xf[i])
		gcols[v].append(cols[i])
	for v in 3:
		if groups[v].size() > 0:
			var mmi := _multimesh(_tree_mesh_variant(v), groups[v], gcols[v])
			add_child(mmi)
			tree_mms.append(mmi)
	if xf_t.size() > 0:
		var mmt := _multimesh(_tree_mesh(true), xf_t, cols_t)
		add_child(mmt)
		tree_mms.append(mmt)
