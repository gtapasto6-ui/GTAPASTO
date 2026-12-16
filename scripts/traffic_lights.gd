class_name TrafficLights
extends Node3D
## Semaforos urbanos funcionales y sincronizados en intersecciones principales de Pasto.
## Ciclo realista: Verde (14 s) -> Amarillo (3 s) -> Rojo (17 s), con fases ortogonales (N-S vs E-O)
## coherentes para vehiculos y peatones. Materiales compartidos y culling por distancia.

const CYCLE := 34.0
const GREEN_DUR := 14.0
const YELLOW_DUR := 3.0
const MAX_INTERSECTIONS := 48
const VIS_DIST := 180.0
const GLB_SEMAFORO := "res://assets/blender/props/semaforo_pasto.glb"

static var instance: TrafficLights = null
static var _sc_semaforo: PackedScene = null
static var _sc_semaforo_tried := false

var intersections: Array = []   # Array[{pos: Vector2, phase_offset: float}]
var vehicles_stopped_events := 0
var peds_stopped_events := 0
var _t := 0.0
var _mat_ns_g: StandardMaterial3D
var _mat_ns_y: StandardMaterial3D
var _mat_ns_r: StandardMaterial3D
var _mat_ew_g: StandardMaterial3D
var _mat_ew_y: StandardMaterial3D
var _mat_ew_r: StandardMaterial3D

func _exit_tree() -> void:
	if instance == self:
		instance = null

func build(city: CityBuilder) -> void:
	instance = self
	if city == null or city.roads == null:
		return
	_init_mats()
	_pick_intersections(city)
	if intersections.is_empty():
		return
	var m_pole := Tex.flat(Color(0.16, 0.17, 0.19), 0.65)
	if not _sc_semaforo_tried:
		_sc_semaforo_tried = true
		if ResourceLoader.exists(GLB_SEMAFORO):
			_sc_semaforo = load(GLB_SEMAFORO) as PackedScene

	if _sc_semaforo != null:
		# Instancia semaforo_pasto.glb (con -colonly y culling por poste individual de 180 m)
		var ns_map := {"SignalPole": m_pole, "LensRed": _mat_ns_r, "LensYellow": _mat_ns_y, "LensGreen": _mat_ns_g}
		var ew_map := {"SignalPole": m_pole, "LensRed": _mat_ew_r, "LensYellow": _mat_ew_y, "LensGreen": _mat_ew_g}
		for it in intersections:
			var p: Vector2 = it["pos"]
			var y := Ground.h(p.x, p.y)
			_spawn_glb_pole(Vector3(p.x + 5.2, y, p.y + 5.2), 0.0, ns_map)
			_spawn_glb_pole(Vector3(p.x - 5.2, y, p.y - 5.2), PI * 0.5, ew_map)
	else:
		var st_pole := SurfaceTool.new()
		st_pole.begin(Mesh.PRIMITIVE_TRIANGLES)
		var st_ns_g := SurfaceTool.new(); st_ns_g.begin(Mesh.PRIMITIVE_TRIANGLES)
		var st_ns_y := SurfaceTool.new(); st_ns_y.begin(Mesh.PRIMITIVE_TRIANGLES)
		var st_ns_r := SurfaceTool.new(); st_ns_r.begin(Mesh.PRIMITIVE_TRIANGLES)
		var st_ew_g := SurfaceTool.new(); st_ew_g.begin(Mesh.PRIMITIVE_TRIANGLES)
		var st_ew_y := SurfaceTool.new(); st_ew_y.begin(Mesh.PRIMITIVE_TRIANGLES)
		var st_ew_r := SurfaceTool.new(); st_ew_r.begin(Mesh.PRIMITIVE_TRIANGLES)
		for it in intersections:
			var p: Vector2 = it["pos"]
			var y := Ground.h(p.x, p.y)
			_add_signal_pole(st_pole, st_ns_r, st_ns_y, st_ns_g, Vector3(p.x + 5.2, y, p.y + 5.2), 0.0)
			_add_signal_pole(st_pole, st_ew_r, st_ew_y, st_ew_g, Vector3(p.x - 5.2, y, p.y - 5.2), PI * 0.5)
		_commit(st_pole, m_pole)
		_commit(st_ns_g, _mat_ns_g)
		_commit(st_ns_y, _mat_ns_y)
		_commit(st_ns_r, _mat_ns_r)
		_commit(st_ew_g, _mat_ew_g)
		_commit(st_ew_y, _mat_ew_y)
		_commit(st_ew_r, _mat_ew_r)
	_apply_phase()

func _spawn_glb_pole(pos: Vector3, yaw: float, mat_map: Dictionary) -> void:
	var inst := _sc_semaforo.instantiate() as Node3D
	inst.position = pos
	inst.rotation = Vector3(0.0, yaw, 0.0)
	add_child(inst)
	for n in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.visibility_range_end = VIS_DIST
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(s)
				if sm != null and mat_map.has(sm.resource_name):
					mi.set_surface_override_material(s, mat_map[sm.resource_name])

func _init_mats() -> void:
	_mat_ns_g = _lens_mat(Color(0.15, 0.95, 0.30))
	_mat_ns_y = _lens_mat(Color(1.0, 0.82, 0.12))
	_mat_ns_r = _lens_mat(Color(0.98, 0.18, 0.15))
	_mat_ew_g = _lens_mat(Color(0.15, 0.95, 0.30))
	_mat_ew_y = _lens_mat(Color(1.0, 0.82, 0.12))
	_mat_ew_r = _lens_mat(Color(0.98, 0.18, 0.15))

func _lens_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.0
	m.roughness = 0.2
	return m

func _pick_intersections(city: CityBuilder) -> void:
	var counts := {}
	for c: CityRoads.Chain in city.roads.chains:
		if not (c.type in ["primary", "secondary", "tertiary"]):
			continue
		for pt in [c.P[0], c.P[c.P.size() - 1]]:
			var k := Vector2i(int(round(pt.x / 6.0)), int(round(pt.y / 6.0)))
			counts[k] = int(counts.get(k, 0)) + 1
	var candidates: Array = []
	for k in counts:
		if int(counts[k]) >= 3:
			var p := Vector2(float(k.x) * 6.0, float(k.y) * 6.0)
			if not city.point_in_building(p, 2.0):
				candidates.append(p)
	candidates.sort_custom(func(a: Vector2, b: Vector2): return a.length_squared() < b.length_squared())
	for p in candidates:
		var too_close := false
		for ex in intersections:
			if (ex["pos"] as Vector2).distance_squared_to(p) < 120.0 * 120.0:
				too_close = true
				break
		if not too_close:
			intersections.append({"pos": p, "phase_offset": 0.0})
			if intersections.size() >= MAX_INTERSECTIONS:
				break

func _add_box(st: SurfaceTool, c: Vector3, sz: Vector3, yaw: float) -> void:
	var bm := BoxMesh.new()
	bm.size = sz
	st.append_from(bm, 0, Transform3D(Basis(Vector3.UP, yaw), c))

func _add_signal_pole(st_p: SurfaceTool, st_r: SurfaceTool, st_y: SurfaceTool, st_g: SurfaceTool, base: Vector3, yaw: float) -> void:
	var bs := Basis(Vector3.UP, yaw)
	_add_box(st_p, base + Vector3(0, 2.7, 0), Vector3(0.18, 5.4, 0.18), yaw)
	_add_box(st_p, base + Vector3(0, 5.2, 0) + bs * Vector3(-1.4, 0, 0), Vector3(2.9, 0.14, 0.14), yaw)
	var head := base + Vector3(0, 4.95, 0) + bs * Vector3(-2.4, 0, 0)
	_add_box(st_p, head, Vector3(0.38, 1.05, 0.34), yaw)
	_add_box(st_r, head + Vector3(0, 0.30, 0) + bs * Vector3(0, 0, 0.18), Vector3(0.22, 0.22, 0.06), yaw)
	_add_box(st_y, head + bs * Vector3(0, 0, 0.18), Vector3(0.22, 0.22, 0.06), yaw)
	_add_box(st_g, head + Vector3(0, -0.30, 0) + bs * Vector3(0, 0, 0.18), Vector3(0.22, 0.22, 0.06), yaw)

func _commit(st: SurfaceTool, mat: Material) -> void:
	var mesh := st.commit()
	if mesh == null or mesh.get_surface_count() == 0:
		return
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.visibility_range_end = VIS_DIST
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _process(delta: float) -> void:
	_t = fmod(_t + delta, CYCLE)
	_apply_phase()

func current_state_ns() -> String:
	if _t < GREEN_DUR:
		return "GREEN"
	if _t < GREEN_DUR + YELLOW_DUR:
		return "YELLOW"
	return "RED"

func current_state_ew() -> String:
	var tew := fmod(_t + CYCLE * 0.5, CYCLE)
	if tew < GREEN_DUR:
		return "GREEN"
	if tew < GREEN_DUR + YELLOW_DUR:
		return "YELLOW"
	return "RED"

func is_red_for(pos: Vector2, dir: Vector2) -> bool:
	var ns := absf(dir.y) >= absf(dir.x)
	var st := current_state_ns() if ns else current_state_ew()
	if st != "RED":
		return false
	for it in intersections:
		if (it["pos"] as Vector2).distance_squared_to(pos) < 18.0 * 18.0:
			return true
	return false

## Verdadero cuando un vehiculo se aproxima a la linea de pare (7..19 m) de un semaforo en ROJO.
## Si ya entro al cruce (< 7 m), devuelve false para despejar la interseccion sin atascos.
func should_stop_vehicle(pos: Vector2, dir: Vector2) -> bool:
	var ns := absf(dir.y) >= absf(dir.x)
	var st := current_state_ns() if ns else current_state_ew()
	if st != "RED":
		return false
	var dnorm := dir.normalized()
	for it in intersections:
		var ip: Vector2 = it["pos"]
		var to := ip - pos
		var d2 := to.length_squared()
		if d2 >= 49.0 and d2 <= 361.0:
			if to.normalized().dot(dnorm) > 0.55:
				vehicles_stopped_events += 1
				return true
	return false

## Verdadero cuando un peaton se acerca a un cruce peatonal (6..13 m) con luz en ROJO para su eje.
func should_stop_pedestrian(pos: Vector2, dir: Vector2) -> bool:
	var ns := absf(dir.y) >= absf(dir.x)
	var st := current_state_ns() if ns else current_state_ew()
	if st != "RED":
		return false
	var dnorm := dir.normalized()
	for it in intersections:
		var ip: Vector2 = it["pos"]
		var to := ip - pos
		var d2 := to.length_squared()
		if d2 >= 36.0 and d2 <= 169.0:
			if to.normalized().dot(dnorm) > 0.65:
				peds_stopped_events += 1
				return true
	return false

func _apply_phase() -> void:
	var ns := current_state_ns()
	var ew := current_state_ew()
	_mat_ns_g.emission_energy_multiplier = 3.2 if ns == "GREEN" else 0.05
	_mat_ns_y.emission_energy_multiplier = 3.2 if ns == "YELLOW" else 0.05
	_mat_ns_r.emission_energy_multiplier = 3.2 if ns == "RED" else 0.05
	_mat_ew_g.emission_energy_multiplier = 3.2 if ew == "GREEN" else 0.05
	_mat_ew_y.emission_energy_multiplier = 3.2 if ew == "YELLOW" else 0.05
	_mat_ew_r.emission_energy_multiplier = 3.2 if ew == "RED" else 0.05
