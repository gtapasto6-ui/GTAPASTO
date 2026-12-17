class_name GPS
extends Node
## GTA PASTO — Fase 13 (Bloque P4): Mapa estilo Rockstar completo y minimapa.
## Incluye: 958 POIs categorizados con iconos vectoriales, 5.371 nombres de calles,
## 451 barrios, busqueda en vivo, filtros, leyenda, marcadores propios, preview fotografico
## de hitos de Pasto y selector de 2-3 rutas alternativas por la red vial real.

const STEP := 4.0
const ROUTE_COL := Color(0.95, 0.40, 0.17)      # Naranja Pastuso (#F2662B)
const ALT_ROUTE_COL := Color(0.45, 0.62, 0.85, 0.55)
const SPEED_CAR := 9.0
const SPEED_FOOT := 2.4

const KIND_ES := {
	"school": "Colegio / Universidad", "church": "Iglesia", "shrine": "Santuario",
	"hospital": "Hospital", "police": "Policía", "park": "Parque / Plaza",
	"pitch": "Cancha", "playground": "Parque infantil", "community": "Salón comunal",
	"restaurant": "Restaurante", "pharmacy": "Droguería", "library": "Biblioteca",
	"prison": "Cárcel", "cross": "Monumento", "music_school": "Escuela de música",
	"sports_roof": "Polideportivo", "cemetery": "Cementerio", "water": "Agua",
	"pool": "Piscina", "shop": "Tienda / Comercio", "bank": "Banco",
	"workshop": "Taller mecánico", "terminal": "Terminal de Transportes", "theater": "Teatro"
}
const KIND_COL := {
	"school": Color(0.28, 0.58, 0.98), "church": Color(0.76, 0.56, 0.98),
	"shrine": Color(0.76, 0.56, 0.98), "cross": Color(0.86, 0.72, 0.36),
	"cemetery": Color(0.58, 0.60, 0.68), "hospital": Color(0.96, 0.28, 0.28),
	"pharmacy": Color(0.96, 0.44, 0.44), "police": Color(0.24, 0.48, 0.98),
	"prison": Color(0.52, 0.54, 0.60), "park": Color(0.26, 0.78, 0.42),
	"playground": Color(0.26, 0.78, 0.42), "pitch": Color(0.48, 0.84, 0.32),
	"sports_roof": Color(0.48, 0.84, 0.32), "pool": Color(0.28, 0.78, 0.94),
	"restaurant": Color(0.98, 0.64, 0.20), "library": Color(0.94, 0.78, 0.30),
	"community": Color(0.94, 0.78, 0.30), "music_school": Color(0.94, 0.78, 0.30),
	"shop": Color(0.95, 0.55, 0.20), "bank": Color(0.32, 0.86, 0.50),
	"workshop": Color(0.88, 0.60, 0.24), "terminal": Color(0.98, 0.48, 0.18),
	"theater": Color(0.92, 0.34, 0.54)
}

const LANDMARK_BLURBS := [
	{"kw": "plaza de nari", "photo": "res://assets/loading/loading_01_plaza_day.jpg", "blurb": "Corazón cívico del Centro Histórico de San Juan de Pasto, junto a la Iglesia San Juan Bautista y el monumento a Antonio Nariño."},
	{"kw": "nariño", "photo": "res://assets/loading/loading_06_udenar_torobajo.jpg", "blurb": "Institución emblemática del Valle de Atriz vinculada a la historia educativa y cultural de Nariño."},
	{"kw": "torobajo", "photo": "res://assets/loading/loading_06_udenar_torobajo.jpg", "blurb": "Campus principal de la Universidad de Nariño al norte de Pasto, rodeado de zonas verdes y facultades."},
	{"kw": "hospital", "photo": "res://assets/loading/loading_07_hospital_civil.jpg", "blurb": "Centro hospitalario clave de Pasto con servicio de atención médica y punto de recuperación tras emergencias."},
	{"kw": "terminal", "photo": "res://assets/loading/loading_05_terminal_pasto.jpg", "blurb": "Terminal de Transportes de Pasto: nodo de movilidad intermunicipal, bahías de buses y taxis urbanos."},
	{"kw": "imperial", "photo": "res://assets/loading/loading_09_centro_calle.jpg", "blurb": "Teatro Imperial de Pasto: patrimonio arquitectónico y escenario cultural tradicional del centro."},
	{"kw": "pandiaco", "photo": "res://assets/loading/loading_08_pandiaco_galeras.jpg", "blurb": "Sector tradicional al noroccidente de Pasto con vista directa hacia el Volcán Galeras."},
	{"kw": "aranda", "photo": "res://assets/loading/loading_11_nueva_aranda.jpg", "blurb": "Barrio oriental de Pasto conectado a las laderas del Valle de Atriz y vías hacia el centro."},
	{"kw": "iglesia", "photo": "res://assets/loading/loading_02_plaza_sunset.jpg", "blurb": "Templo tradicional pastuso integrado a la traza histórica y patrimonial de la ciudad."},
]

var w: Node
var map_tex: ImageTexture
var map_origin := Vector2.ZERO
var map_size_m := Vector2.ZERO
var map_scale := 1.25

var pois: Array = []          # {name, kind, kind_es, cat, p, col, blurb, photo}
var mini_pois: Array = []     # subconjunto pre-filtrado de hitos/servicios para minimapa (O(1) por frame)
var streets: Array = []       # {n, p, ang, len}
var custom_markers: Array = [] # {p, name, idx}

var filters := {
	"comercio": true,
	"servicios": true,
	"actividades": true,
	"misiones": true,
}

var has_dest := false
var dest := Vector2.ZERO
var dest_name := ""
var route := PackedVector2Array()
var routes_alt: Array = []    # [{label, pts, dist, eta}]
var active_route_idx := 0
var route_ok := false
var cur_i := 0
var remaining := 0.0
var turn_dist := -1.0
var turn_angle := 0.0
var _turn_idx := -1
var _last_turn := -100
var guide3d := true

var _g: Dictionary = {}
var _mode_car := false
var _cd := 0.0
var _turn_cd := 0.0
var _rib_cd := 0.0
var _screen: CanvasLayer
var _screen_root: Control
var _full: MapView
var _overlay: GpsOverlay
var _beacon: Node3D
var _beam_mat: StandardMaterial3D
var _diamond: MeshInstance3D
var _ribbon: MeshInstance3D
var _t := 0.0

# Controles del panel lateral Rockstar
var _side_panel: PanelContainer
var _search_edit: LineEdit
var _results_box: VBoxContainer
var _route_box: VBoxContainer
var _preview_card: PanelContainer
var _preview_img: TextureRect
var _preview_title: Label
var _preview_blurb: Label
var _clock_pill: Label
var _preview_cache: Dictionary = {}
var _last_preview_key := ""

# ---------------------------------------------------------------- arranque
func setup(world: Node) -> void:
	w = world
	process_mode = Node.PROCESS_MODE_ALWAYS
	_collect_labels()
	await _bake_map()
	_build_ui()
	_build_3d()

func _v2(a) -> Vector2:
	return Vector2(a[0], a[1])

static func _cat_for_kind(k: String) -> String:
	match k:
		"restaurant", "shop", "bank", "workshop", "pharmacy":
			return "comercio"
		"hospital", "police", "school", "terminal", "library", "community", "prison":
			return "servicios"
		_:
			return "actividades"

static func _blurb_for(nm: String, kind_es: String) -> Dictionary:
	var low := nm.to_lower()
	for e in LANDMARK_BLURBS:
		if low.find(String(e["kw"])) != -1:
			return {"photo": String(e["photo"]), "blurb": String(e["blurb"])}
	return {
		"photo": "",
		"blurb": "%s registrado en el mapa oficial de San Juan de Pasto." % kind_es
	}

func _collect_labels() -> void:
	# Hitos emblemáticos garantizados en el índice del mapa
	var curated := [
		{"name": "Plaza de Nariño", "kind": "park", "p": Vector2(0.0, 12.5)},
		{"name": "Universidad de Nariño — Campus Torobajo", "kind": "school", "p": Vector2(-1266.0, -2078.0)},
		{"name": "Hospital Civil de Pasto", "kind": "hospital", "p": Vector2(1232.0, -601.5)},
		{"name": "Terminal de Transportes de Pasto", "kind": "terminal", "p": Vector2(1318.1, 1703.0)},
		{"name": "Teatro Imperial de Pasto", "kind": "theater", "p": Vector2(142.0, -135.0)},
	]
	for cp in curated:
		var k := String(cp["kind"])
		var kes: String = KIND_ES.get(k, "Hito")
		var meta := _blurb_for(String(cp["name"]), kes)
		pois.append({
			"name": cp["name"], "kind": k, "kind_es": kes, "cat": _cat_for_kind(k),
			"p": cp["p"], "col": KIND_COL.get(k, UITheme.COL_ACCENT),
			"blurb": meta["blurb"], "photo": meta["photo"], "major": true
		})

	for p in w.data["places"]:
		if String(p["name"]) == "":
			continue
		var c := Vector2.ZERO
		for q in p["pts"]:
			c += _v2(q)
		c /= float(p["pts"].size())
		var k := String(p["kind"])
		var kes: String = KIND_ES.get(k, "Lugar")
		var meta := _blurb_for(String(p["name"]), kes)
		pois.append({
			"name": p["name"], "kind": k, "kind_es": kes, "cat": _cat_for_kind(k),
			"p": c, "col": KIND_COL.get(k, Color(0.9, 0.9, 0.9)),
			"blurb": meta["blurb"], "photo": meta["photo"], "major": false
		})
	mini_pois.clear()
	for pl in pois:
		var kk: String = String(pl["kind"])
		if bool(pl.get("major", false)) or kk in ["hospital", "police", "terminal", "bank"]:
			mini_pois.append(pl)

	for r in w.data["roads"]:
		var nm := String(r["name"])
		var pts: Array = r["pts"]
		if nm == "" or pts.size() < 2:
			continue
		var l := 0.0
		for i in range(pts.size() - 1):
			l += _v2(pts[i]).distance_to(_v2(pts[i + 1]))
		if l < 25.0:
			continue
		var m: int = pts.size() / 2
		var a := _v2(pts[maxi(m - 1, 0)])
		var b := _v2(pts[mini(m + 1, pts.size() - 1)])
		var ang := (b - a).angle()
		if ang > PI * 0.5 or ang < -PI * 0.5:
			ang += PI
		streets.append({"n": nm, "p": _v2(pts[m]), "ang": ang, "len": l})

func _bake_map() -> void:
	var t: Dictionary = w.data["terrain"]
	map_origin = Vector2(float(t["x0"]), float(t["z0"]))
	map_size_m = Vector2((int(t["nx"]) - 1) * float(t["cell"]), (int(t["nz"]) - 1) * float(t["cell"]))
	map_scale = minf(1.25, 2048.0 / maxf(maxf(map_size_m.x, map_size_m.y), 1.0))
	if DisplayServer.get_name() == "headless":
		return
	var vp := SubViewport.new()
	vp.size = Vector2i(ceili(map_size_m.x * map_scale), ceili(map_size_m.y * map_scale))
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var baker := MapBaker.new()
	baker.data = w.data
	baker.origin = map_origin
	baker.sc = map_scale
	vp.add_child(baker)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		push_warning("GPS: no se pudo dibujar el mapa; se usa fondo liso")
		return
	img.convert(Image.FORMAT_RGB8)
	img.generate_mipmaps()
	map_tex = ImageTexture.create_from_image(img)

func _build_ui() -> void:
	_screen = CanvasLayer.new()
	_screen.layer = 20
	_screen.visible = false
	add_child(_screen)

	_screen_root = Control.new()
	_screen_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen_root.theme = UITheme.build_theme()
	_screen.add_child(_screen_root)

	_full = MapView.new()
	_full.gps = self
	_full.is_mini = false
	_full.set_anchors_preset(Control.PRESET_FULL_RECT)
	_full.mouse_filter = Control.MOUSE_FILTER_STOP
	_screen_root.add_child(_full)

	_build_rockstar_sidebar()

	var ol := CanvasLayer.new()
	ol.layer = 3
	add_child(ol)
	_overlay = GpsOverlay.new()
	_overlay.gps = self
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ol.add_child(_overlay)

func _build_rockstar_sidebar() -> void:
	_side_panel = PanelContainer.new()
	_side_panel.anchor_top = 0.0
	_side_panel.anchor_bottom = 1.0
	_side_panel.offset_left = 14
	_side_panel.offset_right = 336
	_side_panel.offset_top = 14
	_side_panel.offset_bottom = -52
	_side_panel.add_theme_stylebox_override("panel", UITheme.panel_box(Color(0.065, 0.072, 0.088, 0.92), Color(1, 1, 1, 0.14), 12, 1, 14))
	_screen_root.add_child(_side_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_side_panel.add_child(vb)

	# Cabecera editorial + reloj/clima
	var hdr_row := HBoxContainer.new()
	vb.add_child(hdr_row)
	var title_v := VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_v.add_theme_constant_override("separation", 0)
	hdr_row.add_child(title_v)
	var l_sub := Label.new()
	l_sub.text = "MAPA INTERACTIVO · 48 KM²"
	UITheme.style_label(l_sub, 10, UITheme.COL_ACCENT, true)
	title_v.add_child(l_sub)
	var l_h := Label.new()
	l_h.text = "SAN JUAN DE PASTO"
	UITheme.style_label(l_h, 19, UITheme.COL_TEXT, true)
	title_v.add_child(l_h)

	_clock_pill = Label.new()
	_clock_pill.text = "10:00"
	_clock_pill.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.style_label(_clock_pill, 12, UITheme.COL_TEXT_SEC, true, true)
	hdr_row.add_child(_clock_pill)

	# Barra de busqueda en vivo (POIs + Barrios)
	_search_edit = LineEdit.new()
	_search_edit.placeholder_text = "Buscar POI o barrio (Hospital, Terminal, Udenar...)"
	_search_edit.clear_button_enabled = true
	_search_edit.text_changed.connect(_on_search_changed)
	vb.add_child(_search_edit)

	# Filtros de categorias (2x2 grid compacto)
	var flt_grid := GridContainer.new()
	flt_grid.columns = 2
	flt_grid.add_theme_constant_override("h_separation", 6)
	flt_grid.add_theme_constant_override("v_separation", 4)
	vb.add_child(flt_grid)
	var cat_defs := [
		["comercio", "Comercio"], ["servicios", "Servicios"],
		["actividades", "Actividades"], ["misiones", "Misiones"]
	]
	for cd in cat_defs:
		var ck := CheckBox.new()
		ck.text = cd[1]
		ck.button_pressed = true
		ck.add_theme_font_size_override("font_size", 12)
		var key: String = cd[0]
		ck.toggled.connect(func(on: bool):
			filters[key] = on
			_full.queue_redraw()
		)
		flt_grid.add_child(ck)

	# Seccion de ruta activa y rutas alternativas
	_route_box = VBoxContainer.new()
	_route_box.add_theme_constant_override("separation", 5)
	vb.add_child(_route_box)

	# Lista desplazable de resultados / hitos destacados
	var l_res_hdr := Label.new()
	l_res_hdr.text = "HITOS Y PUNTOS DE INTERÉS"
	UITheme.style_label(l_res_hdr, 10, UITheme.COL_TEXT_SEC, true)
	vb.add_child(l_res_hdr)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sc)
	_results_box = VBoxContainer.new()
	_results_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_results_box.add_theme_constant_override("separation", 4)
	sc.add_child(_results_box)

	# Leyenda visual compacta
	var leg := Label.new()
	leg.text = "● Hospital  ● Universidad  ● Terminal  ● Comercio  ● Parque  ★ Misión  ⚑ Marcador"
	leg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.style_label(leg, 10, UITheme.COL_TEXT_SEC)
	vb.add_child(leg)

	# Botones rapidos
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 6)
	vb.add_child(btn_row)
	var b_cen := Button.new()
	b_cen.text = "Centrar"
	b_cen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_cen.add_theme_font_size_override("font_size", 12)
	b_cen.pressed.connect(func():
		_full.center = actor_pos()
		_full.queue_redraw()
	)
	btn_row.add_child(b_cen)

	var b_mk := Button.new()
	b_mk.text = "+ Marcador"
	b_mk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_mk.add_theme_font_size_override("font_size", 12)
	b_mk.pressed.connect(func():
		add_custom_marker(_full.center, describe(_full.center))
	)
	btn_row.add_child(b_mk)

	var b_gr := Button.new()
	b_gr.text = "Malla"
	b_gr.add_theme_font_size_override("font_size", 12)
	b_gr.pressed.connect(func():
		SettingsMenu.map_grid = not SettingsMenu.map_grid
		_full.queue_redraw()
	)
	btn_row.add_child(b_gr)

	# Tarjeta de preview fotografico (arriba a la derecha del mapa completo)
	_preview_card = PanelContainer.new()
	_preview_card.anchor_left = 1.0
	_preview_card.anchor_right = 1.0
	_preview_card.offset_left = -316
	_preview_card.offset_right = -16
	_preview_card.offset_top = 14
	_preview_card.offset_bottom = 248
	_preview_card.add_theme_stylebox_override("panel", UITheme.panel_box(Color(0.065, 0.072, 0.088, 0.94), UITheme.COL_ACCENT, 12, 1, 10))
	_preview_card.visible = false
	_preview_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen_root.add_child(_preview_card)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_card.add_child(pv)

	_preview_img = TextureRect.new()
	_preview_img.custom_minimum_size = Vector2(280, 126)
	_preview_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_preview_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv.add_child(_preview_img)

	_preview_title = Label.new()
	UITheme.style_label(_preview_title, 13, UITheme.COL_ACCENT, true)
	_preview_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv.add_child(_preview_title)

	_preview_blurb = Label.new()
	_preview_blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.style_label(_preview_blurb, 11, UITheme.COL_TEXT, false)
	_preview_blurb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv.add_child(_preview_blurb)

	_populate_search_results("")

func _on_search_changed(q: String) -> void:
	_populate_search_results(q)

func _populate_search_results(query: String) -> void:
	if _results_box == null:
		return
	for c in _results_box.get_children():
		c.queue_free()
	var q := query.strip_edges().to_lower()
	var shown := 0
	for pl in pois:
		var nm: String = String(pl["name"])
		var kes: String = String(pl["kind_es"])
		if q == "":
			if not bool(pl.get("major", false)) and shown >= 12:
				continue
		else:
			if nm.to_lower().find(q) == -1 and kes.to_lower().find(q) == -1:
				continue
		var b := Button.new()
		b.text = "%s  (%s)" % [nm, kes]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 12)
		b.custom_minimum_size = Vector2(0, 30)
		var target_pl: Dictionary = pl
		b.pressed.connect(func():
			UITheme.play_click(_screen_root)
			_full.center = target_pl["p"]
			_full.target_zoom = maxf(_full.target_zoom, 1.15)
			set_dest(target_pl["p"], String(target_pl["name"]))
			show_poi_preview(target_pl)
			_refresh_route_panel()
		)
		_results_box.add_child(b)
		shown += 1
		if shown >= 18:
			break

	# Tambien permite buscar entre los 451 barrios oficiales
	if q != "" and shown < 18 and w != null and w.data.has("barrios"):
		for br in w.data["barrios"]:
			var bnm := String(br["name"])
			if bnm.to_lower().find(q) == -1:
				continue
			var bp := _v2(br["p"])
			var b := Button.new()
			b.text = "Barrio: %s" % bnm
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_font_size_override("font_size", 12)
			b.custom_minimum_size = Vector2(0, 30)
			b.pressed.connect(func():
				UITheme.play_click(_screen_root)
				_full.center = bp
				_full.target_zoom = 1.0
				set_dest(bp, "Barrio %s" % bnm)
				_refresh_route_panel()
			)
			_results_box.add_child(b)
			shown += 1
			if shown >= 22:
				break

func _refresh_route_panel() -> void:
	if _route_box == null:
		return
	for c in _route_box.get_children():
		c.queue_free()
	if not has_dest:
		var l := Label.new()
		l.text = "Haz clic en el mapa para trazar ruta GPS."
		UITheme.style_label(l, 12, UITheme.COL_TEXT_SEC)
		_route_box.add_child(l)
		return

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.panel_box(UITheme.COL_CARD, UITheme.COL_ACCENT, 8, 1, 8))
	_route_box.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 4)
	card.add_child(cv)

	var ld := Label.new()
	ld.text = "DESTINO: %s" % dest_name
	ld.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.style_label(ld, 12, UITheme.COL_ACCENT, true)
	cv.add_child(ld)

	var dist_now := remaining if route_ok else actor_pos().distance_to(dest)
	var li := Label.new()
	li.text = "%s  ·  %s" % [fmt_dist(dist_now), eta_text()]
	UITheme.style_label(li, 12, UITheme.COL_TEXT, true, true)
	cv.add_child(li)

	if routes_alt.size() > 1:
		var r_row := HBoxContainer.new()
		r_row.add_theme_constant_override("separation", 4)
		cv.add_child(r_row)
		for ri in routes_alt.size():
			var rinfo: Dictionary = routes_alt[ri]
			var rb := Button.new()
			rb.text = "%s (%s)" % [String(rinfo["label"]), fmt_dist(float(rinfo["dist"]))]
			rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rb.add_theme_font_size_override("font_size", 10)
			if ri == active_route_idx:
				UITheme.style_primary_button(rb)
			var idx := ri
			rb.pressed.connect(func():
				select_route(idx)
				_refresh_route_panel()
			)
			r_row.add_child(rb)

	var b_clr := Button.new()
	b_clr.text = "Quitar destino (X)"
	b_clr.add_theme_font_size_override("font_size", 11)
	b_clr.pressed.connect(func():
		clear_dest()
		_refresh_route_panel()
	)
	cv.add_child(b_clr)

func show_poi_preview(pl: Dictionary) -> void:
	if _preview_card == null:
		return
	var photo_path: String = String(pl.get("photo", ""))
	if photo_path == "":
		_preview_card.visible = false
		_last_preview_key = ""
		return
	var key := "%s|%s" % [String(pl.get("name", "")), photo_path]
	if key == _last_preview_key and _preview_card.visible:
		return
	_last_preview_key = key
	var tex: Texture2D = _preview_cache.get(photo_path, null)
	if tex == null and ResourceLoader.exists(photo_path):
		tex = load(photo_path)
		if tex != null:
			_preview_cache[photo_path] = tex
	if tex == null:
		_preview_card.visible = false
		return
	_preview_img.texture = tex
	_preview_title.text = String(pl.get("name", "San Juan de Pasto"))
	_preview_blurb.text = String(pl.get("blurb", ""))
	_preview_card.visible = true

func hide_poi_preview() -> void:
	if _preview_card != null:
		_preview_card.visible = false
		_last_preview_key = ""

func add_custom_marker(p: Vector2, label: String = "") -> void:
	if custom_markers.size() >= 5:
		custom_markers.pop_front()
	var idx := custom_markers.size() + 1
	var nm := label if label != "" else "Marcador #%d" % idx
	custom_markers.append({"p": p, "name": nm, "idx": idx})
	if w != null:
		w._show_toast("Marcador añadido: %s" % nm)
	if _full != null:
		_full.queue_redraw()

func remove_nearest_marker(p: Vector2, max_m: float = 45.0) -> bool:
	for i in range(custom_markers.size() - 1, -1, -1):
		if (custom_markers[i]["p"] as Vector2).distance_to(p) <= max_m:
			custom_markers.remove_at(i)
			if _full != null:
				_full.queue_redraw()
			return true
	return false

func _build_3d() -> void:
	_beacon = Node3D.new()
	_beacon.visible = false
	w.add_child(_beacon)
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam_mat.albedo_color = Color(ROUTE_COL.r, ROUTE_COL.g, ROUTE_COL.b, 0.30)
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.7
	cm.bottom_radius = 0.7
	cm.height = 500.0
	cm.radial_segments = 14
	cm.rings = 1
	beam.mesh = cm
	beam.position.y = 250.0
	beam.material_override = _beam_mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon.add_child(beam)
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 4.5
	dm.bottom_radius = 4.5
	dm.height = 0.1
	dm.radial_segments = 24
	disc.mesh = dm
	disc.position.y = 0.25
	disc.material_override = _beam_mat
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon.add_child(disc)
	_diamond = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 4
	sm.rings = 2
	_diamond.mesh = sm
	_diamond.scale = Vector3(0.9, 1.5, 0.9)
	_diamond.position.y = 4.0
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.albedo_color = ROUTE_COL
	_diamond.material_override = dmat
	_diamond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon.add_child(_diamond)
	_ribbon = MeshInstance3D.new()
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.vertex_color_use_as_albedo = true
	rm.cull_mode = BaseMaterial3D.CULL_DISABLED
	rm.render_priority = 5
	_ribbon.material_override = rm
	_ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.add_child(_ribbon)

# ---------------------------------------------------------------- consultas
func is_map_open() -> bool:
	return _screen != null and _screen.visible

func toggle_map() -> void:
	_toggle_map()

func actor_pos() -> Vector2:
	var t: Node3D = w.actor()
	return Vector2(t.global_position.x, t.global_position.z)

static func fmt_dist(d: float) -> String:
	if d >= 1000.0:
		return "%.1f km" % (d / 1000.0)
	if d >= 100.0:
		return "%d m" % (int(d / 10.0) * 10)
	return "%d m" % int(d)

func eta_text() -> String:
	var d := remaining if route_ok else actor_pos().distance_to(dest)
	var sp := SPEED_CAR if w.in_veh() else SPEED_FOOT
	var mins := int(ceil(d / sp / 60.0))
	return "%d min %s" % [maxi(mins, 1), "en carro" if w.in_car else "a pie"]

func barrio_at(p: Vector2) -> String:
	var bn := "San Juan de Pasto"
	var bd := 600.0
	for b in w.data["barrios"]:
		var d := p.distance_to(_v2(b["p"]))
		if d < bd:
			bd = d
			bn = String(b["name"])
	return bn

func describe(p: Vector2) -> String:
	var nm: String = w.city.nearest_street_name(p, 18.0) if w != null and w.city != null else ""
	if nm != "":
		return nm
	return "Punto marcado · %s" % barrio_at(p)

# ---------------------------------------------------------------- destino
func set_dest(p: Vector2, nm: String) -> void:
	dest = p
	dest_name = nm if nm != "" else "Punto marcado"
	has_dest = true
	_compute_route()
	_place_beacon()
	_refresh_route_panel()
	w._show_toast("Destino: %s  (%s)" % [dest_name, fmt_dist(remaining if route_ok else actor_pos().distance_to(dest))])

func clear_dest() -> void:
	if not has_dest:
		return
	has_dest = false
	route = PackedVector2Array()
	routes_alt.clear()
	active_route_idx = 0
	route_ok = false
	if _beacon != null:
		_beacon.visible = false
	if _ribbon != null:
		_ribbon.mesh = null
	_refresh_route_panel()
	w._show_toast("Destino quitado")

func select_route(idx: int) -> void:
	if idx < 0 or idx >= routes_alt.size():
		return
	active_route_idx = idx
	route = routes_alt[idx]["pts"]
	cur_i = 0
	_turn_idx = -1
	_last_turn = -100
	_update_progress(actor_pos())
	if _full != null:
		_full.queue_redraw()

func _place_beacon() -> void:
	_beacon.visible = true
	_beacon.position = Vector3(dest.x, Ground.h(dest.x, dest.y), dest.y)

# ---------------------------------------------------------------- rutas (A* + alternativas)
func _graph(kind: String) -> Dictionary:
	if _g.has(kind):
		return _g[kind]
	var net: RoadNet = w.net_veh if kind == "veh" else w.net_walk
	var a := AStar2D.new()
	var ids := {}
	var keys: Array = net.nodes.keys()
	a.reserve_space(keys.size())
	for i in keys.size():
		ids[keys[i]] = i
		a.add_point(i, net.pos(keys[i]))
	for i in keys.size():
		for nb in net.nodes[keys[i]]["n"]:
			var j: int = ids[nb]
			if i < j:
				a.connect_points(i, j, true)
	var g := {"a": a, "n": keys.size()}
	_g[kind] = g
	return g

func _nearest_ids(a: AStar2D, n: int, p: Vector2, k: int) -> Array:
	var best: Array = []
	for id in range(n):
		var d := p.distance_squared_to(a.get_point_position(id))
		if best.size() < k or d < best[best.size() - 1][0]:
			best.append([d, id])
			best.sort_custom(func(x, y): return x[0] < y[0])
			if best.size() > k:
				best.pop_back()
	return best

func _path_length(path: PackedVector2Array) -> float:
	var c := 0.0
	for i in range(path.size() - 1):
		c += path[i].distance_to(path[i + 1])
	return c

func _compute_route() -> void:
	route = PackedVector2Array()
	routes_alt.clear()
	active_route_idx = 0
	route_ok = false
	cur_i = 0
	turn_dist = -1.0
	_turn_idx = -1
	_last_turn = -100
	if not has_dest:
		return
	_mode_car = w.in_car
	var start := actor_pos()
	var g := _graph("veh" if _mode_car else "walk")
	var a: AStar2D = g["a"]
	var n: int = g["n"]
	if n == 0:
		_set_straight(start)
		return
	var ss := _nearest_ids(a, n, start, 2)
	var ee := _nearest_ids(a, n, dest, 4)
	var best_cost := INF
	var best_ids := PackedInt64Array()
	var best_s := -1
	var best_e := -1
	for s in ss:
		for e in ee:
			var pids := a.get_id_path(s[1], e[1])
			if pids.is_empty():
				continue
			var cost := sqrt(s[0]) + sqrt(e[0])
			for i in range(pids.size() - 1):
				cost += a.get_point_position(pids[i]).distance_to(a.get_point_position(pids[i + 1]))
			if cost < best_cost:
				best_cost = cost
				best_ids = pids
				best_s = s[1]
				best_e = e[1]
	if best_ids.is_empty():
		_set_straight(start)
		return

	var primary_pts := _ids_to_resampled(a, best_ids, start)
	routes_alt.append({"label": "Rápida", "pts": primary_pts, "dist": _path_length(primary_pts)})

	# Ruta alternativa 1: penaliza el tramo medio de la ruta primaria para ofrecer un desvío real
	if best_ids.size() >= 8:
		var penalized: Array[int] = []
		var i_lo := best_ids.size() / 4
		var i_hi := (best_ids.size() * 3) / 4
		for k in range(i_lo, i_hi):
			var pid := int(best_ids[k])
			a.set_point_weight_scale(pid, 4.5)
			penalized.append(pid)
		var alt1_ids := a.get_id_path(best_s, best_e)
		if alt1_ids.size() >= 4 and alt1_ids != best_ids:
			var alt1_pts := _ids_to_resampled(a, alt1_ids, start)
			var d1 := _path_length(alt1_pts)
			if d1 < float(routes_alt[0]["dist"]) * 1.85:
				routes_alt.append({"label": "Alternativa", "pts": alt1_pts, "dist": d1})
		# Ruta alternativa 2: penaliza tambien tramo medio de alt1 (evitar trafico / tranquila)
		var pen2: Array[int] = []
		if alt1_ids.size() >= 8:
			for k in range(alt1_ids.size() / 3, (alt1_ids.size() * 2) / 3):
				var pid2 := int(alt1_ids[k])
				a.set_point_weight_scale(pid2, 3.8)
				pen2.append(pid2)
			var alt2_ids := a.get_id_path(best_s, best_e)
			if alt2_ids.size() >= 4 and alt2_ids != best_ids and alt2_ids != alt1_ids:
				var alt2_pts := _ids_to_resampled(a, alt2_ids, start)
				var d2 := _path_length(alt2_pts)
				if d2 < float(routes_alt[0]["dist"]) * 2.0:
					routes_alt.append({"label": "Tranquila", "pts": alt2_pts, "dist": d2})
		for pid in penalized:
			a.set_point_weight_scale(pid, 1.0)
		for pid2 in pen2:
			a.set_point_weight_scale(pid2, 1.0)

	route = routes_alt[0]["pts"]
	route_ok = true
	_update_progress(start)

func _ids_to_resampled(a: AStar2D, ids: PackedInt64Array, start: Vector2) -> PackedVector2Array:
	var raw := PackedVector2Array([start])
	for pid in ids:
		raw.append(a.get_point_position(pid))
	raw.append(dest)
	return _resample(raw)

func _set_straight(start: Vector2) -> void:
	route = _resample(PackedVector2Array([start, dest]))
	routes_alt = [{"label": "Directa", "pts": route, "dist": start.distance_to(dest)}]
	route_ok = false
	_update_progress(start)

func _resample(raw: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array([raw[0]])
	var carry := 0.0
	for i in range(1, raw.size()):
		var a := raw[i - 1]
		var b := raw[i]
		var seg := a.distance_to(b)
		if seg < 0.001:
			continue
		var t := STEP - carry
		while t <= seg:
			out.append(a.lerp(b, t / seg))
			t += STEP
		carry = seg - (t - STEP)
	if out[out.size() - 1].distance_to(raw[raw.size() - 1]) > 0.5:
		out.append(raw[raw.size() - 1])
	return out

# ---------------------------------------------------------------- avance por la ruta
func _update_progress(p: Vector2) -> float:
	if route.size() < 2:
		remaining = p.distance_to(dest)
		return 0.0
	var best_i := cur_i
	var bd := INF
	for i in range(maxi(cur_i - 2, 0), mini(cur_i + 30, route.size() - 1) + 1):
		var d := p.distance_squared_to(route[i])
		if d < bd:
			bd = d
			best_i = i
	cur_i = best_i
	remaining = float(route.size() - 1 - cur_i) * STEP + p.distance_to(route[cur_i])
	return sqrt(bd)

func _update_turn() -> void:
	if not route_ok or route.size() < 8:
		_turn_idx = -1
		turn_dist = -1.0
		return
	if _turn_idx >= 0 and _turn_idx <= cur_i:
		_last_turn = _turn_idx
		_turn_idx = -1
	if _turn_idx < 0:
		var last := route.size() - 4
		for j in range(maxi(cur_i + 3, _last_turn + 6), mini(cur_i + 90, last)):
			var a := route[j] - route[j - 3]
			var b := route[j + 3] - route[j]
			if a.length() < 0.5 or b.length() < 0.5:
				continue
			var da := a.angle_to(b)
			if absf(da) > 0.62:
				_turn_idx = j
				var c := route[mini(j + 6, route.size() - 1)] - route[j]
				turn_angle = a.angle_to(c) if c.length() > 0.5 else da
				break
	turn_dist = float(_turn_idx - cur_i) * STEP if _turn_idx >= 0 else -1.0

# ---------------------------------------------------------------- bucle
func _process(delta: float) -> void:
	if w == null or not w.listo:
		return
	_t += delta
	if _beacon != null and _beacon.visible:
		_diamond.rotation.y = _t * 1.6
		_diamond.position.y = 4.0 + sin(_t * 2.2) * 0.4
		_beam_mat.albedo_color.a = 0.26 + 0.1 * sin(_t * 3.0)
	if is_map_open():
		_full.actor_pos = actor_pos()
		_full.actor_yaw = w.actor().rotation.y
		if _clock_pill != null and w.daynight != null:
			var w_nm: String = String(WeatherSystem.NAMES[int(w.weather.state)]) if w.weather != null else ""
			_clock_pill.text = "%s · %s" % [w.daynight.hour_text(), w_nm]
		return
	if _overlay != null:
		_overlay.queue_redraw()
	if not has_dest:
		return
	var p := actor_pos()
	if w.in_car != _mode_car:
		_compute_route()
	var off := _update_progress(p)
	_cd -= delta
	if off > 30.0 and _cd <= 0.0:
		_cd = 2.0
		_compute_route()
	_turn_cd -= delta
	if _turn_cd <= 0.0:
		_turn_cd = 0.2
		_update_turn()
	elif _turn_idx >= 0:
		turn_dist = maxf(float(_turn_idx - cur_i) * STEP, 0.0)
	if p.distance_to(dest) < (14.0 if w.in_car else 6.0):
		w._show_toast("Has llegado: %s" % dest_name)
		has_dest = false
		route = PackedVector2Array()
		routes_alt.clear()
		_beacon.visible = false
		_ribbon.mesh = null
		return
	_rib_cd -= delta
	if _rib_cd <= 0.0:
		_rib_cd = 0.25
		_update_ribbon()

func _update_ribbon() -> void:
	if not guide3d or route.size() < 2:
		_ribbon.mesh = null
		return
	var i0 := cur_i
	var i1 := mini(cur_i + 60, route.size() - 1)
	if i1 - i0 < 1:
		_ribbon.mesh = null
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pl := Vector3.ZERO
	var pr := Vector3.ZERO
	var pc := Color()
	var have := false
	for i in range(i0, i1 + 1):
		var dir := route[mini(i + 1, route.size() - 1)] - route[maxi(i - 1, 0)]
		if dir.length() < 0.01:
			continue
		var nrm := Vector2(-dir.y, dir.x).normalized() * 0.9
		var c := route[i]
		var y := Ground.h(c.x, c.y) + 0.4
		var fade := 1.0 - float(i - i0) / float(i1 - i0 + 1)
		var col := Color(ROUTE_COL.r, ROUTE_COL.g, ROUTE_COL.b, 0.78 * clampf(fade * 1.4, 0.0, 1.0))
		var l := Vector3(c.x + nrm.x, y, c.y + nrm.y)
		var r := Vector3(c.x - nrm.x, y, c.y - nrm.y)
		if have:
			st.set_color(pc); st.add_vertex(pl)
			st.set_color(pc); st.add_vertex(pr)
			st.set_color(col); st.add_vertex(l)
			st.set_color(pc); st.add_vertex(pr)
			st.set_color(col); st.add_vertex(r)
			st.set_color(col); st.add_vertex(l)
		pl = l
		pr = r
		pc = col
		have = true
	_ribbon.mesh = st.commit()

# ---------------------------------------------------------------- entrada
func _unhandled_input(event: InputEvent) -> void:
	if w == null or not w.listo:
		return
	if w.pause_menu != null and w.pause_menu.is_open:
		return
	if w.interiors != null and w.interiors._menu_open:
		return
	if event.is_action_pressed("map"):
		if is_map_open() and _search_edit != null and _search_edit.has_focus():
			return
		_toggle_map()
		get_viewport().set_input_as_handled()
	elif is_map_open() and event is InputEventKey and event.pressed:
		var k := (event as InputEventKey).physical_keycode
		if _search_edit != null and _search_edit.has_focus():
			if k == KEY_ESCAPE:
				_search_edit.release_focus()
				get_viewport().set_input_as_handled()
			return
		if k == KEY_ESCAPE:
			_toggle_map()
		elif k == KEY_SPACE:
			_full.center = actor_pos()
		elif k == KEY_X:
			clear_dest()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("clear_dest"):
		clear_dest()
	elif event.is_action_pressed("guide3d"):
		guide3d = not guide3d
		if not guide3d:
			_ribbon.mesh = null
		w._show_toast("Guía 3D en la calle: %s" % ("activada" if guide3d else "desactivada"))

func _toggle_map() -> void:
	if is_map_open():
		_screen.visible = false
		get_tree().paused = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		_full.actor_pos = actor_pos()
		_full.actor_yaw = w.actor().rotation.y
		_full.center = _full.actor_pos
		_full.zoom = 0.52
		_full.target_zoom = 0.58
		_full.rot = 0.0
		_full.hover_on = false
		hide_poi_preview()
		_refresh_route_panel()
		_screen.visible = true
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_screen_root.modulate.a = 0.0
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(_screen_root, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_CUBIC)
