class_name Ambience
extends Node
## Sonido ambiente generado por codigo: rumor de ciudad, pajaros de dia, grillos de noche,
## lluvia andina (ligera a intensa), viento de altura, truenos lejanos y atenuacion en interiores.

var dn: DayNight
var rig: Node3D
var weather: WeatherSystem
var interiors: InteriorManager
var bed: AudioStreamPlayer
var crickets: AudioStreamPlayer
var rain_loop: AudioStreamPlayer
var wind_loop: AudioStreamPlayer
var thunder: AudioStreamPlayer
var chirps: Array = []
var _timer := 2.0
var _thunder_t := 18.0
var _rng := RandomNumberGenerator.new()

func _wav(samples: PackedFloat32Array, rate: int, loop: bool) -> AudioStreamWAV:
	var n := samples.size()
	var bytes := PackedByteArray()
	bytes.resize((n + 32) * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = maxi(1, n - 4)
	return w

func setup(dn_: DayNight, rig_: Node3D, weather_: WeatherSystem = null, interiors_: InteriorManager = null) -> void:
	dn = dn_
	rig = rig_
	weather = weather_
	interiors = interiors_
	_rng.seed = 5
	var rate := 11025 if OS.has_feature("android") else 22050
	# rumor de fondo (ruido suave con costura cruzada)
	var n := rate * 4
	var s := PackedFloat32Array()
	s.resize(n)
	var v := 0.0
	for i in n:
		v = v * 0.985 + (_rng.randf() - 0.5) * 0.06
		s[i] = v
	var fade := mini(4000, n / 4)
	for i in fade:
		var k := float(i) / fade
		s[i] *= k
	for i in range(n - fade, n):
		s[i] *= float(n - i) / fade
	bed = AudioStreamPlayer.new()
	bed.stream = _wav(s, rate, true)
	bed.volume_db = -20.0
	add_child(bed)
	bed.play()

	# lluvia procedural (ruido filtrado de banda ancha con gotas)
	var rn := rate * 3
	var rs := PackedFloat32Array()
	rs.resize(rn)
	var rv := 0.0
	for i in rn:
		var white := _rng.randf() * 2.0 - 1.0
		rv = rv * 0.65 + white * 0.35
		var drop := (white * 0.55) if _rng.randf() < 0.004 else 0.0
		rs[i] = (rv * 0.42 + drop) * 0.65
	for i in 2000:
		var k := float(i) / 2000.0
		rs[i] *= k
		rs[rn - 1 - i] *= k
	rain_loop = AudioStreamPlayer.new()
	rain_loop.stream = _wav(rs, rate, true)
	rain_loop.volume_db = -80.0
	add_child(rain_loop)
	rain_loop.play()

	# viento andino suave
	var wn := rate * 4
	var ws := PackedFloat32Array()
	ws.resize(wn)
	var wv := 0.0
	for i in wn:
		var t := float(i) / rate
		wv = wv * 0.992 + (_rng.randf() * 2.0 - 1.0) * 0.04
		var gust := 0.6 + 0.4 * sin(TAU * 0.25 * t)
		ws[i] = wv * gust * 1.4
	wind_loop = AudioStreamPlayer.new()
	wind_loop.stream = _wav(ws, rate, true)
	wind_loop.volume_db = -34.0
	add_child(wind_loop)
	wind_loop.play()

	# trueno lejano para lluvia intensa
	var tn := int(rate * 2.6)
	var ts := PackedFloat32Array()
	ts.resize(tn)
	var tv := 0.0
	for i in tn:
		var t := float(i) / rate
		tv = tv * 0.96 + (_rng.randf() * 2.0 - 1.0) * 0.25
		var env := minf(t / 0.12, 1.0) * exp(-t * 1.35)
		ts[i] = tv * env * 0.9
	thunder = AudioStreamPlayer.new()
	thunder.stream = _wav(ts, rate, false)
	thunder.volume_db = -14.0
	add_child(thunder)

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
		var clen := int(rate * 0.55)
		var b := PackedFloat32Array()
		b.resize(clen)
		var f0 := 2600.0 + k * 700.0
		for i in clen:
			var t := float(i) / rate
			var burst := fmod(t * 7.0, 1.0)
			var env := sin(PI * minf(burst / 0.7, 1.0)) if burst < 0.7 else 0.0
			var f := f0 + 1400.0 * sin(TAU * 7.0 * t * 0.5) + 900.0 * burst
			b[i] = sin(TAU * f * t) * env * 0.35 * (1.0 - float(i) / clen)
		var p := AudioStreamPlayer.new()
		p.stream = _wav(b, rate, false)
		p.volume_db = -20.0
		add_child(p)
		chirps.append(p)

func _process(delta: float) -> void:
	if dn == null:
		return
	var indoor_cut := -12.0 if (interiors != null and interiors.in_interior) else 0.0
	var rain_amt := weather.rain if weather != null else 0.0
	var fog_amt := weather.fog if weather != null else 0.0

	bed.volume_db = -20.0 + indoor_cut
	crickets.volume_db = lerpf(-80.0, -28.0 + indoor_cut, dn.night * (1.0 - clampf(rain_amt * 1.5, 0.0, 1.0)))

	if rain_amt > 0.02:
		rain_loop.volume_db = lerpf(-34.0, -9.0, rain_amt) + indoor_cut
		rain_loop.pitch_scale = lerpf(0.92, 1.10, rain_amt)
	else:
		rain_loop.volume_db = -80.0

	var wind_level := clampf(0.25 + rain_amt * 0.6 + fog_amt * 40.0, 0.0, 1.0)
	wind_loop.volume_db = lerpf(-42.0, -20.0, wind_level) + indoor_cut

	if rain_amt > 0.75:
		_thunder_t -= delta
		if _thunder_t <= 0.0:
			_thunder_t = _rng.randf_range(16.0, 38.0)
			thunder.pitch_scale = _rng.randf_range(0.75, 1.05)
			thunder.volume_db = _rng.randf_range(-18.0, -10.0) + indoor_cut * 0.6
			thunder.play()

	_timer -= delta
	if _timer <= 0.0:
		_timer = _rng.randf_range(2.5, 8.0)
		if dn.night < 0.3 and rain_amt < 0.25 and indoor_cut == 0.0:
			var p: AudioStreamPlayer = chirps[_rng.randi() % chirps.size()]
			p.pitch_scale = _rng.randf_range(0.85, 1.25)
			p.play()
