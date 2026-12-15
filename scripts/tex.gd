class_name Tex
extends RefCounted
## Carga las texturas PNG de res://textures (con mipmaps) y arma materiales.

static var _cache: Dictionary = {}
static var _mats: Dictionary = {}

static func get_tex(file: String) -> ImageTexture:
	if _cache.has(file):
		return _cache[file]
	var path := "res://textures/" + file
	var img: Image = null
	if ResourceLoader.exists(path):
		var src := load(path) as Texture2D
		if src != null:
			img = src.get_image()
			if img != null and img.is_compressed():
				img.decompress()
	if img == null or img.is_empty():
		push_warning("Falta la textura " + path)
		img = Image.create(8, 8, false, Image.FORMAT_RGB8)
		img.fill(Color(0.6, 0.6, 0.6))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_cache[file] = t
	return t

static func mat(file: String, tint: Color = Color.WHITE, rough: float = 0.92, normal: String = "", nscale: float = 1.0) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s|%s" % [file, tint, rough, normal, nscale]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = get_tex(file)
	m.albedo_color = tint
	m.roughness = rough
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if normal != "":
		m.normal_enabled = true
		m.normal_texture = get_tex(normal)
		m.normal_scale = nscale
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
