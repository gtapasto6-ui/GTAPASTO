class_name Ambience
extends Node
## Sonido ambiente generado por codigo: rumor de ciudad, pajaros de dia y grillos de noche.

var dn: DayNight
var rig: Node3D
var bed: AudioStreamPlayer
var crickets: AudioStreamPlayer
var chirps: Array = []
var _timer := 2.0
var _rng := RandomNumberGenerator.new()

func _wav(samples: PackedFloat32Array, rate: int, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w

func setup(dn_: DayNight, rig_: Node3D) -> void:
	dn = dn_
	rig = rig_
	_rng.seed = 5
	var rate := 22050
	# rumor de fondo (ruido suave con costura cruzada)
	var n := rate * 4
	var s := PackedFloat32Array()
	s.resize(n)
	var v := 0.0
	for i in n:
		v = v * 0.985 + (_rng.randf() - 0.5) * 0.06
		s[i] = v
	var fade := 4000
	for i in fade:
		var k := float(i) / fade
		s[i] = s[i] * k + s[n - fade + i] * (1.0 - k) * 0.0 + s[i] * 0.0
	for i in range(n - fade, n):
		s[i] *= float(n - i) / fade
	bed = AudioStreamPlayer.new()
	bed.stream = _wav(s, rate, true)
	bed.volume_db = -20.0
	add_child(bed)
	bed.play()
	# grillos
	var m := rate
	var c := PackedFloat32Array()
	c.resize(m)
	for i in m:
		var t := float(i) / rate
		var gate := 1.0 if fmod(t * 4.0, 1.0) < 0.6 else 0.0
		c[i] = sin(TAU * 4300.0 * t) * (0.5 + 0.5 * sin(TAU * 28.0 * t)) * gate * 0.12
	crickets = AudioStreamPlayer.new()
	crickets.stream = _wav(c, rate, true)
	crickets.volume_db = -80.0
	add_child(crickets)
	crickets.play()
	# 3 trinos de pajaro
	for k in range(3):
		var len := int(rate * 0.55)
		var b := PackedFloat32Array()
		b.resize(len)
		var f0 := 2600.0 + k * 700.0
		for i in len:
			var t := float(i) / rate
			var burst := fmod(t * 7.0, 1.0)
			var env := sin(PI * minf(burst / 0.7, 1.0)) if burst < 0.7 else 0.0
			var f := f0 + 1400.0 * sin(TAU * 7.0 * t * 0.5) + 900.0 * burst
			b[i] = sin(TAU * f * t) * env * 0.35 * (1.0 - float(i) / len)
		var p := AudioStreamPlayer.new()
		p.stream = _wav(b, rate, false)
		p.volume_db = -20.0
		add_child(p)
		chirps.append(p)

func _process(delta: float) -> void:
	if dn == null:
		return
	crickets.volume_db = lerpf(-80.0, -28.0, dn.night)
	_timer -= delta
	if _timer <= 0.0:
		_timer = _rng.randf_range(2.5, 8.0)
		if dn.night < 0.3:
			var p: AudioStreamPlayer = chirps[_rng.randi() % chirps.size()]
			p.pitch_scale = _rng.randf_range(0.85, 1.25)
			p.play()
