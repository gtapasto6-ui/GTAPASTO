class_name PastoArchitecture
extends RefCounted
## Direccion artistica y catalogo modular de 10 familias arquitectonicas de San Juan de Pasto.
## Clasifica cada huella OSM de forma determinista por zona urbana, uso, area y niveles,
## y provee materiales PBR compartidos compatibles con GL Compatibility.

enum Zone {
	HISTORIC_CENTER,
	COMMERCIAL_CORRIDOR,
	UNIVERSITY,
	RESIDENTIAL,
	HILLSIDE_PERIPHERY,
}

enum Family {
	TRADITIONAL_HOUSE,
	MODERN_HOUSE,
	MULTIFAMILY,
	COMMERCIAL_SHOP,
	MIXED_USE,
	INSTITUTIONAL,
	EDUCATIONAL,
	HEALTHCARE,
	URBAN_EQUIPMENT,
	EMBLEMATIC,
}

const FAMILY_NAMES := [
	"Vivienda Tradicional",
	"Vivienda Urbana Moderna",
	"Edificio Residencial Multifamiliar",
	"Local Comercial",
	"Edificio de Uso Mixto",
	"Edificio Institucional",
	"Edificio Educativo",
	"Instalacion de Salud",
	"Equipamiento Urbano",
	"Edificio Emblematico",
]

# Paletas autenticas por zona de Pasto (ciudad andina del sur de Colombia)
const HISTORIC_PAINTS := [
	Color(0.95, 0.91, 0.80),  # marfil republicano
	Color(0.92, 0.81, 0.54),  # ocre pastuso
	Color(0.86, 0.56, 0.42),  # terracota suave
	Color(0.96, 0.94, 0.88),  # blanco cal
	Color(0.68, 0.78, 0.86),  # azul andino colonial
	Color(0.84, 0.76, 0.60),  # arena piedra
	Color(0.76, 0.34, 0.28),  # rojo colonial
]

const RESIDENTIAL_PAINTS := [
	Color(0.93, 0.91, 0.85), Color(0.88, 0.76, 0.58), Color(0.66, 0.74, 0.86),
	Color(0.58, 0.74, 0.62), Color(0.90, 0.72, 0.74), Color(0.92, 0.68, 0.32),
	Color(0.78, 0.78, 0.76), Color(0.96, 0.95, 0.92), Color(0.28, 0.48, 0.76),
	Color(0.86, 0.58, 0.44), Color(0.82, 0.84, 0.72), Color(0.46, 0.66, 0.56),
]

const COMMERCIAL_PAINTS := [
	Color(0.94, 0.94, 0.91), Color(0.88, 0.86, 0.82), Color(0.74, 0.80, 0.88),
	Color(0.92, 0.80, 0.46), Color(0.84, 0.46, 0.36), Color(0.62, 0.76, 0.74),
]

const INSTITUTIONAL_PAINTS := [
	Color(0.94, 0.93, 0.89), Color(0.88, 0.87, 0.82), Color(0.82, 0.86, 0.90),
]

const UNIVERSITY_PAINTS := [
	Color(0.94, 0.95, 0.96), Color(0.86, 0.90, 0.94), Color(0.91, 0.89, 0.84),
]

const HEALTHCARE_PAINTS := [
	Color(0.96, 0.97, 0.98), Color(0.90, 0.95, 0.98),
]

# Referencias geograficas reales (origen: Plaza de Narino = (0, 0))
const UDENAR_POS := Vector2(-1323.0, -2033.0)
const TERMINAL_POS := Vector2(1892.0, 991.0)
const PANDIACO_POS := Vector2(-429.0, -1085.0)

static func _h01(seed_i: int, salt: int) -> float:
	var x := int((seed_i * 73856093) ^ (salt * 19349663)) & 0x7fffffff
	x = ((x >> 13) ^ x) * 1274126177 & 0x7fffffff
	return float(x % 10000) / 10000.0

static func zone_for(pos: Vector2, near_major: bool) -> int:
	var d_center := pos.length()
	if d_center <= 520.0:
		return Zone.HISTORIC_CENTER
	if pos.distance_to(UDENAR_POS) <= 460.0:
		return Zone.UNIVERSITY
	if near_major or pos.distance_to(TERMINAL_POS) <= 320.0:
		return Zone.COMMERCIAL_CORRIDOR
	if d_center >= 2150.0:
		return Zone.HILLSIDE_PERIPHERY
	return Zone.RESIDENTIAL

static func classify(bd: Dictionary, cen: Vector2, area: float, floors: int, near_major: bool, seed_i: int) -> Dictionary:
	var zone := zone_for(cen, near_major)
	var btype := str(bd.get("btype", "")).to_lower()
	var use_tag := str(bd.get("use", "")).to_lower()
	var r0 := _h01(seed_i, 101)
	var r1 := _h01(seed_i, 102)
	var r2 := _h01(seed_i, 103)
	# Variacion determinista por MANZANA (~75x75 m) para que dos manzanas contiguas no se repitan
	var blk_seed := (floori(cen.x / 75.0) * 19349663) ^ (floori(cen.y / 75.0) * 83492791)
	var blk_style := int(_h01(blk_seed, 211) * 4.0) % 4
	var blk_tint := _h01(blk_seed, 212) - 0.5   # -0.5..+0.5 desplazamiento tonal suave por manzana

	var fam: int = Family.TRADITIONAL_HOUSE
	if use_tag in ["church", "cathedral"] or btype in ["church", "cathedral", "civic"]:
		fam = Family.EMBLEMATIC
	elif use_tag == "hospital" or btype in ["hospital", "clinic"]:
		fam = Family.HEALTHCARE
	elif use_tag == "school" or btype in ["school", "university", "college"] or (zone == Zone.UNIVERSITY and area > 220.0):
		fam = Family.EDUCATIONAL
	elif btype in ["public", "government", "townhall", "office"]:
		fam = Family.INSTITUTIONAL
	elif btype in ["warehouse", "industrial", "hangar", "transportation"] or (area > 420.0 and floors <= 2):
		fam = Family.URBAN_EQUIPMENT
	elif btype in ["commercial", "retail", "supermarket"]:
		fam = Family.MIXED_USE if floors >= 2 else Family.COMMERCIAL_SHOP
	elif zone == Zone.HISTORIC_CENTER:
		if area > 350.0 and floors >= 2 and r0 < 0.28:
			fam = Family.INSTITUTIONAL
		elif near_major or r0 < 0.58:
			fam = Family.MIXED_USE
		else:
			fam = Family.TRADITIONAL_HOUSE
	elif zone == Zone.COMMERCIAL_CORRIDOR:
		if floors >= 3 and r0 < 0.45:
			fam = Family.MULTIFAMILY
		elif r0 < 0.72:
			fam = Family.MIXED_USE
		else:
			fam = Family.COMMERCIAL_SHOP
	elif zone == Zone.HILLSIDE_PERIPHERY:
		if floors >= 3:
			fam = Family.MULTIFAMILY
		elif r0 < 0.62:
			fam = Family.TRADITIONAL_HOUSE
		else:
			fam = Family.MODERN_HOUSE
	else:
		if floors >= 4 or (floors == 3 and area > 180.0):
			fam = Family.MULTIFAMILY
		elif r0 < 0.45:
			fam = Family.TRADITIONAL_HOUSE
		elif r0 < 0.85:
			fam = Family.MODERN_HOUSE
		else:
			fam = Family.MIXED_USE

	# Acabado, paleta, techo y acento deterministas segun familia y zona
	var fin := "paint"
	var paint: Color = RESIDENTIAL_PAINTS[int(r1 * RESIDENTIAL_PAINTS.size()) % RESIDENTIAL_PAINTS.size()]
	var trim := Color(0.95, 0.93, 0.87)
	var roof_pref := "auto"   # "teja", "slab", "zinc", "auto"
	var shop_prob := 0.16

	match fam:
		Family.EMBLEMATIC:
			fin = "paint"
			paint = HISTORIC_PAINTS[int(r1 * 4.0) % 4]
			trim = Color(0.42, 0.25, 0.15)
			roof_pref = "teja"
			shop_prob = 0.0
		Family.HEALTHCARE:
			fin = "paint"
			paint = HEALTHCARE_PAINTS[int(r1 * HEALTHCARE_PAINTS.size()) % HEALTHCARE_PAINTS.size()]
			trim = Color(0.18, 0.45, 0.76)
			roof_pref = "slab"
			shop_prob = 0.0
		Family.EDUCATIONAL:
			fin = "paint" if r2 < 0.7 else "mixed"
			paint = UNIVERSITY_PAINTS[int(r1 * UNIVERSITY_PAINTS.size()) % UNIVERSITY_PAINTS.size()]
			trim = Color(0.20, 0.36, 0.58)
			roof_pref = "slab"
			shop_prob = 0.0
		Family.INSTITUTIONAL:
			fin = "paint"
			paint = INSTITUTIONAL_PAINTS[int(r1 * INSTITUTIONAL_PAINTS.size()) % INSTITUTIONAL_PAINTS.size()]
			trim = Color(0.36, 0.34, 0.32)
			roof_pref = "teja" if zone == Zone.HISTORIC_CENTER else "slab"
			shop_prob = 0.05
		Family.URBAN_EQUIPMENT:
			fin = "block" if r2 < 0.5 else "paint"
			paint = Color(0.80, 0.82, 0.84)
			trim = Color(0.24, 0.30, 0.38)
			roof_pref = "zinc"
			shop_prob = 0.10
		Family.COMMERCIAL_SHOP, Family.MIXED_USE:
			if zone == Zone.HISTORIC_CENTER:
				fin = "paint"
				paint = HISTORIC_PAINTS[int(r1 * HISTORIC_PAINTS.size()) % HISTORIC_PAINTS.size()]
				trim = Color(0.32, 0.20, 0.13) if r2 < 0.6 else Color(0.95, 0.92, 0.85)
				roof_pref = "teja"
				shop_prob = 0.68
			else:
				fin = "mixed" if r2 < 0.35 else "paint"
				paint = COMMERCIAL_PAINTS[int(r1 * COMMERCIAL_PAINTS.size()) % COMMERCIAL_PAINTS.size()]
				roof_pref = "slab"
				shop_prob = 0.58
		Family.MULTIFAMILY:
			fin = "brick" if r2 < 0.55 else "mixed"
			paint = RESIDENTIAL_PAINTS[int(r1 * RESIDENTIAL_PAINTS.size()) % RESIDENTIAL_PAINTS.size()]
			roof_pref = "slab"
			shop_prob = 0.22
		Family.MODERN_HOUSE:
			fin = "paint" if r2 < 0.65 else "mixed"
			paint = RESIDENTIAL_PAINTS[int(r1 * RESIDENTIAL_PAINTS.size()) % RESIDENTIAL_PAINTS.size()]
			roof_pref = "slab"
			shop_prob = 0.14
		Family.TRADITIONAL_HOUSE:
			if zone == Zone.HISTORIC_CENTER:
				fin = "paint"
				paint = HISTORIC_PAINTS[int(r1 * HISTORIC_PAINTS.size()) % HISTORIC_PAINTS.size()]
				trim = Color(0.35, 0.21, 0.14)
				roof_pref = "teja"
				shop_prob = 0.32
			elif zone == Zone.HILLSIDE_PERIPHERY:
				fin = "brick" if r2 < 0.55 else ("block" if r2 < 0.72 else "paint")
				roof_pref = "zinc" if r2 > 0.6 else "teja"
				shop_prob = 0.10
			else:
				fin = "brick" if r2 < 0.38 else ("mixed" if r2 < 0.58 else "paint")
				roof_pref = "teja" if r2 < 0.65 else "slab"
				shop_prob = 0.16

	# Modular el acabado y tono ligeramente por manzana (evita uniformidad entre manzanas vecinas)
	if fam in [Family.TRADITIONAL_HOUSE, Family.MODERN_HOUSE, Family.MULTIFAMILY, Family.MIXED_USE]:
		if blk_style == 1 and fin == "paint" and zone != Zone.HISTORIC_CENTER:
			fin = "brick" if r2 < 0.65 else "mixed"
		elif blk_style == 2 and fin == "brick":
			fin = "mixed"
		paint = paint.lightened(blk_tint * 0.14) if blk_tint > 0.0 else paint.darkened(-blk_tint * 0.14)

	return {
		"zone": zone,
		"family": fam,
		"family_name": FAMILY_NAMES[fam],
		"block_style": blk_style,
		"fin": fin,
		"paint": paint,
		"trim": trim,
		"roof_pref": roof_pref,
		"shop_prob": shop_prob,
	}

## Biblioteca PBR compartida para arquitectura emblematica, mobiliario urbano e interiores (GL Compatibility).
## Incluye normal maps refinados, mapas ORM empaquetados (R=AO, G=Roughness, B=Metallic) y triplanar en piedra.
static func build_pbr_library() -> Dictionary:
	var lib := {}
	var orm_stone := Tex.orm_tex(0.72, 0.86, 0.14, 0.0, 21)
	var orm_plaster := Tex.orm_tex(0.78, 0.84, 0.12, 0.0, 22)
	var orm_brick := Tex.orm_tex(0.68, 0.88, 0.14, 0.0, 23)
	var orm_tile := Tex.orm_tex(0.74, 0.80, 0.15, 0.0, 24)
	var orm_paver := Tex.orm_tex(0.70, 0.82, 0.16, 0.0, 25)
	var orm_wood := Tex.orm_tex(0.75, 0.68, 0.14, 0.0, 26)
	lib["stone_andean"] = Tex.mat("concrete.png", Color(0.78, 0.76, 0.72), 0.88, "concrete_n.png", 1.35, true, orm_stone)
	lib["plaster_ivory"] = Tex.mat("plaster_blank.png", Color(0.95, 0.91, 0.82), 0.86, "plaster_blank_n.png", 1.30, false, orm_plaster)
	lib["plaster_ochre"] = Tex.mat("plaster_blank.png", Color(0.90, 0.78, 0.52), 0.86, "plaster_blank_n.png", 1.30, false, orm_plaster)
	lib["brick_pasto"] = Tex.mat("brick_blank.png", Color(0.86, 0.48, 0.34), 0.90, "brick_blank_n.png", 1.45, false, orm_brick)
	lib["clay_tile"] = Tex.mat("roof_teja.png", Color(0.88, 0.42, 0.24), 0.84, "roof_teja_n.png", 1.40, false, orm_tile)
	lib["paver_plaza"] = Tex.mat("paver.png", Color(0.86, 0.83, 0.78), 0.85, "paver_n.png", 1.45, false, orm_paver)
	lib["wood_republican"] = Tex.mat("g_garage_wood.png", Color(0.46, 0.28, 0.16), 0.72, "g_garage_wood_n.png", 1.25, false, orm_wood)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.11, 0.12, 0.14)
	iron.roughness = 0.38
	iron.metallic = 0.78
	lib["wrought_iron"] = iron
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = Color(0.38, 0.31, 0.19)
	bronze.roughness = 0.34
	bronze.metallic = 0.86
	lib["bronze_statue"] = bronze
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.16, 0.26, 0.36, 0.84)
	glass.roughness = 0.08
	glass.metallic = 0.48
	lib["glass_window"] = glass
	return lib
