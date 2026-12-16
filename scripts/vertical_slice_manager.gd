class_name VerticalSliceManager
extends Node3D
## Gestor con streaming por proximidad e histeresis para las 5 Vertical Slices urbanas de GTA PASTO:
##   1. centro_historico  — Plaza de Narino (0.0, 0.0) [delegado a CentroHistoricoSlice]
##   2. teatro_imperial   — Teatro Imperial, Centro Historico (-100.3, 57.2) [aproximacion]
##   3. udenar_torobajo   — Universidad de Narino, Campus Torobajo (-1272.7, -2094.2) [aproximacion]
##   4. hospital_civil    — Hospital Civil de Pasto (1268.2, -601.2) [aproximacion]
##   5. terminal_pasto    — Terminal de Transportes de Pasto (1318.1, 1682.0) [aproximacion]
## Nunca mantiene cargadas todas las slices a la vez: carga a <= 480 m y descarga a > 620 m.

const LOAD_DIST := 480.0
const UNLOAD_DIST := 620.0
const CHECK_INTERVAL := 0.35
const GLB_UDENAR_TOTEM := "res://assets/blender/landmarks/udenar_totem.glb"

static var _sc_udenar_totem: PackedScene = null
static var _sc_udenar_tried := false

const SLICES := {
	"centro_historico": {"name": "Plaza de Nariño / Centro Histórico", "pos": Vector2(0.0, 0.0)},
	"teatro_imperial": {"name": "Teatro Imperial de Pasto", "pos": Vector2(-100.3, 57.2)},
	"udenar_torobajo": {"name": "Universidad de Nariño — Torobajo", "pos": Vector2(-1272.7, -2094.2)},
	"hospital_civil": {"name": "Hospital Civil de Pasto", "pos": Vector2(1268.2, -601.2)},
	"terminal_pasto": {"name": "Terminal de Transportes de Pasto", "pos": Vector2(1318.1, 1682.0)},
}

var w: Node
var _pbr: Dictionary = {}
var _loaded: Dictionary = {}        # id -> Node3D
var _emissives: Dictionary = {}     # id -> Array[StandardMaterial3D]
var _timer := 0.0
var _night := 0.0
var load_count := 0
var unload_count := 0

func setup(world_node: Node) -> void:
	w = world_node
	_pbr = PastoArchitecture.build_pbr_library()
	if w != null and w.focus_node != null:
		update_for_pos(Vector2(w.focus_node.global_position.x, w.focus_node.global_position.z))

func _process(delta: float) -> void:
	if w == null or w.focus_node == null:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = CHECK_INTERVAL
	var fp: Vector3 = w.focus_node.global_position
	update_for_pos(Vector2(fp.x, fp.z))

func update_for_pos(pos2: Vector2) -> void:
	for sid in SLICES:
		var sp: Vector2 = SLICES[sid]["pos"]
		var d := pos2.distance_to(sp)
		if d <= LOAD_DIST and not _loaded.has(sid):
			load_slice(sid)
		elif d > UNLOAD_DIST and _loaded.has(sid):
			unload_slice(sid)

func ensure_slice_loaded(sid: String) -> bool:
	if not SLICES.has(sid):
		return false
	if not _loaded.has(sid):
		load_slice(sid)
	return _loaded.has(sid)

func is_slice_loaded(sid: String) -> bool:
	return _loaded.has(sid)

func loaded_ids() -> Array:
	return _loaded.keys()

func load_slice(sid: String) -> void:
	if _loaded.has(sid) or not SLICES.has(sid):
		return
	var node: Node3D = null
	var em_list: Array = []
	match sid:
		"centro_historico":
			var ch := CentroHistoricoSlice.new()
			ch.name = "Slice_CentroHistorico"
			add_child(ch)
			ch.build(w.city if w != null else null)
			ch.set_night_factor(_night)
			node = ch
		"teatro_imperial":
			node = _build_teatro_imperial(em_list)
		"udenar_torobajo":
			node = _build_udenar_torobajo(em_list)
		"hospital_civil":
			node = _build_hospital_civil(em_list)
		"terminal_pasto":
			node = _build_terminal_pasto(em_list)
	if node != null:
		_loaded[sid] = node
		_emissives[sid] = em_list
		load_count += 1
		set_night_factor(_night)

func unload_slice(sid: String) -> void:
	if not _loaded.has(sid):
		return
	var node: Node = _loaded[sid]
	if node != null and is_instance_valid(node):
		node.queue_free()
	_loaded.erase(sid)
	_emissives.erase(sid)
	unload_count += 1

func set_night_factor(night: float) -> void:
	_night = clampf(night, 0.0, 1.0)
	if _loaded.has("centro_historico"):
		var ch = _loaded["centro_historico"]
		if is_instance_valid(ch) and ch.has_method("set_night_factor"):
			ch.set_night_factor(_night)
	for sid in _emissives:
		for m in _emissives[sid]:
			if m != null:
				(m as StandardMaterial3D).emission_energy_multiplier = lerpf(0.2, 3.0, _night)

# ------------------------------------------------------------ helpers geometricos compartidos
func _make_emissive(col: Color, em_list: Array) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = lerpf(0.2, 3.0, _night)
	m.roughness = 0.25
	em_list.append(m)
	return m

func _add_box(st: SurfaceTool, c: Vector3, sz: Vector3, yaw := 0.0) -> void:
	var bm := BoxMesh.new()
	bm.size = sz
	st.append_from(bm, 0, Transform3D(Basis(Vector3.UP, yaw), c))

func _add_cyl(st: SurfaceTool, c: Vector3, rt: float, rb: float, h: float, segs := 8) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = rt
	cm.bottom_radius = rb
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	st.append_from(cm, 0, Transform3D(Basis(), c))

func _commit(parent: Node3D, st: SurfaceTool, mat: Material, shadow := true, vis := 380.0) -> void:
	var mesh := st.commit()
	if mesh == null or mesh.get_surface_count() == 0:
		return
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.visibility_range_end = vis
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

func _add_col_box(parent: Node3D, c: Vector3, sz: Vector3, yaw := 0.0) -> void:
	var sb := StaticBody3D.new()
	sb.position = c
	sb.rotation = Vector3(0.0, yaw, 0.0)
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = sz
	cs.shape = bx
	sb.add_child(cs)
	parent.add_child(sb)

func _add_sign(parent: Node3D, txt: String, pos: Vector3, yaw: float, col := Color(1.0, 0.96, 0.86), px := 0.012) -> void:
	var lb := Label3D.new()
	lb.text = txt
	lb.font_size = 56
	lb.outline_size = 12
	lb.modulate = col
	lb.outline_modulate = Color(0.08, 0.08, 0.10)
	lb.pixel_size = px
	lb.position = pos
	lb.rotation = Vector3(0.0, yaw, 0.0)
	lb.visibility_range_end = 120.0
	parent.add_child(lb)

# ------------------------------------------------------------ A: UNIVERSIDAD DE NARINO — TOROBAJO
func _build_udenar_torobajo(em_list: Array) -> Node3D:
	# Plazoleta central y entorno institucional en Campus Torobajo (-1272.7, -2094.2),
	# conectando Sinapsis, Facultad de Medicina, Bloque 2 y Bloque 3 sin desplazar huellas OSM.
	var root := Node3D.new()
	root.name = "Slice_UdenarTorobajo"
	add_child(root)

	var cx := -1266.0
	var cz := -2092.0
	var st_pave := SurfaceTool.new()
	st_pave.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_conc := SurfaceTool.new()
	st_conc.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_blue := SurfaceTool.new()
	st_blue.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_wood := SurfaceTool.new()
	st_wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_iron := SurfaceTool.new()
	st_iron.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_lamp := SurfaceTool.new()
	st_lamp.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_green := SurfaceTool.new()
	st_green.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Plazoleta estudiantil adoquinada (16 x 16 m) sobre el terreno SRTM
	var half := 8.0
	var cell := 4.0
	for iz in 4:
		for ix in 4:
			var x0 := cx - half + ix * cell
			var x1 := x0 + cell
			var z0 := cz - half + iz * cell
			var z1 := z0 + cell
			var p00 := Vector3(x0, Ground.h(x0, z0) + 0.07, z0)
			var p10 := Vector3(x1, Ground.h(x1, z0) + 0.07, z0)
			var p11 := Vector3(x1, Ground.h(x1, z1) + 0.07, z1)
			var p01 := Vector3(x0, Ground.h(x0, z1) + 0.07, z1)
			for tri in [[p00, p10, p11], [p00, p11, p01]]:
				for v: Vector3 in tri:
					st_pave.set_normal(Vector3.UP)
					st_pave.set_uv(Vector2(v.x / 2.5, v.z / 2.5))
					st_pave.add_vertex(v)

	# Totem institucional "UNIVERSIDAD DE NARINO - TOROBAJO" (Blender GLB + -colonly, cero roce con edificio vecino)
	var m_blue := Tex.flat(Color(0.14, 0.34, 0.58), 0.75)
	var tx := cx - 2.6
	var tz := cz + 6.5
	var y_tot := Ground.h(tx, tz) + 0.08
	if not _sc_udenar_tried:
		_sc_udenar_tried = true
		if ResourceLoader.exists(GLB_UDENAR_TOTEM):
			_sc_udenar_totem = load(GLB_UDENAR_TOTEM) as PackedScene
	if _sc_udenar_totem != null:
		var tinst := _sc_udenar_totem.instantiate() as Node3D
		tinst.name = "UdenarTotemGLB"
		tinst.position = Vector3(tx, y_tot, tz)
		root.add_child(tinst)
		for n in tinst.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			mi.visibility_range_end = 360.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if mi.mesh != null:
				for s in mi.mesh.get_surface_count():
					var sm := mi.mesh.surface_get_material(s)
					if sm != null and sm.resource_name == "AndeanStone":
						mi.set_surface_override_material(s, _pbr["stone_andean"])
					elif sm != null and sm.resource_name == "UdenarBlue":
						mi.set_surface_override_material(s, m_blue)
	else:
		_add_box(st_conc, Vector3(tx, y_tot + 0.25, tz), Vector3(4.6, 0.5, 1.1))
		_add_box(st_blue, Vector3(tx, y_tot + 2.1, tz), Vector3(4.1, 3.2, 0.45))
		_add_box(st_conc, Vector3(tx, y_tot + 3.85, tz), Vector3(4.5, 0.28, 0.72))
		_add_col_box(root, Vector3(tx, y_tot + 1.8, tz), Vector3(4.5, 3.6, 1.0))
	_add_sign(root, "UNIVERSIDAD DE NARIÑO\nCAMPUS TOROBAJO", Vector3(tx, y_tot + 2.3, tz + 0.26), 0.0, Color.WHITE, 0.0070)

	# Pergola / pasillo cubierto hacia Facultad de Medicina y Bloque 2
	var y_per := Ground.h(cx + 6.5, cz) + 0.08
	for dz in [-4.5, 0.0, 4.5]:
		var py := Ground.h(cx + 6.5, cz + float(dz)) + 0.08
		_add_cyl(st_iron, Vector3(cx + 6.5, py + 1.65, cz + float(dz)), 0.10, 0.12, 3.3, 6)
	_add_box(st_blue, Vector3(cx + 6.5, y_per + 3.35, cz), Vector3(2.4, 0.16, 10.6))

	# 4 bancas universitarias, 2 jardineras y 6 luminarias de campus
	for sx in [-5.5, 5.5]:
		for sz in [-4.5, 4.5]:
			var bx := cx + float(sx)
			var bz := cz + float(sz)
			var by := Ground.h(bx, bz) + 0.08
			_add_box(st_wood, Vector3(bx, by + 0.45, bz), Vector3(2.0, 0.1, 0.55))
			_add_box(st_conc, Vector3(bx - 0.75, by + 0.22, bz), Vector3(0.22, 0.44, 0.50))
			_add_box(st_conc, Vector3(bx + 0.75, by + 0.22, bz), Vector3(0.22, 0.44, 0.50))
	for jx in [-5.8, 5.8]:
		var jy := Ground.h(cx + float(jx), cz) + 0.08
		_add_box(st_conc, Vector3(cx + float(jx), jy + 0.25, cz), Vector3(2.2, 0.5, 3.4))
		_add_box(st_green, Vector3(cx + float(jx), jy + 0.62, cz), Vector3(1.8, 0.45, 3.0))
	for k in 6:
		var ang := TAU * float(k) / 6.0
		var lx := cx + cos(ang) * 7.6
		var lz := cz + sin(ang) * 7.6
		var ly := Ground.h(lx, lz) + 0.08
		_add_cyl(st_iron, Vector3(lx, ly + 2.1, lz), 0.06, 0.09, 4.2, 6)
		_add_box(st_lamp, Vector3(lx, ly + 4.3, lz), Vector3(0.45, 0.16, 0.45))

	var m_green := Tex.flat(Color(0.20, 0.48, 0.24), 0.90)
	var m_lamp := _make_emissive(Color(0.95, 0.96, 1.0), em_list)
	st_pave.generate_tangents()
	_commit(root, st_pave, _pbr["paver_plaza"], false, 360.0)
	_commit(root, st_conc, _pbr["stone_andean"], true, 360.0)
	_commit(root, st_blue, m_blue, true, 360.0)
	_commit(root, st_wood, _pbr["wood_republican"], false, 220.0)
	_commit(root, st_iron, _pbr["wrought_iron"], false, 240.0)
	_commit(root, st_green, m_green, false, 240.0)
	_commit(root, st_lamp, m_lamp, false, 280.0)
	return root

# ------------------------------------------------------------ B: HOSPITAL CIVIL DE PASTO
func _build_hospital_civil(em_list: Array) -> Node3D:
	# Acceso principal, marquesina de Urgencias 24H y bahia de ambulancias en Hospital Civil
	# (BLD 4230 cen=(1268.2, -601.2), frente oeste hacia Carrera 24 en x=1234.2).
	var root := Node3D.new()
	root.name = "Slice_HospitalCivil"
	add_child(root)

	var cx := 1247.5
	var cz := -601.5
	var y0 := Ground.h(cx, cz)
	var st_white := SurfaceTool.new()
	st_white.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_blue := SurfaceTool.new()
	st_blue.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_red := SurfaceTool.new()
	st_red.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_conc := SurfaceTool.new()
	st_conc.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_lamp := SurfaceTool.new()
	st_lamp.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Plataforma de acceso peatonal y rampa hacia Carrera 24
	_add_box(st_conc, Vector3(cx, y0 - 0.10, cz), Vector3(11.0, 0.45, 18.0))
	# Marquesina institucional de Urgencias (cubre bahia de llegada vehicular)
	for dz in [-5.0, 0.0, 5.0]:
		_add_cyl(st_conc, Vector3(cx - 3.6, y0 + 2.2, cz + float(dz)), 0.22, 0.24, 4.4, 8)
		_add_cyl(st_conc, Vector3(cx + 3.6, y0 + 2.2, cz + float(dz)), 0.22, 0.24, 4.4, 8)
	_add_box(st_white, Vector3(cx, y0 + 4.55, cz), Vector3(8.6, 0.55, 13.5))
	_add_box(st_blue, Vector3(cx - 4.32, y0 + 4.55, cz), Vector3(0.12, 0.58, 13.6))
	# Cruz roja iluminada + totem de Urgencias
	_add_box(st_red, Vector3(cx - 4.42, y0 + 5.55, cz), Vector3(0.16, 1.35, 0.38))
	_add_box(st_red, Vector3(cx - 4.42, y0 + 5.55, cz), Vector3(0.16, 0.38, 1.35))
	_add_box(st_lamp, Vector3(cx, y0 + 4.24, cz - 3.0), Vector3(1.8, 0.08, 0.5))
	_add_box(st_lamp, Vector3(cx, y0 + 4.24, cz + 3.0), Vector3(1.8, 0.08, 0.5))
	# Bolardos de proteccion peatonal
	for bz in [-7.5, -5.5, -3.5, 3.5, 5.5, 7.5]:
		_add_cyl(st_blue, Vector3(cx - 5.1, y0 + 0.45, cz + float(bz)), 0.09, 0.11, 0.9, 6)

	_add_col_box(root, Vector3(cx - 3.6, y0 + 2.0, cz - 5.0), Vector3(0.6, 4.0, 0.6))
	_add_col_box(root, Vector3(cx - 3.6, y0 + 2.0, cz + 5.0), Vector3(0.6, 4.0, 0.6))
	_add_sign(root, "HOSPITAL CIVIL DE PASTO\nURGENCIAS 24 HORAS", Vector3(cx - 4.46, y0 + 4.55, cz), -PI * 0.5, Color.WHITE, 0.0085)

	var m_white := Tex.flat(Color(0.96, 0.97, 0.98), 0.72)
	var m_blue := Tex.flat(Color(0.12, 0.42, 0.76), 0.68)
	var m_red := _make_emissive(Color(0.92, 0.16, 0.16), em_list)
	var m_lamp := _make_emissive(Color(0.94, 0.98, 1.0), em_list)
	_commit(root, st_conc, _pbr["stone_andean"], true, 360.0)
	_commit(root, st_white, m_white, true, 360.0)
	_commit(root, st_blue, m_blue, false, 320.0)
	_commit(root, st_red, m_red, false, 320.0)
	_commit(root, st_lamp, m_lamp, false, 260.0)
	return root

# ------------------------------------------------------------ C: TERMINAL DE TRANSPORTES DE PASTO
func _build_terminal_pasto(em_list: Array) -> Node3D:
	# Reconstruccion arquitectonica aproximada de la Terminal de Transportes de Pasto
	# en su lote real (1318.1, 1682.0): edificio principal, taquillas y 6 bahias de autobuses.
	var root := Node3D.new()
	root.name = "Slice_TerminalPasto"
	add_child(root)

	var cx := 1318.1
	var cz := 1682.0
	var y0 := Ground.h(cx, cz)
	var st_conc := SurfaceTool.new()
	st_conc.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_wall := SurfaceTool.new()
	st_wall.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_accent := SurfaceTool.new()
	st_accent.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_glass := SurfaceTool.new()
	st_glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_iron := SurfaceTool.new()
	st_iron.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_lamp := SurfaceTool.new()
	st_lamp.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Plataforma principal de concreto y playa de maniobras
	_add_box(st_conc, Vector3(cx, y0 - 0.15, cz), Vector3(44.0, 0.55, 32.0))
	# Edificio principal de pasajeros (34 x 12 m, alto 7.6 m)
	_add_box(st_wall, Vector3(cx, y0 + 3.8, cz - 7.5), Vector3(34.0, 7.6, 12.0))
	# Cubierta abovedada / franja institucional azul-amarillo
	_add_box(st_accent, Vector3(cx, y0 + 7.9, cz - 7.5), Vector3(35.4, 0.75, 13.2))
	_add_box(st_conc, Vector3(cx, y0 + 8.55, cz - 7.5), Vector3(31.0, 0.65, 10.0))
	# Vestibulo acristalado de acceso norte y taquillas
	_add_box(st_glass, Vector3(cx, y0 + 3.1, cz - 13.55), Vector3(14.0, 5.2, 0.18))
	_add_box(st_glass, Vector3(cx, y0 + 2.8, cz - 1.45), Vector3(24.0, 4.0, 0.18))
	# Marquesina de 6 bahias de abordaje de buses (Plataformas 1 a 6)
	_add_box(st_accent, Vector3(cx, y0 + 5.1, cz + 4.8), Vector3(36.0, 0.35, 11.5))
	for k in 7:
		var bx := cx - 16.5 + float(k) * 5.5
		_add_cyl(st_iron, Vector3(bx, y0 + 2.55, cz + 9.8), 0.18, 0.22, 5.1, 6)
		_add_cyl(st_iron, Vector3(bx, y0 + 2.55, cz + 0.2), 0.18, 0.22, 5.1, 6)
		if k < 6:
			# Anden de abordaje y luminaria de bahia
			_add_box(st_conc, Vector3(bx + 2.75, y0 + 0.22, cz + 2.4), Vector3(1.6, 0.32, 6.2))
			_add_box(st_lamp, Vector3(bx + 2.75, y0 + 4.88, cz + 4.8), Vector3(1.6, 0.08, 0.38))

	_add_col_box(root, Vector3(cx, y0 + 3.8, cz - 7.5), Vector3(34.0, 7.6, 12.0))
	_add_sign(root, "TERMINAL DE TRANSPORTES DE PASTO", Vector3(cx, y0 + 6.8, cz - 13.68), PI, Color(1.0, 0.94, 0.52), 0.011)
	_add_sign(root, "PLATAFORMAS 1 - 6   |   SALIDAS REGIONALES", Vector3(cx, y0 + 5.15, cz + 10.6), 0.0, Color.WHITE, 0.009)

	var m_wall := Tex.mat("concrete.png", Color(0.92, 0.91, 0.88), 0.85, "concrete_n.png")
	var m_accent := Tex.flat(Color(0.16, 0.36, 0.62), 0.68)
	var m_lamp := _make_emissive(Color(1.0, 0.95, 0.80), em_list)
	_commit(root, st_conc, _pbr["stone_andean"], true, 420.0)
	_commit(root, st_wall, m_wall, true, 420.0)
	_commit(root, st_accent, m_accent, true, 420.0)
	_commit(root, st_glass, _pbr["glass_window"], false, 320.0)
	_commit(root, st_iron, _pbr["wrought_iron"], false, 300.0)
	_commit(root, st_lamp, m_lamp, false, 300.0)
	return root

# ------------------------------------------------------------ D: TEATRO IMPERIAL (CENTRO HISTORICO)
func _build_teatro_imperial(em_list: Array) -> Node3D:
	# Reconstruccion arquitectonica aproximada del Teatro Imperial de Pasto
	# alineada a la huella real b12569 (-100.3, 57.2) en el Centro Historico.
	var root := Node3D.new()
	root.name = "Slice_TeatroImperial"
	add_child(root)

	var cx := -100.3
	var cz := 57.2
	var y0 := Ground.h(cx, cz) - 0.15
	var st_ivory := SurfaceTool.new()
	st_ivory.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_burgundy := SurfaceTool.new()
	st_burgundy.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_wood := SurfaceTool.new()
	st_wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_iron := SurfaceTool.new()
	st_iron.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_lamp := SurfaceTool.new()
	st_lamp.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Fachada principal neoclasica mirando hacia el norte (-Z, hacia Calle 14 / Plaza)
	var fz := cz - 9.4
	_add_box(st_ivory, Vector3(cx, y0 + 5.8, fz), Vector3(16.6, 11.6, 1.4))
	# Cornisas, fronton y pilastras ornamentales
	_add_box(st_burgundy, Vector3(cx, y0 + 0.75, fz - 0.74), Vector3(16.9, 1.5, 0.24))
	_add_box(st_burgundy, Vector3(cx, y0 + 5.6, fz - 0.78), Vector3(17.1, 0.45, 0.34))
	_add_box(st_burgundy, Vector3(cx, y0 + 11.5, fz - 0.82), Vector3(17.3, 0.72, 0.44))
	_add_box(st_ivory, Vector3(cx, y0 + 12.6, fz - 0.1), Vector3(9.6, 1.6, 1.3))
	for px in [-7.6, -3.8, 3.8, 7.6]:
		_add_box(st_ivory, Vector3(cx + float(px), y0 + 6.0, fz - 0.76), Vector3(0.72, 10.6, 0.28))
	# Marquesina luminosa clasica y 3 portones de madera
	_add_box(st_burgundy, Vector3(cx, y0 + 4.35, fz - 1.85), Vector3(9.2, 0.85, 2.2))
	_add_box(st_lamp, Vector3(cx, y0 + 4.35, fz - 2.98), Vector3(8.6, 0.55, 0.08))
	for dx in [-2.6, 0.0, 2.6]:
		_add_box(st_wood, Vector3(cx + float(dx), y0 + 1.9, fz - 0.74), Vector3(1.8, 3.6, 0.18))
	# 2 carteleras laterales iluminadas y 2 faroles de acceso
	for sx in [-5.8, 5.8]:
		_add_box(st_iron, Vector3(cx + float(sx), y0 + 2.2, fz - 0.78), Vector3(1.4, 2.0, 0.14))
		_add_box(st_lamp, Vector3(cx + float(sx), y0 + 2.2, fz - 0.86), Vector3(1.15, 1.72, 0.06))

	_add_col_box(root, Vector3(cx, y0 + 5.8, fz), Vector3(16.6, 11.6, 1.6))
	_add_sign(root, "TEATRO IMPERIAL", Vector3(cx, y0 + 4.35, fz - 3.06), PI, Color(0.18, 0.06, 0.06), 0.009)

	var m_burg := Tex.flat(Color(0.56, 0.18, 0.16), 0.78)
	var m_lamp := _make_emissive(Color(1.0, 0.90, 0.62), em_list)
	_commit(root, st_ivory, _pbr["plaster_ivory"], true, 360.0)
	_commit(root, st_burgundy, m_burg, true, 360.0)
	_commit(root, st_wood, _pbr["wood_republican"], false, 240.0)
	_commit(root, st_iron, _pbr["wrought_iron"], false, 240.0)
	_commit(root, st_lamp, m_lamp, false, 280.0)
	return root
