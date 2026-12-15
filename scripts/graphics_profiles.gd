class_name GraphicsProfiles
extends RefCounted
## Perfiles graficos BAJO / MEDIO / ALTO / ULTRA. Cada uno cambia ajustes reales del motor:
## atlas y cascadas de sombra, filtro de sombra, MSAA, anisotropico, umbral de LOD de mallas,
## reflejos del ambiente, distancia de dibujado de la ciudad, vegetacion visible, luces de farola y particulas de lluvia.
## F9 cambia de perfil en el juego; se guarda en user://graficos.cfg.

const NAMES := ["BAJO", "MEDIO", "ALTO", "ULTRA"]
const CFG := "user://graficos.cfg"
const P := [
	{"atlas": 1024, "soft": 1, "mode": 0, "sdist": 60.0, "msaa": 0, "aniso": 1, "lod": 2.5, "far": 750.0, "lamps": 2, "trees": 0.55, "refl": false, "fogsky": 0.2},
	{"atlas": 2048, "soft": 3, "mode": 1, "sdist": 150.0, "msaa": 1, "aniso": 2, "lod": 1.0, "far": 1100.0, "lamps": 4, "trees": 0.8, "refl": true, "fogsky": 0.4},
	{"atlas": 4096, "soft": 4, "mode": 1, "sdist": 220.0, "msaa": 1, "aniso": 3, "lod": 0.7, "far": 1500.0, "lamps": 6, "trees": 1.0, "refl": true, "fogsky": 0.45},
	{"atlas": 4096, "soft": 5, "mode": 2, "sdist": 300.0, "msaa": 2, "aniso": 4, "lod": 0.4, "far": 2000.0, "lamps": 8, "trees": 1.0, "refl": true, "fogsky": 0.5},
]
static var level := -1

static func saved_level() -> int:
	if level < 0:
		level = 0 if OS.has_feature("android") else 1
		var cf := ConfigFile.new()
		if cf.load(CFG) == OK:
			level = clampi(int(cf.get_value("graficos", "perfil", level)), 0, 3)
	return level

static func far_for(lv: int) -> float:
	return P[lv]["far"]

static func save(lv: int) -> void:
	var cf := ConfigFile.new()
	cf.set_value("graficos", "perfil", lv)
	cf.save(CFG)

static func apply(w: Node, lv: int) -> void:
	level = clampi(lv, 0, 3)
	var p: Dictionary = P[level]
	RenderingServer.directional_shadow_atlas_set_size(p["atlas"], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(p["soft"] as RenderingServer.ShadowQuality)
	var vp := w.get_viewport()
	vp.msaa_3d = p["msaa"] as Viewport.MSAA
	if "anisotropic_filtering_level" in vp:
		vp.set("anisotropic_filtering_level", p["aniso"])
	vp.mesh_lod_threshold = p["lod"]
	var dn: DayNight = w.daynight
	if dn != null:
		var modes := [DirectionalLight3D.SHADOW_ORTHOGONAL, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS]
		dn.sun.directional_shadow_mode = modes[p["mode"]]
		dn.sun.directional_shadow_max_distance = p["sdist"]
		dn.env.reflected_light_source = Environment.REFLECTION_SOURCE_BG if p["refl"] else Environment.REFLECTION_SOURCE_DISABLED
		dn.env.fog_sky_affect = p["fogsky"]
		if dn.lamps != null:
			dn.lamps.set_count(p["lamps"])
	if w.weather != null:
		w.weather.set_quality(level)
	if w.city != null:
		var budgets := [6.0, 8.0, 10.0, 14.0]
		w.city.frame_budget_ms = budgets[level]
		for fi in w.city.far_nodes:
			if is_instance_valid(fi):
				(fi as MeshInstance3D).visibility_range_end = p["far"]
	if w.props != null:
		for mm in w.props.tree_mms:
			var m := (mm as MultiMeshInstance3D).multimesh
			m.visible_instance_count = int(m.instance_count * float(p["trees"]))
	if "sectors" in w and w.sectors != null:
		var rings := [1, 2, 2, 3]
		w.sectors.set_active_ring(rings[level])
