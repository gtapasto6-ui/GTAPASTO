class_name GraphicsProfiles
extends RefCounted
## Perfiles graficos BAJO / MEDIO / ALTO / ULTRA. Cada uno cambia ajustes reales del motor:
## atlas y cascadas de sombra, filtro de sombra, MSAA, anisotropico, umbral de LOD de mallas,
## reflejos del ambiente, distancia de dibujado de la ciudad, vegetacion visible, luces de farola y particulas de lluvia.
## F9 cambia de perfil en el juego; se guarda en user://graficos.cfg.

const NAMES := ["BAJO", "MEDIO", "ALTO", "ULTRA"]
const CFG := "user://graficos.cfg"
const P := [
	{"atlas": 2048, "soft": 1, "mode": 0, "sdist": 60.0, "msaa": 0, "fxaa": false, "aniso": 1, "lod": 2.5, "near": 200.0, "far": 750.0, "prop_dist": 150.0, "tree_dist": 220.0, "tree_shadow": false, "lamps": 2, "trees": 0.55, "refl": false, "fogsky": 0.2},
	{"atlas": 4096, "soft": 2, "mode": 1, "sdist": 85.0, "msaa": 0, "fxaa": true, "aniso": 2, "lod": 1.0, "near": 260.0, "far": 1050.0, "prop_dist": 200.0, "tree_dist": 300.0, "tree_shadow": false, "lamps": 4, "trees": 0.8, "refl": true, "fogsky": 0.4},
	{"atlas": 4096, "soft": 4, "mode": 1, "sdist": 200.0, "msaa": 1, "fxaa": true, "aniso": 3, "lod": 0.7, "near": 400.0, "far": 1500.0, "prop_dist": 280.0, "tree_dist": 450.0, "tree_shadow": true, "lamps": 6, "trees": 1.0, "refl": true, "fogsky": 0.45},
	{"atlas": 4096, "soft": 5, "mode": 2, "sdist": 300.0, "msaa": 2, "fxaa": true, "aniso": 4, "lod": 0.4, "near": 500.0, "far": 2000.0, "prop_dist": 360.0, "tree_dist": 600.0, "tree_shadow": true, "lamps": 8, "trees": 1.0, "refl": true, "fogsky": 0.5},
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
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if bool(p.get("fxaa", false)) else Viewport.SCREEN_SPACE_AA_DISABLED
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
		if dn.has_method("set_lighting_quality"):
			dn.set_lighting_quality(level)
		if dn.lamps != null:
			dn.lamps.set_count(p["lamps"])
	if w.weather != null:
		w.weather.set_quality(level)
	if "postprocess" in w and w.postprocess != null:
		w.postprocess.apply_profile(level)
	if "ambient_details" in w and w.ambient_details != null:
		w.ambient_details.set_quality(level)
	if "light_budget" in w and w.light_budget != null:
		w.light_budget.set_quality(level)
	if w.city != null:
		var budgets := [6.0, 8.0, 10.0, 14.0]
		w.city.frame_budget_ms = budgets[level]
		w.city.set_lod_distances(float(p["near"]), float(p["far"]))
	if w.props != null:
		for mm in w.props.tree_mms:
			var m := (mm as MultiMeshInstance3D).multimesh
			m.visible_instance_count = int(m.instance_count * float(p["trees"]))
		if w.props.has_method("set_lod_distances"):
			w.props.set_lod_distances(float(p["prop_dist"]), float(p["tree_dist"]), bool(p["tree_shadow"]))
	if "sectors" in w and w.sectors != null:
		var rings := [1, 1, 2, 3]
		w.sectors.set_active_ring(rings[level])
