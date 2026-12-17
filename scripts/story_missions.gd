class_name StoryMissions
extends Node
## Cadena de misiones narrativas originales ambientadas exclusivamente en San Juan de Pasto.
## Tecla N = iniciar / consultar mision de historia actual.
## Complementa los trabajos repetibles (Missions, tecla J) y guarda progreso en SaveSystem.

signal progress_changed(step_idx: int, total: int)

const ARRIVE_DIST := 11.0

var w: Node
var step_idx := 0           # indice de mision actual (0 .. MISSIONS.size() - 1)
var active := false
var target_pos := Vector2.ZERO
var target_label := ""
var _marker: Node3D
var _ring: Node3D
var _spin := 0.0
var _flight_t := 0.0

const CHAPTERS := [
	{
		"id": "aranda_intro",
		"title": "1. Primer Día en Nueva Aranda",
		"desc": "Recorre tu barrio y acércate a la Tienda Don Hernando para empezar a hacerte conocer.",
		"kind": "visit_tienda",
		"reward": 120000,
	},
	{
		"id": "hospital_run",
		"title": "2. Urgencia al Hospital Civil",
		"desc": "Lleva insumos médicos desde Nueva Aranda hasta la entrada del Hospital Civil.",
		"kind": "goto_hospital",
		"reward": 180000,
	},
	{
		"id": "barrios_tour",
		"title": "3. Conociendo el Norte de Pasto",
		"desc": "Entrega un encargo cultural en el sector del Cementerio Central.",
		"kind": "goto_cemetery",
		"reward": 220000,
	},
	{
		"id": "aranda_runway",
		"title": "4. Cita en la Avenida Aranda",
		"desc": "Dirígete a la pista de la Avenida Aranda para revisar la avioneta.",
		"kind": "goto_runway",
		"reward": 250000,
	},
	{
		"id": "atriz_flight",
		"title": "5. Alas sobre el Valle de Atriz",
		"desc": "Despega en la avioneta desde la Avenida Aranda y mantén el vuelo 12 segundos contemplando el Galeras.",
		"kind": "fly_plane",
		"reward": 500000,
	},
]

func setup(world: Node) -> void:
	w = world
	_build_marker()

func _build_marker() -> void:
	_marker = Node3D.new()
	add_child(_marker)
	var beam := CylinderMesh.new()
	beam.top_radius = 1.6
	beam.bottom_radius = 1.6
	beam.height = 42.0
	beam.cap_top = false
	beam.cap_bottom = false
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.72, 1.0, 0.30)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = beam
	mi.material_override = mat
	mi.position.y = 21.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.add_child(mi)
	var tor := TorusMesh.new()
	tor.inner_radius = 1.7
	tor.outer_radius = 2.1
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(0.45, 0.85, 1.0, 0.95)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring = MeshInstance3D.new()
	_ring.mesh = tor
	_ring.material_override = rmat
	_ring.position.y = 0.3
	_marker.add_child(_ring)
	_marker.visible = false

func total_count() -> int:
	return CHAPTERS.size()

func completed_count() -> int:
	return clampi(step_idx, 0, CHAPTERS.size())

func is_finished() -> bool:
	return step_idx >= CHAPTERS.size()

func current_chapter() -> Dictionary:
	if is_finished():
		return {}
	return CHAPTERS[step_idx]

func toggle() -> void:
	if is_finished():
		w._show_toast("¡Completaste toda la historia actual de GTA PASTO!  Usa J para trabajos.")
		return
	if active:
		var ch := current_chapter()
		w._show_toast("%s: %s" % [ch["title"], ch["desc"]])
		return
	start_current()

func start_current() -> void:
	if is_finished():
		return
	if w.missions != null and w.missions.active():
		w._show_toast("Termina o cancela tu trabajo actual (J) antes de iniciar la historia.")
		return
	var ch := current_chapter()
	active = true
	_flight_t = 0.0
	var kind := String(ch["kind"])
	match kind:
		"visit_tienda":
			target_pos = _find_portal_pos("tienda")
		"goto_hospital":
			target_pos = w._hospital_spot()
		"goto_cemetery":
			target_pos = _find_place_pos("cemetery")
		"goto_runway":
			target_pos = w.RUNWAY_A
		"fly_plane":
			target_pos = w.RUNWAY_A
	target_label = String(ch["title"])
	_marker.visible = kind != "fly_plane"
	_marker.position = Vector3(target_pos.x, Ground.h(target_pos.x, target_pos.y), target_pos.y)
	if w.gps != null:
		w.gps.set_dest(target_pos, target_label)
	if w.sectors != null:
		w.sectors._sync_city_streaming()
	w._show_toast("HISTORIA — %s\n%s" % [ch["title"], ch["desc"]])
	progress_changed.emit(step_idx, CHAPTERS.size())

func _find_portal_pos(kind: String) -> Vector2:
	if w.interiors != null:
		for pr in w.interiors.portals:
			if String(pr["kind"]) == kind:
				return pr["pos"] as Vector2
	return Vector2(w.player.global_position.x, w.player.global_position.z) + Vector2(20.0, 15.0)

func _find_place_pos(place_kind: String) -> Vector2:
	for pl in w.data.get("places", []):
		if String(pl.get("kind", "")) == place_kind:
			var pts: Array = pl.get("pts", [])
			if not pts.is_empty():
				var c := Vector2.ZERO
				for q in pts:
					c += Vector2(float(q[0]), float(q[1]))
				return c / float(pts.size())
	return w.RUNWAY_B

func _process(delta: float) -> void:
	if not active or w == null or w.player == null or is_finished():
		return
	_spin += delta
	if _ring != null and _marker.visible:
		_ring.scale = Vector3.ONE * (1.0 + 0.14 * sin(_spin * 4.5))
	var ch := current_chapter()
	var kind := String(ch["kind"])
	if kind == "fly_plane":
		if w.in_plane and w.plane != null and not w.plane.on_ground and not w.plane.wrecked:
			_flight_t += delta
			if _flight_t >= 12.0:
				_complete_current()
		return
	var act: Node3D = w.actor()
	var ap := Vector2(act.global_position.x, act.global_position.z)
	if ap.distance_to(target_pos) < ARRIVE_DIST:
		_complete_current()

func _complete_current() -> void:
	if not active or is_finished():
		return
	var ch := current_chapter()
	var reward := int(ch["reward"])
	active = false
	_marker.visible = false
	if w.gps != null:
		w.gps.clear_dest()
	w.wallet.add_cash(reward)
	var barrio: String = w.sectors.current_barrio if w.sectors != null else "Nueva Aranda"
	if w.reputation != null:
		w.reputation.record_story_milestone(barrio)
	if w.dialogue != null:
		w.dialogue.remember_event("Completaste %s en Pasto" % ch["title"])
	step_idx += 1
	progress_changed.emit(step_idx, CHAPTERS.size())
	w._show_toast("¡MISIÓN COMPLETADA!  %s  (+%s)\nPulsa N para la siguiente misión." % [ch["title"], Wallet.fmt(reward)])

func hud_summary() -> String:
	if is_finished():
		return "Historia completada (%d/%d)" % [CHAPTERS.size(), CHAPTERS.size()]
	var ch := current_chapter()
	if not active:
		return "[N] Historia: %s" % ch["title"]
	if String(ch["kind"]) == "fly_plane":
		return "%s  (vuelo: %d/12 s)" % [ch["title"], int(_flight_t)]
	var act: Node3D = w.actor()
	var d := Vector2(act.global_position.x, act.global_position.z).distance_to(target_pos)
	return "%s  (%s)" % [ch["title"], GPS.fmt_dist(d)]

func to_dict() -> Dictionary:
	return {"step_idx": step_idx}

func from_dict(d: Dictionary) -> void:
	step_idx = clampi(int(d.get("step_idx", 0)), 0, CHAPTERS.size())
	active = false
	if _marker != null:
		_marker.visible = false
	progress_changed.emit(step_idx, CHAPTERS.size())
