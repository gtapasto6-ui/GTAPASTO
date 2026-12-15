class_name Gunfire
extends RefCounted
## Disparos de la policia: fogonazo, trazadora y estampido (todo generado por codigo).

static var _snd: AudioStreamWAV
static var _tracer_mat: StandardMaterial3D

static func _sound() -> AudioStreamWAV:
	if _snd != null:
		return _snd
	var rate := 22050
	var n := int(rate * 0.28)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var lp := 0.0
	for i in n:
		var t := float(i) / rate
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.55
		var s := lp * exp(-26.0 * t) * 1.5 + sin(TAU * 180.0 * t) * exp(-30.0 * t) * 0.5
		bytes.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 30000.0))
	_snd = AudioStreamWAV.new()
	_snd.format = AudioStreamWAV.FORMAT_16_BITS
	_snd.mix_rate = rate
	_snd.stereo = false
	_snd.data = bytes
	return _snd

## Un disparo de `from` a `to`. Dibuja la trazadora y suena. No calcula impacto (lo decide quien dispara).
static func shoot(root: Node, from: Vector3, to: Vector3) -> void:
	if _tracer_mat == null:
		_tracer_mat = StandardMaterial3D.new()
		_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tracer_mat.albedo_color = Color(1.0, 0.92, 0.55)
		_tracer_mat.emission_enabled = true
		_tracer_mat.emission = Color(1.0, 0.85, 0.4)
	var d := to - from
	var len := d.length()
	if len < 0.5:
		return
	var tr := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.025, 0.025, minf(len, 3.0))
	tr.mesh = bm
	tr.material_override = _tracer_mat
	tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(tr)
	var dir := d / len
	tr.global_position = from
	tr.look_at(from + dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
	var travel := minf(len, 70.0)
	var tw := tr.create_tween()
	tw.tween_property(tr, "global_position", from + dir * travel, travel / 220.0)
	tw.tween_callback(tr.queue_free)
	var fl := OmniLight3D.new()
	fl.light_color = Color(1.0, 0.8, 0.4)
	fl.omni_range = 5.0
	fl.light_energy = 2.5
	root.add_child(fl)
	fl.global_position = from
	fl.create_tween().tween_callback(fl.queue_free).set_delay(0.06)
	var a := AudioStreamPlayer3D.new()
	a.stream = _sound()
	a.unit_size = 18.0
	a.max_distance = 160.0
	a.volume_db = -2.0
	a.pitch_scale = randf_range(0.92, 1.1)
	root.add_child(a)
	a.global_position = from
	a.play()
	a.finished.connect(a.queue_free)
