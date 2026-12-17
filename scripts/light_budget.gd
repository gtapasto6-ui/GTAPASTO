class_name LightBudget
extends Node3D
## GTA PASTO — Fase 12 (Bloque N2.1 & N2.6):
##  1. Fake GI mediante luces de rebote (OmniLight3D de corto alcance y baja intensidad)
##     sincronizadas con DayNight, con LOD por distancia que respeta el limite de 8 luces
##     de GL Compatibility (BAJO: 4 activas, MEDIO: 6, ALTO/ULTRA: 8).
##  2. ReflectionProbes estaticos (UPDATE_ONCE, 0 coste por frame) en 4 zonas clave de Pasto.

var w: Node
var _entries: Array = []        # [{pos, node, day_col, night_col, day_e, night_e, indoor}]
var _probes: Array = []         # Array[ReflectionProbe]
var _max_active := 6
var _t := 0.0

func setup(world: Node) -> void:
	w = world
	_build_bounce_lights()

func _add_bounce(p2: Vector2, h_off: float, radius: float, day_col: Color, night_col: Color, day_e: float, night_e: float) -> void:
	var pos := Vector3(p2.x, Ground.h(p2.x, p2.y) + h_off, p2.y)
	var l := OmniLight3D.new()
	l.position = pos
	l.omni_range = radius
	l.omni_attenuation = 1.65
	l.shadow_enabled = false
	l.light_color = day_col
	l.light_energy = day_e
	l.visible = false
	add_child(l)
	_entries.append({
		"pos": pos, "node": l, "day_col": day_col, "night_col": night_col,
		"day_e": day_e, "night_e": night_e,
	})

func _build_bounce_lights() -> void:
	var warm_stone := Color(1.0, 0.86, 0.68)
	var warm_lamp := Color(1.0, 0.72, 0.36)
	var cool_sky := Color(0.76, 0.86, 1.0)
	var hosp_cool := Color(0.84, 0.94, 1.0)

	# Plaza de Narino (rebote calido de adoquines/Catedral de dia + faroles republicanos de noche)
	_add_bounce(Vector2(0.0, 0.0), 2.4, 10.5, warm_stone, warm_lamp, 0.42, 1.05)
	_add_bounce(Vector2(0.0, -14.5), 3.4, 11.0, warm_stone, Color(1.0, 0.80, 0.46), 0.55, 1.25)
	_add_bounce(Vector2(-11.5, -10.5), 2.8, 8.5, warm_stone, warm_lamp, 0.32, 0.95)
	_add_bounce(Vector2(11.5, -10.5), 2.8, 8.5, warm_stone, warm_lamp, 0.32, 0.95)
	_add_bounce(Vector2(-11.5, 10.5), 2.8, 8.5, warm_stone, warm_lamp, 0.32, 0.95)
	_add_bounce(Vector2(11.5, 10.5), 2.8, 8.5, warm_stone, warm_lamp, 0.32, 0.95)

	# Centro Historico / Teatro Imperial (bajo marquesina y esquinas comerciales)
	_add_bounce(Vector2(-100.3, 51.0), 3.2, 9.5, warm_stone, Color(1.0, 0.70, 0.32), 0.45, 1.30)
	_add_bounce(Vector2(-52.0, 26.0), 3.0, 8.0, warm_stone, warm_lamp, 0.35, 0.90)
	_add_bounce(Vector2(48.0, -28.0), 3.0, 8.0, warm_stone, warm_lamp, 0.35, 0.90)

	# Universidad de Narino — Torobajo (plazoleta estudiantil y totem)
	_add_bounce(Vector2(-1268.6, -2085.5), 3.2, 10.0, cool_sky, Color(0.82, 0.90, 1.0), 0.45, 1.05)
	_add_bounce(Vector2(-1278.0, -2095.0), 3.0, 9.0, warm_stone, warm_lamp, 0.35, 0.85)

	# Hospital Civil de Pasto (marquesina de Urgencias 24 horas)
	_add_bounce(Vector2(1260.0, -601.2), 3.5, 11.0, hosp_cool, Color(0.88, 0.96, 1.0), 0.55, 1.35)
	_add_bounce(Vector2(1272.0, -592.0), 3.0, 9.0, hosp_cool, Color(1.0, 0.45, 0.42), 0.30, 0.85)

	# Terminal de Transportes de Pasto (bahias de abordaje)
	_add_bounce(Vector2(1318.1, 1688.0), 3.8, 12.0, warm_stone, Color(1.0, 0.84, 0.58), 0.48, 1.25)
	_add_bounce(Vector2(1306.0, 1692.0), 3.4, 10.0, warm_stone, warm_lamp, 0.38, 1.00)

func _build_reflection_probes() -> void:
	# 3 ReflectionProbes estaticos (UPDATE_ONCE, sin sombras internas para evitar picos al hornear)
	# en 3 zonas clave: Plaza de Narino, Centro Historico y Corredor Comercial / Hospital Civil.
	if not _probes.is_empty():
		return
	var specs := [
		["Probe_PlazaNarino", Vector2(0.0, 0.0), 6.0, Vector3(88.0, 34.0, 88.0)],
		["Probe_CentroHistorico", Vector2(-100.3, 57.2), 6.0, Vector3(95.0, 34.0, 95.0)],
		["Probe_CorredorComercial", Vector2(1268.2, -601.2), 7.0, Vector3(100.0, 36.0, 100.0)],
	]
	for s in specs:
		var p2: Vector2 = s[1]
		var rp := ReflectionProbe.new()
		rp.name = String(s[0])
		rp.position = Vector3(p2.x, Ground.h(p2.x, p2.y) + float(s[2]), p2.y)
		rp.size = s[3] as Vector3
		rp.update_mode = ReflectionProbe.UPDATE_ONCE
		rp.enable_shadows = false
		rp.box_projection = true
		rp.intensity = 0.72
		rp.max_distance = 130.0
		rp.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		add_child(rp)
		_probes.append(rp)

func _clear_reflection_probes() -> void:
	for rp in _probes:
		if is_instance_valid(rp):
			(rp as ReflectionProbe).queue_free()
	_probes.clear()

func set_quality(lv: int) -> void:
	var is_mobile := OS.has_feature("android")
	if is_mobile:
		_max_active = 2
		_clear_reflection_probes()
		return
	_max_active = [4, 6, 8, 8][clampi(lv, 0, 3)]
	if lv >= 1:
		_build_reflection_probes()
	else:
		_clear_reflection_probes()

func _process(delta: float) -> void:
	_t += delta
	if _t < 0.25 or w == null or w.player == null:
		return
	_t = 0.0
	var dn: DayNight = w.daynight
	var night := dn.night if dn != null else 0.0
	var dusk := 0.0
	if dn != null:
		var ang := (dn.hour - 6.0) / 12.0 * PI
		dusk = clampf(1.0 - absf(sin(ang)) * 2.4, 0.0, 1.0)
	var focus: Vector3 = w.focus_node.global_position if w.focus_node != null else w.player.global_position
	var in_int: bool = w.interiors != null and w.interiors.in_interior

	# Ordenar por cercania y activar solo los _max_active mas cercanos (< 95 m)
	var ranked: Array = []
	for i in _entries.size():
		var e: Dictionary = _entries[i]
		var d2 := focus.distance_squared_to(e["pos"] as Vector3)
		ranked.append([d2, i])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))

	var active := 0
	for item in ranked:
		var d2: float = float(item[0])
		var e: Dictionary = _entries[int(item[1])]
		var l: OmniLight3D = e["node"] as OmniLight3D
		if not in_int and d2 < 9025.0 and active < _max_active:
			l.visible = true
			var t_mix := clampf(night + dusk * 0.55, 0.0, 1.0)
			l.light_color = (e["day_col"] as Color).lerp(e["night_col"] as Color, t_mix)
			var base_e := lerpf(float(e["day_e"]), float(e["night_e"]), t_mix)
			l.light_energy = base_e * (1.0 + dusk * 0.35)
			active += 1
		else:
			l.visible = false
