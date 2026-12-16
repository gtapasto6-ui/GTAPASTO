class_name Tex
extends RefCounted
## Carga texturas importadas con compresion VRAM (S3TC/BPTC en PC, ETC2/ASTC en Android)
## y genera mapas ORM empaquetados (R=AO, G=Roughness, B=Metallic) compartidos en memoria.

static var _cache: Dictionary = {}
static var _mats: Dictionary = {}
static var _orms: Dictionary = {}

static func get_tex(file: String) -> Texture2D:
	if _cache.has(file):
		return _cache[file]
	var path := "res://textures/" + file
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null:
		push_warning("Falta la textura " + path)
		var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
		img.fill(Color(0.6, 0.6, 0.6))
		img.generate_mipmaps()
		tex = ImageTexture.create_from_image(img)
	_cache[file] = tex
	return tex

## Mapa ORM procedural compacto (64x64, compartido): R=AO, G=Roughness, B=Metallic.
static func orm_tex(ao_min: float = 0.76, rough_base: float = 0.84, rough_var: float = 0.14, metal_val: float = 0.0, seed_i: int = 11) -> ImageTexture:
	var key := "%.2f|%.2f|%.2f|%.2f|%d" % [ao_min, rough_base, rough_var, metal_val, seed_i]
	if _orms.has(key):
		return _orms[key]
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i
	for y in sz:
		for x in sz:
			var n := rng.randf()
			var wave := 0.5 + 0.5 * sin(float(x) * 0.45 + float(y) * 0.25)
			var ao := clampf(lerpf(ao_min, 1.0, 0.45 * n + 0.55 * wave), 0.0, 1.0)
			var r := clampf(rough_base + (n - 0.5) * rough_var * 2.0, 0.08, 0.99)
			img.set_pixel(x, y, Color(ao, r, clampf(metal_val, 0.0, 1.0)))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_orms[key] = t
	return t

static func mat(file: String, tint: Color = Color.WHITE, rough: float = 0.92, normal: String = "", nscale: float = 1.15, triplanar: bool = false, orm: Texture2D = null) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s|%s|%s|%s" % [file, tint, rough, normal, nscale, triplanar, orm != null]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = get_tex(file)
	m.albedo_color = tint
	m.roughness = rough
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if triplanar:
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
	if normal != "":
		m.normal_enabled = true
		m.normal_texture = get_tex(normal)
		m.normal_scale = nscale
	if orm != null:
		m.ao_enabled = true
		m.ao_texture = orm
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.ao_light_affect = 0.55
		m.roughness_texture = orm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	_mats[key] = m
	return m

static func flat(color: Color, rough: float = 0.8, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func radial_glow(size: int = 64) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(size, size) * 0.5) / (size * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)
