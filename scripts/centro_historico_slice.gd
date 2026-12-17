class_name CentroHistoricoSlice
extends Node3D
## Primera Vertical Slice artistica de GTA PASTO: Plaza de Narino y Centro Historico.
## Construye la explanada adoquinada, el Monumento a Antonio Narino (aproximacion arquitectonica),
## mobiliario urbano republicano (bancas, faroles de doble globo, jardineras) y fachada emblematica
## aproximada inspirada en los templos republicanos del Centro Historico de Pasto.
## Optimizado para GL Compatibility con materiales PBR compartidos, colisiones simplificadas y culling por distancia.

const PLAZA_CENTER := Vector2(0.0, 0.0)
const VIS_DIST := 420.0
const GLB_MONUMENTO := "res://assets/blender/landmarks/monumento_narino.glb"
const GLB_BANCA := "res://assets/blender/props/banca_plaza_narino.glb"
const GLB_FAROL := "res://assets/blender/props/farol_republicano.glb"

static var _glb_cache: Dictionary = {}

static func _load_glb(path: String) -> PackedScene:
	if not _glb_cache.has(path):
		_glb_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _glb_cache[path] as PackedScene

func _configure_glb_instance(inst: Node3D, mat_map: Dictionary, vis_end: float, cast_shadow: bool) -> void:
	for n in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.visibility_range_end = vis_end
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(s)
				if sm != null and mat_map.has(sm.resource_name):
					mi.set_surface_override_material(s, mat_map[sm.resource_name])
		_lod_nodes.append(mi)

var lamp_mat: StandardMaterial3D
var pool_mat: StandardMaterial3D
var _pbr: Dictionary = {}
var _lod_nodes: Array = []

func build(city: CityBuilder) -> void:
	_pbr = PastoArchitecture.build_pbr_library()
	lamp_mat = StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(0.98, 0.94, 0.84)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.80, 0.42)
	lamp_mat.emission_energy_multiplier = 0.2
	lamp_mat.roughness = 0.25
	pool_mat = StandardMaterial3D.new()
	pool_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pool_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pool_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pool_mat.albedo_texture = Tex.radial_glow()
	pool_mat.albedo_color = Color(1.0, 0.78, 0.40, 0.0)
	pool_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	_build_plaza_esplanade()
	_build_monumento_narino()
	_build_republican_furniture()
	_build_emblematic_temple(city)

func set_night_factor(night: float) -> void:
	var nf := clampf(night, 0.0, 1.0)
	if lamp_mat != null:
		lamp_mat.emission_energy_multiplier = lerpf(0.15, 3.4, nf)
	if pool_mat != null:
		pool_mat.albedo_color = Color(1.0, 0.78, 0.40, nf * 0.48)

func _add_box(st: SurfaceTool, c: Vector3, sz: Vector3, yaw := 0.0) -> void:
	var bm := BoxMesh.new()
	bm.size = sz
	st.append_from(bm, 0, Transform3D(Basis(Vector3.UP, yaw), c))

func _add_cyl(st: SurfaceTool, c: Vector3, r_top: float, r_bot: float, h: float, segs := 10) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	st.append_from(cm, 0, Transform3D(Basis(), c))

func _commit_mi(st: SurfaceTool, mat: Material, cast_shadow := true, vis_end := VIS_DIST) -> MeshInstance3D:
	var mesh := st.commit()
	if mesh == null or mesh.get_surface_count() == 0:
		return null
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.visibility_range_end = vis_end
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_lod_nodes.append(mi)
	return mi

func _build_plaza_esplanade() -> void:
	# Explanada adoquinada de Plaza de Narino (32 x 32 m), adaptada al terreno SRTM con faldon de piedra
	var half := 16.0
	var steps := 4
	var st_pave := SurfaceTool.new()
	st_pave.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_curb := SurfaceTool.new()
	st_curb.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cell := (half * 2.0) / float(steps)
	for iz in steps:
		for ix in steps:
			var x0 := -half + ix * cell
			var x1 := x0 + cell
			var z0 := -half + iz * cell
			var z1 := z0 + cell
			var y00 := Ground.h(x0, z0) + 0.08
			var y10 := Ground.h(x1, z0) + 0.08
			var y11 := Ground.h(x1, z1) + 0.08
			var y01 := Ground.h(x0, z1) + 0.08
			var p00 := Vector3(x0, y00, z0)
			var p10 := Vector3(x1, y10, z0)
			var p11 := Vector3(x1, y11, z1)
			var p01 := Vector3(x0, y01, z1)
			for tri in [[p00, p10, p11], [p00, p11, p01]]:
				for v: Vector3 in tri:
					st_pave.set_normal(Vector3.UP)
					st_pave.set_uv(Vector2(v.x / 2.5, v.z / 2.5))
					st_pave.add_vertex(v)
	# Bordillo perimetral de piedra volcanica anclado al terreno
	var corners := [
		Vector2(-half, -half), Vector2(half, -half),
		Vector2(half, half), Vector2(-half, half),
	]
	for k in 4:
		var a: Vector2 = corners[k]
		var b: Vector2 = corners[(k + 1) % 4]
		var mid := (a + b) * 0.5
		var l := a.distance_to(b)
		var yaw := atan2(-(b.y - a.y), b.x - a.x)
		var ym := Ground.h(mid.x, mid.y)
		_add_box(st_curb, Vector3(mid.x, ym - 0.12, mid.y), Vector3(l + 0.4, 0.52, 0.42), yaw)

	# Senderos radiales en cruz adaptados punto a punto al relieve SRTM (0 geometria flotante)
	var cw := 1.6
	for iz in steps:
		var z0 := -half + iz * cell
		var z1 := z0 + cell
		var q00 := Vector3(-cw, Ground.h(-cw, z0) + 0.10, z0)
		var q10 := Vector3(cw, Ground.h(cw, z0) + 0.10, z0)
		var q11 := Vector3(cw, Ground.h(cw, z1) + 0.10, z1)
		var q01 := Vector3(-cw, Ground.h(-cw, z1) + 0.10, z1)
		for tri in [[q00, q10, q11], [q00, q11, q01]]:
			for v: Vector3 in tri:
				st_curb.set_normal(Vector3.UP)
				st_curb.set_uv(Vector2(v.x / 2.0, v.z / 2.0))
				st_curb.add_vertex(v)
	for ix in steps:
		var x0 := -half + ix * cell
		var x1 := x0 + cell
		var q00 := Vector3(x0, Ground.h(x0, -cw) + 0.10, -cw)
		var q10 := Vector3(x1, Ground.h(x1, -cw) + 0.10, -cw)
		var q11 := Vector3(x1, Ground.h(x1, cw) + 0.10, cw)
		var q01 := Vector3(x0, Ground.h(x0, cw) + 0.10, cw)
		for tri in [[q00, q10, q11], [q00, q11, q01]]:
			for v: Vector3 in tri:
				st_curb.set_normal(Vector3.UP)
				st_curb.set_uv(Vector2(v.x / 2.0, v.z / 2.0))
				st_curb.add_vertex(v)

	st_pave.generate_tangents()
	_commit_mi(st_pave, _pbr["paver_plaza"], false, VIS_DIST)
	_commit_mi(st_curb, _pbr["stone_andean"], false, VIS_DIST)

func _build_monumento_narino() -> void:
	# Monumento a Antonio Narino en el centro (0, 0) usando asset Blender (.glb + -colonly)
	var y0 := Ground.h(0.0, 0.0) + 0.08
	var st_iron := SurfaceTool.new()
	st_iron.begin(Mesh.PRIMITIVE_TRIANGLES)

	var sc := _load_glb(GLB_MONUMENTO)
	if sc != null:
		var inst := sc.instantiate() as Node3D
		inst.name = "MonumentoNarinoGLB"
		inst.position = Vector3(0.0, y0, 0.0)
		add_child(inst)
		_configure_glb_instance(inst, {
			"AndeanStone": _pbr["stone_andean"],
			"BronzeStatue": _pbr["bronze_statue"],
		}, VIS_DIST, true)
	else:
		# Fallback procedural si faltara el GLB
		var st_stone := SurfaceTool.new()
		st_stone.begin(Mesh.PRIMITIVE_TRIANGLES)
		var st_bronze := SurfaceTool.new()
		st_bronze.begin(Mesh.PRIMITIVE_TRIANGLES)
		_add_cyl(st_stone, Vector3(0, y0 + 0.14, 0), 4.2, 4.35, 0.28, 8)
		_add_cyl(st_stone, Vector3(0, y0 + 0.42, 0), 3.45, 3.6, 0.28, 8)
		_add_cyl(st_stone, Vector3(0, y0 + 0.70, 0), 2.75, 2.9, 0.28, 8)
		_add_box(st_stone, Vector3(0, y0 + 1.45, 0), Vector3(2.2, 1.25, 2.2))
		_add_box(st_stone, Vector3(0, y0 + 3.25, 0), Vector3(1.55, 1.95, 1.55))
		_add_cyl(st_bronze, Vector3(0, y0 + 5.15, 0), 0.36, 0.44, 1.45, 10)
		_commit_mi(st_stone, _pbr["stone_andean"], true, VIS_DIST)
		_commit_mi(st_bronze, _pbr["bronze_statue"], true, VIS_DIST)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = 4.4
		cy.height = 5.0
		cs.shape = cy
		cs.position = Vector3(0, y0 + 2.5, 0)
		body.add_child(cs)
		add_child(body)

	# Reja perimetral de hierro forjado (8 pilares)
	for k in 8:
		var a := TAU * float(k) / 8.0 + PI / 8.0
		var p := Vector3(cos(a) * 4.55, y0 + 0.55, sin(a) * 4.55)
		_add_cyl(st_iron, p, 0.05, 0.06, 1.1, 6)
		var a2 := TAU * float((k + 1) % 8) / 8.0 + PI / 8.0
		var p2 := Vector3(cos(a2) * 4.55, y0 + 0.85, sin(a2) * 4.55)
		var mid := (p + p2) * 0.5
		mid.y = y0 + 0.85
		var l := Vector2(p.x, p.z).distance_to(Vector2(p2.x, p2.z))
		var yaw := atan2(-(p2.z - p.z), p2.x - p.x)
		_add_box(st_iron, mid, Vector3(l, 0.05, 0.05), yaw)
		_add_box(st_iron, Vector3(mid.x, y0 + 0.35, mid.z), Vector3(l, 0.05, 0.05), yaw)

	_commit_mi(st_iron, _pbr["wrought_iron"], false, 240.0)

func _build_republican_furniture() -> void:
	# 4 jardineras en esquinas, 8 bancas de hierro/madera y 8 faroles republicanos de doble globo
	var st_stone := SurfaceTool.new()
	st_stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_wood := SurfaceTool.new()
	st_wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_iron := SurfaceTool.new()
	st_iron.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_lamp := SurfaceTool.new()
	st_lamp.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_bush := SurfaceTool.new()
	st_bush.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 4 jardineras con setos ornamentales
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var cx: float = float(sx) * 10.5
			var cz: float = float(sz) * 10.5
			var y := Ground.h(cx, cz) + 0.08
			_add_box(st_stone, Vector3(cx, y + 0.25, cz), Vector3(5.4, 0.5, 5.4))
			_add_box(st_bush, Vector3(cx, y + 0.65, cz), Vector3(4.6, 0.55, 4.6))
			# Arbol ornamental central en jardinera con copa organica multilobulada
			_add_cyl(st_wood, Vector3(cx, y + 2.2, cz), 0.14, 0.22, 3.6, 7)
			var crown_lobes := [
				[Vector3(0.0, 4.4, 0.0), 1.65, 2.7],
				[Vector3(0.85, 4.1, 0.55), 1.15, 2.0],
				[Vector3(-0.80, 4.15, 0.45), 1.10, 1.9],
				[Vector3(0.25, 4.2, -0.85), 1.15, 2.0],
				[Vector3(-0.35, 5.05, -0.15), 1.10, 1.8],
			]
			for lb in crown_lobes:
				var sm := SphereMesh.new()
				sm.radius = float(lb[1])
				sm.height = float(lb[2])
				sm.radial_segments = 8
				sm.rings = 5
				st_bush.append_from(sm, 0, Transform3D(Basis(), Vector3(cx, y, cz) + (lb[0] as Vector3)))

	# 8 bancas republicanas (Blender GLB + -colonly, materiales PBR compartidos)
	var bench_specs := [
		[Vector2(-6.5, -12.8), 0.0], [Vector2(6.5, -12.8), 0.0],
		[Vector2(-6.5, 12.8), PI], [Vector2(6.5, 12.8), PI],
		[Vector2(-12.8, -6.5), PI * 0.5], [Vector2(-12.8, 6.5), PI * 0.5],
		[Vector2(12.8, -6.5), -PI * 0.5], [Vector2(12.8, 6.5), -PI * 0.5],
	]
	var sc_banca := _load_glb(GLB_BANCA)
	for sp in bench_specs:
		var p: Vector2 = sp[0]
		var yaw: float = sp[1]
		var y := Ground.h(p.x, p.y) + 0.08
		if sc_banca != null:
			var binst := sc_banca.instantiate() as Node3D
			binst.position = Vector3(p.x, y, p.y)
			binst.rotation = Vector3(0.0, yaw, 0.0)
			add_child(binst)
			_configure_glb_instance(binst, {
				"WoodRepublican": _pbr["wood_republican"],
				"WroughtIron": _pbr["wrought_iron"],
			}, 220.0, false)
		else:
			var bs := Basis(Vector3.UP, yaw)
			_add_box(st_wood, Vector3(p.x, y + 0.45, p.y), Vector3(2.1, 0.08, 0.55), yaw)
			var back := Vector3(p.x, y + 0.80, p.y) + bs * Vector3(0, 0, -0.24)
			_add_box(st_wood, back, Vector3(2.1, 0.42, 0.07), yaw)
			for lx in [-0.85, 0.85]:
				var lp := Vector3(p.x, y + 0.25, p.y) + bs * Vector3(lx, 0, 0)
				_add_box(st_iron, lp, Vector3(0.08, 0.50, 0.52), yaw)

	# 8 faroles republicanos de doble globo (Blender GLB + emisivo sincronizado con DayNight + halo en piso)
	var sc_farol := _load_glb(GLB_FAROL)
	var st_pool := SurfaceTool.new()
	st_pool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 8:
		var ang := TAU * float(k) / 8.0 + PI / 8.0
		var px := cos(ang) * 14.4
		var pz := sin(ang) * 14.4
		var y := Ground.h(px, pz) + 0.08
		if sc_farol != null:
			var finst := sc_farol.instantiate() as Node3D
			finst.position = Vector3(px, y, pz)
			finst.rotation = Vector3(0.0, ang, 0.0)
			add_child(finst)
			_configure_glb_instance(finst, {
				"WroughtIron": _pbr["wrought_iron"],
				"LampGlobe": lamp_mat,
			}, 260.0, false)
		else:
			_add_cyl(st_iron, Vector3(px, y + 0.4, pz), 0.14, 0.22, 0.8, 6)
			_add_cyl(st_iron, Vector3(px, y + 2.5, pz), 0.06, 0.10, 3.8, 6)
			_add_box(st_iron, Vector3(px, y + 4.35, pz), Vector3(1.15, 0.07, 0.07), ang)
			var bs := Basis(Vector3.UP, ang)
			for gx in [-0.52, 0.52]:
				var gp := Vector3(px, y + 4.62, pz) + bs * Vector3(gx, 0, 0)
				var gl := SphereMesh.new()
				gl.radius = 0.20
				gl.height = 0.40
				gl.radial_segments = 6
				gl.rings = 4
				st_lamp.append_from(gl, 0, Transform3D(Basis(), gp))
		var pm := PlaneMesh.new()
		pm.size = Vector2(9.5, 9.5)
		st_pool.append_from(pm, 0, Transform3D(Basis(), Vector3(px, y + 0.06, pz)))

	var m_bush := ShaderMaterial.new()
	m_bush.shader = load("res://shaders/foliage.gdshader")
	m_bush.set_shader_parameter("albedo_tex", Tex.get_tex("grass2.png"))
	m_bush.set_shader_parameter("wind", 0.9)
	m_bush.set_shader_parameter("tint", Color(0.76, 0.94, 0.72))
	_commit_mi(st_stone, _pbr["stone_andean"], false, 240.0)
	_commit_mi(st_wood, _pbr["wood_republican"], false, 220.0)
	_commit_mi(st_iron, _pbr["wrought_iron"], false, 220.0)
	_commit_mi(st_lamp, lamp_mat, false, 260.0)
	_commit_mi(st_pool, pool_mat, false, 220.0)
	_commit_mi(st_bush, m_bush, false, 260.0)

	# Sombras de contacto (blob shadows) bajo bancas, faroles y base del monumento (Fase 12 N2.5)
	var st_cshad := SurfaceTool.new()
	st_cshad.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cshad_mat := StandardMaterial3D.new()
	cshad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cshad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cshad_mat.albedo_texture = Tex.radial_glow()
	cshad_mat.albedo_color = Color(0.02, 0.03, 0.05, 0.42)
	cshad_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var pm_m := PlaneMesh.new()
	pm_m.size = Vector2(9.6, 9.6)
	st_cshad.append_from(pm_m, 0, Transform3D(Basis(), Vector3(0.0, Ground.h(0.0, 0.0) + 0.145, 0.0)))
	var pm_b := PlaneMesh.new()
	pm_b.size = Vector2(2.7, 1.35)
	for bs in bench_specs:
		var p2: Vector2 = bs[0]
		st_cshad.append_from(pm_b, 0, Transform3D(Basis(Vector3.UP, float(bs[1])), Vector3(p2.x, Ground.h(p2.x, p2.y) + 0.142, p2.y)))
	var pm_l := PlaneMesh.new()
	pm_l.size = Vector2(1.4, 1.4)
	for k in 8:
		var ang := TAU * float(k) / 8.0 + PI / 8.0
		var px := cos(ang) * 14.4
		var pz := sin(ang) * 14.4
		st_cshad.append_from(pm_l, 0, Transform3D(Basis(), Vector3(px, Ground.h(px, pz) + 0.143, pz)))
	_commit_mi(st_cshad, cshad_mat, false, 180.0)

func _build_emblematic_temple(_city: CityBuilder) -> void:
	# Reconstruccion arquitectonica aproximada de fachada religiosa/republicana en el borde norte
	# de Plaza de Narino (referencia: Templo de San Juan Bautista / Catedral de Pasto).
	# Alineada al frente sur de la manzana norte (2.5, -39.5) sin desplazar la huella OSM.
	var cx := 2.5
	var cz := -39.2
	var y0 := Ground.h(cx, cz) - 0.15
	var st_ivory := SurfaceTool.new()
	st_ivory.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_ochre := SurfaceTool.new()
	st_ochre.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_tile := SurfaceTool.new()
	st_tile.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_wood := SurfaceTool.new()
	st_wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_bronze := SurfaceTool.new()
	st_bronze.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Cuerpo frontal neoclasico / republicano (ancho 24 m, alto 13 m)
	_add_box(st_ivory, Vector3(cx, y0 + 6.5, cz), Vector3(24.0, 13.0, 3.2))
	# Zocalo y cornisas en ocre
	_add_box(st_ochre, Vector3(cx, y0 + 0.9, cz + 1.65), Vector3(24.4, 1.8, 0.28))
	_add_box(st_ochre, Vector3(cx, y0 + 6.8, cz + 1.68), Vector3(24.6, 0.55, 0.36))
	_add_box(st_ochre, Vector3(cx, y0 + 12.9, cz + 1.72), Vector3(24.8, 0.75, 0.48))
	# 6 pilastras verticales
	for px in [-11.0, -6.5, -2.6, 2.6, 6.5, 11.0]:
		_add_box(st_ochre, Vector3(cx + px, y0 + 6.6, cz + 1.66), Vector3(0.85, 12.4, 0.32))
	# 3 portones de madera republicana
	_add_box(st_wood, Vector3(cx, y0 + 2.7, cz + 1.66), Vector3(3.4, 5.2, 0.24))
	_add_box(st_wood, Vector3(cx - 8.6, y0 + 2.3, cz + 1.66), Vector3(2.2, 4.4, 0.24))
	_add_box(st_wood, Vector3(cx + 8.6, y0 + 2.3, cz + 1.66), Vector3(2.2, 4.4, 0.24))
	# Roseton / ventanal central con vitral iluminado y reloj del fronton
	_add_cyl(st_ochre, Vector3(cx, y0 + 9.4, cz + 1.65), 1.75, 1.75, 0.32, 12)
	var st_glow := SurfaceTool.new()
	st_glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_box(st_glow, Vector3(cx, y0 + 9.4, cz + 1.84), Vector3(2.1, 2.1, 0.08))
	_add_box(st_glow, Vector3(cx, y0 + 14.3, cz + 1.66), Vector3(1.3, 1.3, 0.08))
	# Fronton central escalonado
	_add_box(st_ivory, Vector3(cx, y0 + 14.3, cz + 0.2), Vector3(11.0, 2.2, 2.8))
	_add_box(st_ochre, Vector3(cx, y0 + 15.8, cz + 0.2), Vector3(7.0, 1.1, 2.8))
	_add_box(st_tile, Vector3(cx, y0 + 16.5, cz + 0.2), Vector3(7.4, 0.35, 3.1))
	# Dos torres campanario gemelas con campanas y cruces de bronce
	for sx in [-9.2, 9.2]:
		var tx: float = cx + float(sx)
		_add_box(st_ivory, Vector3(tx, y0 + 16.8, cz), Vector3(4.8, 7.6, 4.8))
		_add_box(st_ochre, Vector3(tx, y0 + 20.8, cz), Vector3(5.2, 0.55, 5.2))
		_add_box(st_wood, Vector3(tx, y0 + 17.0, cz + 2.42), Vector3(1.6, 3.2, 0.16))
		_add_box(st_glow, Vector3(tx, y0 + 17.0, cz + 2.52), Vector3(1.1, 2.4, 0.06))
		# Cupula de teja y cruz de bronce
		_add_cyl(st_tile, Vector3(tx, y0 + 22.8, cz), 0.35, 2.55, 3.6, 8)
		_add_box(st_bronze, Vector3(tx, y0 + 25.5, cz), Vector3(0.18, 2.1, 0.18))
		_add_box(st_bronze, Vector3(tx, y0 + 25.9, cz), Vector3(1.15, 0.18, 0.18))

	_commit_mi(st_ivory, _pbr["plaster_ivory"], true, VIS_DIST + 120.0)
	_commit_mi(st_ochre, _pbr["plaster_ochre"], true, VIS_DIST + 120.0)
	_commit_mi(st_tile, _pbr["clay_tile"], true, VIS_DIST + 120.0)
	_commit_mi(st_wood, _pbr["wood_republican"], false, VIS_DIST)
	_commit_mi(st_bronze, _pbr["bronze_statue"], false, VIS_DIST)
	_commit_mi(st_glow, lamp_mat, false, VIS_DIST)

	# Colision simplificada de la fachada emblematica
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(24.0, 14.0, 3.4)
	cs.shape = bx
	cs.position = Vector3(cx, y0 + 7.0, cz)
	body.add_child(cs)
	add_child(body)
