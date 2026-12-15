class_name PedMaterials
extends RefCounted
## Deja a los personajes (peatones, pandillas, Gilberto, pasajero del taxi) 100 % SOLIDOS.
##
## Causa real de los "fantasmas": los .glb de Mixamo/Blender salieron con alfa 0.8 en TODOS los
## materiales y el cuerpo de ped_p9 (y todo el pelo) en modo BLEND, asi que Godot los dibujaba como
## transparentes y mal ordenados. tools/fix_ped_glb.py ya corrige los archivos; esta clase es el
## seguro: aunque entre un .glb nuevo con el mismo problema, queda opaco al instanciarlo.
##   - cuerpo / ropa / piel  -> opaco (sin transparencia, alfa 1.0)
##   - pelo, pestanas, barba -> recorte (ALPHA_SCISSOR): solido, sin ordenar, sin "halo"
## Los materiales se copian UNA vez y se comparten, asi que no cuesta memoria ni draw calls extra.

const CUTOUT_WORDS := ["hair", "pelo", "lash", "brow", "beard", "barba"]
const CUTOFF := 0.42
static var _cache: Dictionary = {}

static func solidify(root: Node) -> void:
	if root == null:
		return
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		mi.transparency = 0.0                                   # nada de desvanecer la malla
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i) as BaseMaterial3D
			if src != null:
				mi.set_surface_override_material(i, _solid(src))

static func _is_cutout(m: BaseMaterial3D) -> bool:
	var nm := (m.resource_name + " " + m.resource_path).to_lower()
	for w in CUTOUT_WORDS:
		if nm.contains(w):
			return true
	return false

static func _solid(src: BaseMaterial3D) -> BaseMaterial3D:
	var id := src.get_instance_id()
	if _cache.has(id):
		return _cache[id]
	var m := src.duplicate() as BaseMaterial3D
	var c := m.albedo_color
	c.a = 1.0
	m.albedo_color = c
	m.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	m.no_depth_test = false
	m.proximity_fade_enabled = false
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_DISABLED
	if _is_cutout(src):
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = CUTOFF
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	else:
		m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	_cache[id] = m
	return m
