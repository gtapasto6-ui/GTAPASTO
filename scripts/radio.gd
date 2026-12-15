class_name Radio
extends Node
## Radio del carro. Q: cambiar de emisora (la ultima apaga la radio). Z: siguiente tema.
## Cada emisora funciona como una radio real: "suena" siempre en el mismo punto del reloj,
## asi que al sintonizarla entras a mitad de lo que estaba sonando.
## Dentro del carro suena normal; desde afuera se oye por el carro, bajito y segun la distancia.

const A1 := "res://audio/radio_sonidos_del_sur/"
const A2 := "res://audio/radio_diciembre_en_el_sur/"
const STATIONS := [
	{"name": "LOS SONIDOS DEL SUR", "tracks": [
		{"file": A1 + "01_mix_rumba_pastusa_1_dj_jhox.mp3", "title": "Mix Rumba Pastusa #1", "artist": "DJ JhoX - Nariño, Colombia"},
		{"file": A1 + "02_amo_a_pasto.mp3", "title": "Amo a Pasto - Carnavales de Pasto 2027", "artist": "Jan Beat, El Charlon & El Joven Pirry"},
		{"file": A1 + "03_rumba_pastusa_mix_dj_oquendo.mp3", "title": "Rumba Pastusa Mix", "artist": "DJ Oquendo"},
	]},
	{"name": "DICIEMBRE EN EL SUR", "tracks": [
		{"file": A2 + "01_mix_navidad_dj_jordan.mp3", "title": "Mix Navidad - Pastor Lopez, Los 50 de Joselito, Rodolfo Aicardi", "artist": "DJ Jordan"},
	]},
]

var w: Node
var idx := -1                       # -1 = apagada
var _track := 0
var _streams: Dictionary = {}       # emisora -> Array[AudioStream o null]
var p2d: AudioStreamPlayer
var p3d: AudioStreamPlayer3D
var _cur: Node                      # reproductor activo
var _in_car := false
var _panel: Panel
var _lbl_st: Label
var _lbl_tr: Label
var _tw: Tween

func setup(world: Node) -> void:
	w = world
	process_mode = Node.PROCESS_MODE_ALWAYS       # sigue sonando con el mapa abierto
	p2d = AudioStreamPlayer.new()
	p2d.volume_db = -7.0
	add_child(p2d)
	p3d = AudioStreamPlayer3D.new()
	p3d.volume_db = -2.0
	p3d.unit_size = 9.0
	p3d.max_distance = 55.0
	p3d.attenuation_filter_cutoff_hz = 4500.0
	w.car.add_child(p3d)
	p2d.finished.connect(_on_finished)
	p3d.finished.connect(_on_finished)
	_build_banner()

func _build_banner() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 4
	add_child(cl)
	_panel = Panel.new()
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -470
	_panel.offset_right = -24
	_panel.offset_top = 62
	_panel.offset_bottom = 142
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.09, 0.82)
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(2)
	sb.border_color = Color(1.0, 0.78, 0.2, 0.9)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.modulate.a = 0.0
	cl.add_child(_panel)
	_lbl_st = _mk_label(22, Color(1.0, 0.82, 0.25))
	_lbl_st.position = Vector2(14, 6)
	_lbl_tr = _mk_label(15, Color(1, 1, 1))
	_lbl_tr.position = Vector2(14, 38)
	_lbl_tr.size = Vector2(418, 40)
	_lbl_tr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _mk_label(fs: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(l)
	return l

func _banner(station: String, line: String) -> void:
	_lbl_st.text = station
	_lbl_tr.text = line
	if _tw:
		_tw.kill()
	_panel.modulate.a = 1.0
	_tw = create_tween()
	_tw.tween_interval(5.0)
	_tw.tween_property(_panel, "modulate:a", 0.0, 1.0)

# ---------------------------------------------------------------- audio
func _load_station(si: int) -> Array:
	if _streams.has(si):
		return _streams[si]
	var arr: Array = []
	for t in STATIONS[si]["tracks"]:
		var s: AudioStream = null
		if ResourceLoader.exists(t["file"]):
			s = load(t["file"]) as AudioStream
		arr.append(s)
	_streams[si] = arr
	return arr

func _has_audio(si: int) -> bool:
	for s in _load_station(si):
		if s != null:
			return true
	return false

## Punto "en vivo" de la emisora: devuelve [tema, segundo].
func _live(si: int) -> Array:
	var arr := _load_station(si)
	var total := 0.0
	for s in arr:
		if s != null:
			total += (s as AudioStream).get_length()
	if total <= 1.0:
		return [0, 0.0]
	var t := fmod(Time.get_unix_time_from_system() + float(si) * 1234.5, total)
	for i in arr.size():
		if arr[i] == null:
			continue
		var l: float = (arr[i] as AudioStream).get_length()
		if t < l:
			return [i, t]
		t -= l
	return [0, 0.0]

func _play(track: int, from: float) -> void:
	var arr := _load_station(idx)
	if arr.is_empty() or arr[track] == null:
		return
	_track = track
	_in_car = w.in_veh()
	var other: Node = p3d if _in_car else p2d
	_cur = p2d if _in_car else p3d
	other.stop()
	(_cur as Object).set("stream", arr[track])
	_cur.call("play", from)

func _stop_all() -> void:
	p2d.stop()
	p3d.stop()

func _show_now(prefix := "") -> void:
	var t: Dictionary = STATIONS[idx]["tracks"][_track]
	_banner(STATIONS[idx]["name"], "%s%s - %s" % [prefix, t["title"], t["artist"]])

func _next_station() -> void:
	idx += 1
	# salta emisoras sin archivos de audio
	while idx < STATIONS.size() and not _has_audio(idx):
		w._show_toast("Radio \"%s\": faltan los archivos de audio" % STATIONS[idx]["name"])
		idx += 1
	if idx >= STATIONS.size():
		idx = -1
		_stop_all()
		w._show_toast("Radio apagada   (Q para encender)")
		return
	var lv := _live(idx)
	_play(lv[0], lv[1])
	_show_now()

func _skip() -> void:
	if idx < 0:
		return
	var arr := _load_station(idx)
	var n := arr.size()
	var t := _track
	for i in n:
		t = (t + 1) % n
		if arr[t] != null:
			break
	_play(t, 0.0)
	_show_now()

func _on_finished() -> void:
	if idx >= 0:
		_skip()

# ---------------------------------------------------------------- bucle / entrada
func _process(_d: float) -> void:
	if w == null or idx < 0 or not w.listo:
		return
	if w.in_veh() != _in_car:                       # cambio entre "dentro" y "afuera": sigue por donde iba
		var pos: float = _cur.call("get_playback_position") if _cur != null else 0.0
		_play(_track, pos)

func _unhandled_input(event: InputEvent) -> void:
	if w == null or not w.listo:
		return
	if event.is_action_pressed("radio"):
		if w.in_veh() or idx >= 0:
			_next_station()
		else:
			w._show_toast("Sube al carro para usar la radio   (E)")
	elif event.is_action_pressed("radio_skip") and w.in_veh():
		_skip()
