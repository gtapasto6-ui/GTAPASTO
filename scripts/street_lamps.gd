class_name StreetLamps
extends Node3D
## Farolas con luz real pero barata: un grupo pequeno de SpotLight3D (sin sombras) que se
## reasigna cada 0.4 s a las farolas mas cercanas al jugador. Solo se encienden de noche.
const COUNT := 6              # luces simultaneas (BAJO=2, MEDIO=4, ALTO=6, ULTRA=8 en graficos.gd)
const RANGE_NEAR := 90.0
var night := 0.0
var count := COUNT
var _pos: PackedVector3Array
var _rig: Node3D
var _lights: Array[SpotLight3D] = []
var _t := 0.0

func setup(positions: PackedVector3Array, rig: Node3D) -> void:
	_pos = positions
	_rig = rig
	for i in 8:
		var l := SpotLight3D.new()
		l.light_color = Color(1.0, 0.80, 0.52)
		l.spot_angle = 78.0
		l.spot_range = 26.0
		l.spot_attenuation = 1.1
		l.spot_angle_attenuation = 0.45     # borde del cono suave
		l.shadow_enabled = false
		l.rotation_degrees = Vector3(-90, 0, 0)
		l.visible = false
		add_child(l)
		_lights.append(l)

func set_count(n: int) -> void:
	count = clampi(n, 0, _lights.size())

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.4
	var on := night > 0.25 and _rig != null
	for i in _lights.size():
		if not on or i >= count:
			_lights[i].visible = false
	if not on:
		return
	var c := _rig.global_position
	var best: Array = []      # [dist2, idx]
	for i in _pos.size():
		var d := _pos[i] - c
		var d2 := d.x * d.x + d.z * d.z
		if d2 < RANGE_NEAR * RANGE_NEAR:
			best.append([d2, i])
	best.sort_custom(func(a, b): return a[0] < b[0])
	for k in count:
		var l := _lights[k]
		if k < best.size():
			l.global_position = _pos[best[k][1]]
			l.light_energy = night * 5.0
			l.visible = true
		else:
			l.visible = false
