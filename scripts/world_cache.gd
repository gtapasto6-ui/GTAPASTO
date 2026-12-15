class_name WorldCache
extends RefCounted
## Cache persistente en disco por sector para la geometria urbana de GTA PASTO.
## Almacena mallas, LOD lejano, colisiones y letreros en user://pasto_world_cache/
## con versionado de generador, huella del dataset, escritura atomica y recuperacion ante corrupcion.

const DEFAULT_DIR := "user://pasto_world_cache"
const GENERATOR_VERSION := 2
const MAGIC := 0x43455350   # "PSEC" little-endian magic header

var cache_dir := DEFAULT_DIR
var data_hash := ""
var enabled := true
var hits := 0
var misses := 0
var corrupt_recovered := 0

func setup(data: Dictionary, dir_override := "") -> void:
	if dir_override != "":
		cache_dir = dir_override
	data_hash = compute_data_hash(data)
	_ensure_dir()

func _ensure_dir() -> void:
	var abs_dir := ProjectSettings.globalize_path(cache_dir)
	if not DirAccess.dir_exists_absolute(abs_dir):
		DirAccess.make_dir_recursive_absolute(abs_dir)

static func compute_data_hash(data: Dictionary) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	var blds: Array = data.get("buildings", [])
	var rds: Array = data.get("roads", [])
	var walls: Array = data.get("walls", [])
	var places: Array = data.get("places", [])
	var bounds: Array = data.get("bounds", [])
	var terrain: Dictionary = data.get("terrain", {})
	var sig := "v%d|sec=%.1f|b=%d|r=%d|w=%d|p=%d|bnd=%s|ter=%s" % [
		GENERATOR_VERSION,
		SectorManager.SECTOR_SIZE,
		blds.size(),
		rds.size(),
		walls.size(),
		places.size(),
		str(bounds),
		str(terrain),
	]
	if not blds.is_empty():
		sig += "|b0=%s|bN=%s" % [str(blds[0]), str(blds[blds.size() - 1])]
	ctx.update(sig.to_utf8_buffer())
	return ctx.finish().hex_encode().substr(0, 16)

func sector_path(sec: Vector2i) -> String:
	return "%s/sec_%d_%d.psec" % [cache_dir, sec.x, sec.y]

func has_sector(sec: Vector2i) -> bool:
	return enabled and FileAccess.file_exists(sector_path(sec))

func save_sector(sec: Vector2i, payload: Dictionary) -> bool:
	if not enabled:
		return false
	_ensure_dir()
	var envelope := {
		"version": GENERATOR_VERSION,
		"data_hash": data_hash,
		"sector": sec,
		"surfaces": payload.get("surfaces", {}),
		"road_surfaces": payload.get("road_surfaces", {}),
		"far_arrays": payload.get("far_arrays", []),
		"faces": payload.get("faces", PackedVector3Array()),
		"signs": payload.get("signs", []),
		"building_count": int(payload.get("building_count", 0)),
	}
	var path := sector_path(sec)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_32(MAGIC)
	f.store_var(envelope, false)
	f.close()
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))
	if err != OK:
		var f2 := FileAccess.open(path, FileAccess.WRITE)
		if f2 == null:
			return false
		f2.store_32(MAGIC)
		f2.store_var(envelope, false)
		f2.close()
	return true

func load_sector(sec: Vector2i) -> Dictionary:
	if not enabled:
		misses += 1
		return {}
	var path := sector_path(sec)
	if not FileAccess.file_exists(path):
		misses += 1
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		misses += 1
		return {}
	if f.get_length() < 12 or f.get_32() != MAGIC:
		f.close()
		_discard_corrupt(path)
		return {}
	var raw: Variant = f.get_var(false)
	f.close()
	if typeof(raw) != TYPE_DICTIONARY:
		_discard_corrupt(path)
		return {}
	var env: Dictionary = raw
	if int(env.get("version", -1)) != GENERATOR_VERSION:
		misses += 1
		return {}
	if String(env.get("data_hash", "")) != data_hash:
		misses += 1
		return {}
	if env.get("sector", Vector2i(999999, 999999)) != sec:
		_discard_corrupt(path)
		return {}
	if typeof(env.get("surfaces")) != TYPE_DICTIONARY or typeof(env.get("faces")) != TYPE_PACKED_VECTOR3_ARRAY:
		_discard_corrupt(path)
		return {}
	hits += 1
	return env

func _discard_corrupt(path: String) -> void:
	corrupt_recovered += 1
	misses += 1
	var abs_p := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(abs_p)

func clear_cache() -> int:
	var removed := 0
	var abs_dir := ProjectSettings.globalize_path(cache_dir)
	var da := DirAccess.open(abs_dir)
	if da == null:
		return 0
	da.list_dir_begin()
	var fn := da.get_next()
	while fn != "":
		if not da.current_is_dir() and (fn.ends_with(".psec") or fn.ends_with(".tmp")):
			if da.remove(fn) == OK:
				removed += 1
		fn = da.get_next()
	da.list_dir_end()
	return removed
