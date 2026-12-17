class_name AmbientDetails
extends Node3D
## GTA PASTO — Fase 12 (Bloque N1): Detalles ambientales de bajo coste para romper la sensacion plana:
##  1. Niebla volumetrica falsa de ladera sobre Volcan Galeras y cerros del Valle de Atriz.
##  2. Decals urbanos y desgaste/carteles/grafiti pastuso en Centro Historico (max 24 activos).
##  3. Particulas ambientales ligeras (hojas/polen al viento andino y polvo flotante en interiores).

const MAX_DECALS := 24
var w: Node
var _mist_mat: ShaderMaterial
var _mist_root: Node3D
var _decal_root: Node3D
var _outdoor_particles: CPUParticles3D
var _indoor_dust: CPUParticles3D
var _decal_count := 0
var _t := 0.0

func setup(world: Node) -> void:
	w = world
	_build_hillside_mist()
	_build_historic_decals()
	_build_ambient_particles()

func _build_hillside_mist() -> void:
	_mist_root = Node3D.new()
	_mist_root.name = "HillsideMist"
	add_child(_mist_root)
	_mist_mat = ShaderMaterial.new()
	_mist_mat.shader = load("res://shaders/hillside_fog.gdshader")
	var quad := QuadMesh.new()
	quad.size = Vector2(1800.0, 420.0)
	quad.material = _mist_mat

	# 14 capas de neblina andina rodeando las laderas del Galeras (O/NO) y cerros del Valle de Atriz
	var specs := [
		Vector3(-5600.0, 620.0, -1400.0), Vector3(-6200.0, 840.0, 200.0),
		Vector3(-5400.0, 720.0, 1800.0),  Vector3(-4800.0, 520.0, -3200.0),
		Vector3(-3400.0, 460.0, -4800.0), Vector3(-1600.0, 430.0, -5400.0),
		Vector3(1400.0, 450.0, -5200.0),  Vector3(4200.0, 520.0, -3600.0),
		Vector3(5200.0, 560.0, -800.0),   Vector3(4800.0, 500.0, 2200.0),
		Vector3(2400.0, 440.0, 4600.0),   Vector3(-1200.0, 460.0, 4800.0),
		Vector3(-4200.0, 580.0, 3400.0),  Vector3(-7200.0, 1120.0, -400.0),
	]
	for i in specs.size():
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.position = specs[i]
		var sc := 0.85 + float(i % 4) * 0.22
		mi.scale = Vector3(sc, 0.85 + float(i % 3) * 0.20, 1.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mist_root.add_child(mi)

func _make_weathering_tex(seed_i: int, kind: String) -> ImageTexture:
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i
	if kind == "stain":
		for y in sz:
			for x in sz:
				var dx := (float(x) / float(sz) - 0.5) * 2.0
				var dy := (float(y) / float(sz) - 0.5) * 2.0
				var r := sqrt(dx * dx + dy * dy)
				var n := rng.randf_range(0.65, 1.0)
				var a := clampf((1.0 - r * 1.12) * n * 0.42, 0.0, 0.45)
				img.set_pixel(x, y, Color(0.11, 0.10, 0.09, a))
	elif kind == "crack":
		img.fill(Color(0, 0, 0, 0))
		var px := sz / 2
		var py := 4
		while py < sz - 4:
			for ox in range(-1, 2):
				var ix := clampi(px + ox, 0, sz - 1)
				img.set_pixel(ix, py, Color(0.08, 0.08, 0.09, 0.52 if ox == 0 else 0.22))
			py += 1
			px = clampi(px + rng.randi_range(-1, 1), 6, sz - 7)
	else: # cartel/afiche cultural de Pasto (Carnaval de Negros y Blancos / eventos)
		var palette: Array[Color] = [Color(0.84, 0.22, 0.16), Color(0.14, 0.42, 0.74), Color(0.92, 0.72, 0.14), Color(0.16, 0.56, 0.34)]
		var bg: Color = palette[seed_i % palette.size()]
		for y in sz:
			for x in sz:
				var border := x < 3 or y < 3 or x >= sz - 3 or y >= sz - 3
				var c: Color = Color(0.95, 0.93, 0.88, 0.92) if border else bg
				if not border and y > 18 and y < 28 and x > 8 and x < sz - 8:
					c = Color(0.98, 0.96, 0.90, 0.95)
				elif not border and y > 36 and y < 50 and x > 10 and x < sz - 10:
					c = c.darkened(0.28)
				c.a = 0.88
				img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func _build_historic_decals() -> void:
	_decal_root = Node3D.new()
	_decal_root.name = "UrbanDecals"
	add_child(_decal_root)

	var tex_stain := _make_weathering_tex(101, "stain")
	var tex_crack := _make_weathering_tex(202, "crack")
	var tex_poster := _make_weathering_tex(303, "poster")

	var mat_stain := StandardMaterial3D.new()
	mat_stain.albedo_texture = tex_stain
	mat_stain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_stain.roughness = 0.95
	mat_stain.cull_mode = BaseMaterial3D.CULL_DISABLED

	var mat_crack := StandardMaterial3D.new()
	mat_crack.albedo_texture = tex_crack
	mat_crack.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_crack.roughness = 0.96
	mat_crack.cull_mode = BaseMaterial3D.CULL_DISABLED

	var mat_poster := StandardMaterial3D.new()
	mat_poster.albedo_texture = tex_poster
	mat_poster.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_poster.roughness = 0.78
	mat_poster.cull_mode = BaseMaterial3D.CULL_DISABLED

	# 18 manchas/grietas sutiles de uso urbano en Plaza de Narino, Centro Historico y Udenar (visibles en GL Compatibility)
	var spots := [
		[Vector2(-8.2, 6.5), 3.4, 0], [Vector2(9.1, -5.8), 3.8, 1], [Vector2(-14.5, -12.0), 4.0, 0],
		[Vector2(15.2, 11.4), 3.5, 1], [Vector2(-4.0, 17.5), 4.2, 0], [Vector2(6.4, 18.2), 3.2, 1],
		[Vector2(-24.0, 4.0), 4.5, 0], [Vector2(24.5, -3.5), 4.1, 1], [Vector2(-18.0, 22.0), 3.6, 0],
		[Vector2(18.0, -21.0), 3.9, 1], [Vector2(-100.0, 44.0), 4.2, 0], [Vector2(-94.0, 52.0), 3.5, 1],
		[Vector2(-1266.0, -2082.0), 4.0, 0], [Vector2(-1275.0, -2091.0), 3.4, 1],
		[Vector2(1262.0, -595.0), 4.2, 0], [Vector2(1312.0, 1690.0), 4.4, 1],
	]
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.0, 1.0)
	for i in mini(spots.size(), MAX_DECALS - 4):
		var sp: Array = spots[i]
		var p: Vector2 = sp[0]
		var sz: float = float(sp[1])
		var kind_i: int = int(sp[2])
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		mi.material_override = mat_stain if kind_i == 0 else mat_crack
		mi.position = Vector3(p.x, Ground.h(p.x, p.y) + 0.145, p.y)
		mi.rotation.y = float(i) * 1.13
		mi.scale = Vector3(sz, 1.0, sz)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 110.0
		_decal_root.add_child(mi)
		_decal_count += 1

	# 4 afiches culturales / carteles urbanos en el perimetro peatonal del Centro Historico (Decal + placa visible)
	var poster_spots := [
		[Vector2(-15.5, 15.6), 0.0], [Vector2(15.5, 15.6), PI],
		[Vector2(-15.5, -15.6), 0.0], [Vector2(15.5, -15.6), PI],
	]
	var qm := QuadMesh.new()
	qm.size = Vector2(0.85, 1.15)
	for i in poster_spots.size():
		if _decal_count >= MAX_DECALS:
			break
		var p: Vector2 = poster_spots[i][0]
		var y := Ground.h(p.x, p.y)
		var board := MeshInstance3D.new()
		board.mesh = qm
		board.material_override = mat_poster
		board.position = Vector3(p.x, y + 1.55, p.y)
		board.rotation.y = float(poster_spots[i][1])
		board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		board.visibility_range_end = 95.0
		_decal_root.add_child(board)
		# Nodo Decal real para modo Forward+ / ULTRA
		var dec := Decal.new()
		dec.size = Vector3(2.4, 1.2, 2.4)
		dec.texture_albedo = tex_stain
		dec.modulate = Color(1, 1, 1, 0.45)
		dec.position = Vector3(p.x, y + 0.15, p.y)
		dec.distance_fade_enabled = true
		dec.distance_fade_begin = 60.0
		_decal_root.add_child(dec)
		_decal_count += 1

func _build_ambient_particles() -> void:
	# Motas / hojas secas arrastradas por la brisa andina (32 particulas ligeras)
	_outdoor_particles = CPUParticles3D.new()
	_outdoor_particles.name = "AndeanWindMotes"
	_outdoor_particles.amount = 32
	_outdoor_particles.lifetime = 5.5
	_outdoor_particles.preprocess = 2.0
	_outdoor_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_outdoor_particles.emission_box_extents = Vector3(16.0, 5.0, 16.0)
	_outdoor_particles.direction = Vector3(1.0, -0.18, 0.35)
	_outdoor_particles.spread = 32.0
	_outdoor_particles.initial_velocity_min = 0.8
	_outdoor_particles.initial_velocity_max = 2.2
	_outdoor_particles.gravity = Vector3(0.0, -0.15, 0.0)
	_outdoor_particles.scale_amount_min = 0.6
	_outdoor_particles.scale_amount_max = 1.3
	var leaf_m := QuadMesh.new()
	leaf_m.size = Vector2(0.09, 0.05)
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(0.76, 0.68, 0.44, 0.72)
	lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	leaf_m.material = lmat
	_outdoor_particles.mesh = leaf_m
	_outdoor_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_outdoor_particles)

	# Polvo dorado flotante en interiores (activo solo dentro de InteriorManager)
	_indoor_dust = CPUParticles3D.new()
	_indoor_dust.name = "InteriorDustMotes"
	_indoor_dust.amount = 24
	_indoor_dust.lifetime = 6.0
	_indoor_dust.emitting = false
	_indoor_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_indoor_dust.emission_box_extents = Vector3(5.0, 2.2, 5.0)
	_indoor_dust.direction = Vector3(0.2, 0.15, 0.1)
	_indoor_dust.spread = 180.0
	_indoor_dust.initial_velocity_min = 0.05
	_indoor_dust.initial_velocity_max = 0.18
	_indoor_dust.gravity = Vector3.ZERO
	var dm := QuadMesh.new()
	dm.size = Vector2(0.035, 0.035)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(1.0, 0.94, 0.78, 0.42)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.material = dmat
	_indoor_dust.mesh = dm
	_indoor_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_indoor_dust)

func set_quality(lv: int) -> void:
	var is_mobile := OS.has_feature("android")
	if _outdoor_particles != null:
		_outdoor_particles.amount = 14 if (lv == 0 or is_mobile) else (28 if lv == 1 else 40)
	if _mist_root != null:
		_mist_root.visible = not is_mobile

func _process(delta: float) -> void:
	if w == null or w.player == null:
		return
	_t += delta
	if _t < 0.2:
		return
	_t = 0.0
	var in_int: bool = w.interiors != null and w.interiors.in_interior
	var anchor: Vector3 = w.actor().global_position if w.has_method("actor") else w.player.global_position
	if _outdoor_particles != null:
		_outdoor_particles.emitting = not in_int
		_outdoor_particles.global_position = anchor + Vector3(0.0, 3.2, 0.0)
	if _indoor_dust != null:
		_indoor_dust.emitting = in_int
		if in_int:
			_indoor_dust.global_position = w.player.global_position + Vector3(0.0, 1.6, 0.0)
	if _mist_mat != null and w.daynight != null:
		var dn: DayNight = w.daynight
		var cold := 1.0 if (dn.hour < 8.0 or dn.hour > 18.5) else 0.0
		var op := clampf(0.14 + dn.overcast * 0.24 + cold * 0.20 + dn.fog_extra * 90.0, 0.12, 0.56)
		_mist_mat.set_shader_parameter("opacity", op)
		if dn.env != null:
			_mist_mat.set_shader_parameter("mist_color", dn.env.fog_light_color.lerp(Color(0.86, 0.90, 0.96), 0.35))
