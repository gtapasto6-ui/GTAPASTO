#!/usr/bin/env python3
"""
GTA PASTO — Fase 7: Pipeline reproducible (100% Python stdlib, sin dependencias externas)
de expansion geografica real a 48 km2 de San Juan de Pasto, Narino, Colombia.

Integra:
1. Dataset base original de Pasto (protegido, conservando todas sus coordenadas).
2. Geoportal Oficial de Pasto (MapServer Layer 1: Barrios oficiales).
3. OpenStreetMap (vias, edificios, POIs, parques, canchas, rios) recortado al poligono de 48,0 km2.
4. Modelo Digital de Elevacion real SRTM GL1 30m (tools/N01W078.hgt.gz).

Genera:
- data/map.json
- data/terrain.bin (rejilla continua CELL=8.0 m)
- data/splat.png (mapa RGB de suelo/vegetacion/vias)
"""

from __future__ import annotations

import array
import gzip
import json
import math
import struct
import sys
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GIS_DIR = Path("/tmp/gtapasto_gis")
BACKUP_RAW = Path("/tmp/gtapasto_backup_v31/map_raw.json")
DEM_PATH = ROOT / "tools" / "N01W078.hgt.gz"

LAT0, LON0 = 1.21361, -77.28111  # Plaza de Narino, Pasto = (0, 0)
KLAT = 110574.0
KLON = 111320.0 * math.cos(math.radians(LAT0))
CELL = 8.0
MARGIN = 160.0

POLY_LL = [
    [1.18098, -77.30660],
    [1.21006, -77.31339],
    [1.23914, -77.30563],
    [1.24738, -77.27510],
    [1.24108, -77.25232],
    [1.21490, -77.24456],
    [1.18437, -77.25038],
    [1.17710, -77.27801],
]

ROAD_W = {
    "trunk": 14.0, "trunk_link": 10.0,
    "primary": 12.0, "primary_link": 9.0,
    "secondary": 11.0, "secondary_link": 8.0,
    "tertiary": 9.0, "tertiary_link": 7.0,
    "residential": 7.0, "unclassified": 6.0,
    "living_street": 5.0, "service": 4.5,
    "track": 3.0, "footway": 1.8, "pedestrian": 4.0,
    "path": 1.5, "steps": 2.0, "cycleway": 2.0,
}


def proj(lat: float, lon: float) -> list[float]:
    return [round((lon - LON0) * KLON, 2), round(-(lat - LAT0) * KLAT, 2)]


def point_in_poly(x: float, z: float, poly: list[list[float]]) -> bool:
    inside = False
    n = len(poly)
    j = n - 1
    for i in range(n):
        xi, zi = poly[i]
        xj, zj = poly[j]
        if ((zi > z) != (zj > z)) and (x < (xj - xi) * (z - zi) / (zj - zi + 1e-12) + xi):
            inside = not inside
        j = i
    return inside


def poly_area_km2(pts: list[list[float]]) -> float:
    s = 0.0
    n = len(pts)
    for i in range(n):
        x1, y1 = pts[i]
        x2, y2 = pts[(i + 1) % n]
        s += x1 * y2 - x2 * y1
    return abs(s) * 0.5 / 1e6


def classify_building(tags: dict) -> str:
    b = str(tags.get("building", "yes")).lower()
    if b in ("commercial", "retail", "supermarket", "shop") or "shop" in tags:
        return "commercial"
    if b in ("school", "university", "college", "hospital", "church", "cathedral", "public", "civic", "government"):
        return "institutional"
    if b in ("industrial", "warehouse", "factory"):
        return "industrial"
    return "residential"


def extract_height(tags: dict) -> tuple[float, str]:
    try:
        if "height" in tags:
            val = float(str(tags["height"]).split()[0].replace("m", ""))
            return max(3.0, round(val, 2)), "osm"
        if "building:levels" in tags:
            val = float(str(tags["building:levels"]).split(";")[0]) * 3.0
            return max(3.0, round(val, 2)), "osm"
    except ValueError:
        pass
    return 0.0, "estimated"


def place_kind(t: dict) -> str:
    n = str(t.get("name", ""))
    a = str(t.get("amenity", ""))
    l = str(t.get("leisure", ""))
    b = str(t.get("building", ""))
    if a == "place_of_worship" and (n.startswith("Virgen") or n.startswith("Monumento") or n.startswith("Arc")):
        return "shrine"
    if a == "place_of_worship" or b in ("church", "cathedral"):
        return "church"
    if a in ("school", "university", "college"):
        return "school"
    if a in ("hospital", "clinic"):
        return "hospital"
    if a in ("police", "prison", "library", "pharmacy", "restaurant", "music_school", "bus_station"):
        return a
    if a == "community_centre":
        return "community"
    if t.get("landuse") == "cemetery":
        return "cemetery"
    if l == "sports_centre":
        return "sports_roof"
    if l == "pitch":
        return "pitch"
    if l in ("playground", "fitness_station"):
        return "playground"
    if l in ("park", "garden") or t.get("landuse") == "recreation_ground":
        return "park"
    if l == "swimming_pool":
        return "pool"
    if t.get("natural") == "water":
        return "water"
    if t.get("man_made") == "cross":
        return "cross"
    return ""


def write_png_rgb(path: Path, width: int, height: int, rgb: bytearray) -> None:
    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    raw = bytearray()
    stride = width * 3
    for y in range(height):
        raw.append(0)  # filter type 0
        start = y * stride
        raw.extend(rgb[start:start + stride])
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 6)) + chunk(b"IEND", b"")
    path.write_bytes(png)


def load_srtm(path: Path) -> tuple[array.array, int, int, int]:
    op = gzip.open if path.name.endswith(".gz") else open
    with op(path, "rb") as f:
        raw = f.read()
    n = math.isqrt(len(raw) // 2)
    arr = array.array("h")
    arr.frombytes(raw)
    if sys.byteorder == "little":
        arr.byteswap()
    name = path.name[:7]
    la0 = int(name[1:3]) * (1 if name[0] == "N" else -1)
    lo0 = int(name[4:7]) * (1 if name[3] == "E" else -1)
    return arr, n, la0, lo0


def sample_srtm(arr: array.array, n: int, la0: int, lo0: int, lat: float, lon: float) -> float:
    r = max(0.0, min(n - 1.001, (la0 + 1.0 - lat) * (n - 1)))
    c = max(0.0, min(n - 1.001, (lon - lo0) * (n - 1)))
    ir, ic = int(r), int(c)
    fr, fc = r - ir, c - ic
    i00 = ir * n + ic
    h00 = arr[i00]
    h01 = arr[i00 + 1]
    h10 = arr[i00 + n]
    h11 = arr[i00 + n + 1]
    if h00 < -1000:
        h00 = 2530
    if h01 < -1000:
        h01 = h00
    if h10 < -1000:
        h10 = h00
    if h11 < -1000:
        h11 = h00
    return (h00 * (1.0 - fc) + h01 * fc) * (1.0 - fr) + (h10 * (1.0 - fc) + h11 * fc) * fr


def main() -> int:
    print("=== GTA PASTO — Expansion Geografica Real a 48 km2 (stdlib) ===")
    poly_m = [proj(lat, lon) for lat, lon in POLY_LL]
    area_km2 = poly_area_km2(poly_m)
    xs = [p[0] for p in poly_m]
    zs = [p[1] for p in poly_m]
    print(f"[poly] Area proyectada: {area_km2:.3f} km2 | E-W: {max(xs)-min(xs):.1f} m | N-S: {max(zs)-min(zs):.1f} m")

    # 1) Dataset base original protegido
    base_path = BACKUP_RAW if BACKUP_RAW.exists() else (ROOT / "data" / "map_raw.json")
    base = json.load(open(base_path, encoding="utf-8"))
    roads = list(base.get("roads", []))
    buildings = list(base.get("buildings", []))
    areas = list(base.get("areas", []))
    blocks = list(base.get("blocks", []))
    barrios = list(base.get("barrios", []))
    places = list(base.get("places", []))
    lines = list(base.get("lines", []))
    walls = list(base.get("walls", []))
    print(f"[base] roads={len(roads)} buildings={len(buildings)} barrios={len(barrios)} places={len(places)}")

    # 2) Barrios oficiales del Geoportal de Pasto
    barrio_names_seen = {str(b["name"]).strip().lower() for b in barrios}
    gp_path = GIS_DIR / "pasto_barrios.geojson"
    gp_added = 0
    if gp_path.exists():
        gp = json.load(open(gp_path, encoding="utf-8"))
        for feat in gp.get("features", []):
            props = feat.get("properties", {})
            geom = feat.get("geometry") or {}
            name = str(props.get("sector", "")).strip()
            if not name or name.lower() in barrio_names_seen:
                continue
            coords = geom.get("coordinates", [])
            gtype = geom.get("type", "")
            ring = []
            if gtype == "Polygon" and coords:
                ring = coords[0]
            elif gtype == "MultiPolygon" and coords and coords[0]:
                ring = coords[0][0]
            if len(ring) < 3:
                continue
            pts_m = [proj(float(c[1]), float(c[0])) for c in ring]
            cx = sum(p[0] for p in pts_m) / len(pts_m)
            cz = sum(p[1] for p in pts_m) / len(pts_m)
            if not point_in_poly(cx, cz, poly_m):
                continue
            barrio_names_seen.add(name.lower())
            barrios.append({
                "name": name,
                "p": [round(cx, 2), round(cz, 2)],
                "comuna": str(props.get("comuna", "")),
                "estrato": str(props.get("estrato", "")),
                "source": "Geoportal Pasto",
            })
            gp_added += 1
    print(f"[geoportal] +{gp_added} barrios oficiales (total={len(barrios)})")

    # 3) Carreteras y rios OSM
    road_cells: dict[tuple[int, int], list[tuple[list[float], list[float]]]] = {}
    for r in roads:
        pts = r["pts"]
        for a, b in zip(pts[:-1], pts[1:]):
            mx, mz = (a[0] + b[0]) * 0.5, (a[1] + b[1]) * 0.5
            road_cells.setdefault((int(mx // 20), int(mz // 20)), []).append((a, b))

    def near_existing_road(p: list[float]) -> bool:
        cx, cz = int(p[0] // 20), int(p[1] // 20)
        for dx in (-1, 0, 1):
            for dz in (-1, 0, 1):
                for a, b in road_cells.get((cx + dx, cz + dz), []):
                    vx, vz = b[0] - a[0], b[1] - a[1]
                    l2 = vx * vx + vz * vz + 1e-9
                    u = max(0.0, min(1.0, ((p[0] - a[0]) * vx + (p[1] - a[1]) * vz) / l2))
                    if math.hypot(p[0] - a[0] - u * vx, p[1] - a[1] - u * vz) < 1.2:
                        return True
        return False

    osm_roads_added = 0
    osm_lines_added = 0
    seen_line_ids = {str(ln.get("id", "")) for ln in lines}
    osm_r_path = GIS_DIR / "osm_roads.json"
    if osm_r_path.exists():
        od = json.load(open(osm_r_path, encoding="utf-8"))
        nodes = {e["id"]: (e["lat"], e["lon"]) for e in od["elements"] if e["type"] == "node"}
        for e in od["elements"]:
            if e["type"] != "way":
                continue
            tags = e.get("tags", {})
            pts = [proj(*nodes[nid]) for nid in e.get("nodes", []) if nid in nodes]
            if len(pts) < 2:
                continue
            inside_pts = [p for p in pts if point_in_poly(p[0], p[1], poly_m)]
            if len(inside_pts) < 2:
                continue
            if tags.get("waterway") == "river":
                lid = f"w{e['id']}"
                if lid not in seen_line_ids:
                    seen_line_ids.add(lid)
                    lines.append({"id": lid, "kind": "river", "name": tags.get("name", ""), "pts": inside_pts})
                    osm_lines_added += 1
                continue
            hw = tags.get("highway", "")
            if hw not in ROAD_W:
                continue
            mid = inside_pts[len(inside_pts) // 2]
            if near_existing_road(inside_pts[0]) and near_existing_road(inside_pts[-1]) and near_existing_road(mid):
                continue
            roads.append({
                "type": hw.replace("_link", ""),
                "name": tags.get("name", ""),
                "w": ROAD_W[hw],
                "pts": inside_pts,
            })
            osm_roads_added += 1
    print(f"[osm_roads] +{osm_roads_added} vias, +{osm_lines_added} rios (total vias={len(roads)})")

    # 4) Edificios OSM deduplicados
    bld_cells: dict[tuple[int, int], list[tuple[float, float]]] = {}
    for bd in buildings:
        pts = bd["pts"]
        if len(pts) < 3:
            continue
        cx = sum(p[0] for p in pts) / len(pts)
        cz = sum(p[1] for p in pts) / len(pts)
        bld_cells.setdefault((int(cx // 15), int(cz // 15)), []).append((cx, cz))

    def has_nearby_building(cx: float, cz: float) -> bool:
        gx, gz = int(cx // 15), int(cz // 15)
        for dx in (-1, 0, 1):
            for dz in (-1, 0, 1):
                for bx, bz in bld_cells.get((gx + dx, gz + dz), []):
                    if (bx - cx) ** 2 + (bz - cz) ** 2 < 9.0:
                        return True
        return False

    osm_blds_added = 0
    osm_b_path = GIS_DIR / "osm_buildings.json"
    if osm_b_path.exists():
        od = json.load(open(osm_b_path, encoding="utf-8"))
        nodes = {e["id"]: (e["lat"], e["lon"]) for e in od["elements"] if e["type"] == "node"}
        for e in od["elements"]:
            if e["type"] != "way":
                continue
            nds = e.get("nodes", [])
            if len(nds) < 4:
                continue
            pts = [proj(*nodes[nid]) for nid in nds[:-1] if nid in nodes]
            if len(pts) < 3 or len(pts) > 32:
                continue
            cx = sum(p[0] for p in pts) / len(pts)
            cz = sum(p[1] for p in pts) / len(pts)
            if not point_in_poly(cx, cz, poly_m):
                continue
            if has_nearby_building(cx, cz):
                continue
            tags = e.get("tags", {})
            h, hsrc = extract_height(tags)
            btype = classify_building(tags)
            buildings.append({
                "pts": pts,
                "h": h,
                "h_src": hsrc,
                "btype": btype,
                "name": tags.get("name", ""),
                "src": "osm",
            })
            bld_cells.setdefault((int(cx // 15), int(cz // 15)), []).append((cx, cz))
            osm_blds_added += 1
    print(f"[osm_buildings] +{osm_blds_added} edificios reales (total={len(buildings)})")

    # 5) POIs, parques y canchas OSM
    seen_place_ids = {str(p.get("id", "")) for p in places}
    place_cells: dict[tuple[int, int], list[tuple[float, float, str]]] = {}
    for p in places:
        pts = p.get("pts", [])
        if pts:
            cx = sum(q[0] for q in pts) / len(pts)
            cz = sum(q[1] for q in pts) / len(pts)
            place_cells.setdefault((int(cx // 30), int(cz // 30)), []).append((cx, cz, str(p.get("kind", ""))))

    osm_places_added = 0
    osm_areas_added = 0
    osm_p_path = GIS_DIR / "osm_places.json"
    if osm_p_path.exists():
        od = json.load(open(osm_p_path, encoding="utf-8"))
        nodes = {e["id"]: (e["lat"], e["lon"]) for e in od["elements"] if e["type"] == "node"}
        for e in od["elements"]:
            tags = e.get("tags", {})
            if not tags:
                continue
            k = place_kind(tags)
            if not k:
                continue
            pid = f"{e['type'][0]}{e['id']}_0"
            if pid in seen_place_ids:
                continue
            if e["type"] == "node":
                p = proj(e["lat"], e["lon"])
                pts = [p]
                cx, cz = p[0], p[1]
            elif e["type"] == "way":
                nds = e.get("nodes", [])
                if len(nds) < 4:
                    continue
                pts = [proj(*nodes[nid]) for nid in nds[:-1] if nid in nodes]
                if len(pts) < 3:
                    continue
                cx = sum(q[0] for q in pts) / len(pts)
                cz = sum(q[1] for q in pts) / len(pts)
            else:
                continue
            if not point_in_poly(cx, cz, poly_m):
                continue
            gx, gz = int(cx // 30), int(cz // 30)
            dup = False
            for dx in (-1, 0, 1):
                for dz in (-1, 0, 1):
                    for px, pz, pk in place_cells.get((gx + dx, gz + dz), []):
                        if pk == k and (px - cx) ** 2 + (pz - cz) ** 2 < 400.0:
                            dup = True
                            break
            if dup:
                continue
            seen_place_ids.add(pid)
            places.append({
                "id": pid,
                "kind": k,
                "name": str(tags.get("name", "")),
                "sport": str(tags.get("sport", "")),
                "node": e["type"] == "node",
                "building": "building" in tags,
                "pts": pts,
            })
            place_cells.setdefault((gx, gz), []).append((cx, cz, k))
            osm_places_added += 1
            if e["type"] == "way" and k in ("park", "pitch", "playground", "cemetery", "water"):
                akind = "park" if k in ("park", "playground") else ("pitch" if k == "pitch" else k)
                areas.append({"kind": akind, "pts": pts})
                osm_areas_added += 1
    print(f"[osm_places] +{osm_places_added} POIs, +{osm_areas_added} areas (total places={len(places)}, areas={len(areas)})")

    # 6) Terreno 3D real SRTM (N01W078.hgt.gz) con CELL=8.0 m
    x0 = math.floor((min(xs) - MARGIN) / CELL) * CELL
    z0 = math.floor((min(zs) - MARGIN) / CELL) * CELL
    nx = int((max(xs) + MARGIN - x0) / CELL) + 2
    nz = int((max(zs) + MARGIN - z0) / CELL) + 2
    srtm_arr, srtm_n, la0, lo0 = load_srtm(DEM_PATH)

    H_raw = array.array("f", [0.0]) * (nx * nz)
    sample_vals = []
    for iz in range(nz):
        z = z0 + iz * CELL
        lat = LAT0 - z / KLAT
        row_off = iz * nx
        for ix in range(nx):
            x = x0 + ix * CELL
            lon = LON0 + x / KLON
            v = sample_srtm(srtm_arr, srtm_n, la0, lo0, lat, lon)
            H_raw[row_off + ix] = v
            if (iz & 3) == 0 and (ix & 3) == 0:
                sample_vals.append(v)

    sample_vals.sort()
    median_elev = sample_vals[len(sample_vals) // 2]

    # Suavizado 3x3 rapido (reduce ruido del SRTM 30m) + centrado en mediana
    H = array.array("f", [0.0]) * (nx * nz)
    h_min, h_max = 1e9, -1e9
    for iz in range(nz):
        row = iz * nx
        rm = max(0, iz - 1) * nx
        rp = min(nz - 1, iz + 1) * nx
        for ix in range(nx):
            im = max(0, ix - 1)
            ip = min(nx - 1, ix + 1)
            v = (
                H_raw[rm + im] + 2.0 * H_raw[rm + ix] + H_raw[rm + ip]
                + 2.0 * H_raw[row + im] + 4.0 * H_raw[row + ix] + 2.0 * H_raw[row + ip]
                + H_raw[rp + im] + 2.0 * H_raw[rp + ix] + H_raw[rp + ip]
            ) * (1.0 / 16.0) - median_elev
            H[row + ix] = v
            if v < h_min:
                h_min = v
            if v > h_max:
                h_max = v
    print(f"[terrain] SRTM {nx}x{nz} ({CELL} m) | median={median_elev:.1f} m | rel min={h_min:.1f} m max={h_max:.1f} m")

    # Splat RGB (R=pasto, G=tierra/ladera, B=via/urbano)
    rgb = bytearray(nx * nz * 3)
    inv_2c = 1.0 / (2.0 * CELL)
    for iz in range(nz):
        row = iz * nx
        rm = max(0, iz - 1) * nx
        rp = min(nz - 1, iz + 1) * nx
        for ix in range(nx):
            im = max(0, ix - 1)
            ip = min(nx - 1, ix + 1)
            gx_s = (H[row + ip] - H[row + im]) * inv_2c
            gz_s = (H[rp + ix] - H[rm + ix]) * inv_2c
            slope = math.hypot(gx_s, gz_s)
            g_val = max(0.25, min(0.95, 1.0 - slope * 1.8))
            d_val = max(0.05, min(0.75, slope * 2.2))
            off = (row + ix) * 3
            rgb[off] = int(g_val * 255)
            rgb[off + 1] = int(d_val * 255)
            rgb[off + 2] = 0

    for r in roads:
        pts = r["pts"]
        for a, b in zip(pts[:-1], pts[1:]):
            steps = max(1, int(math.hypot(b[0] - a[0], b[1] - a[1]) / (CELL * 0.7)))
            for s in range(steps + 1):
                t = s / steps
                px = a[0] + (b[0] - a[0]) * t
                pz = a[1] + (b[1] - a[1]) * t
                ix = int((px - x0) / CELL)
                iz = int((pz - z0) / CELL)
                if 0 <= ix < nx and 0 <= iz < nz:
                    off = (iz * nx + ix) * 3
                    rgb[off] = 35
                    rgb[off + 1] = 45
                    rgb[off + 2] = 220

    # Elevacion y0 para edificios
    def h_at(x: float, z: float) -> float:
        fx = max(0.0, min(nx - 1.001, (x - x0) / CELL))
        fz = max(0.0, min(nz - 1.001, (z - z0) / CELL))
        ix, iz = int(fx), int(fz)
        tx, tz = fx - ix, fz - iz
        i00 = iz * nx + ix
        return (
            (H[i00] * (1.0 - tx) + H[i00 + 1] * tx) * (1.0 - tz)
            + (H[i00 + nx] * (1.0 - tx) + H[i00 + nx + 1] * tx) * tz
        )

    for bd in buildings:
        pts = bd["pts"]
        if len(pts) >= 3:
            bd["y0"] = round(min(h_at(p[0], p[1]) for p in pts), 2)

    # Guardar terrain.bin (formato exacto de Ground.load_terrain: 4s magic + nx, nz, cell, x0, z0), splat.png y map.json
    out_dir = ROOT / "data"
    with open(out_dir / "terrain.bin", "wb") as f:
        f.write(struct.pack("<4s2i3f", b"TERR", int(nx), int(nz), float(CELL), float(x0), float(z0)))
        if sys.byteorder != "little":
            H.byteswap()
        f.write(H.tobytes())

    write_png_rgb(out_dir / "splat.png", nx, nz, rgb)

    out_map = {
        "origin": {"lat": LAT0, "lon": LON0, "name": "Plaza de Nariño, San Juan de Pasto"},
        "bounds": [round(min(xs), 2), round(max(xs), 2), round(min(zs), 2), round(max(zs), 2)],
        "coverage": {
            "crs": "Equirectangular metric centered at Plaza de Nariño (WGS84 1.21361 N, -77.28111 W)",
            "polygon_wgs84": POLY_LL,
            "polygon_local_m": poly_m,
            "area_km2": round(area_km2, 3),
            "extent_ew_m": round(max(xs) - min(xs), 1),
            "extent_ns_m": round(max(zs) - min(zs), 1),
            "sources": [
                "OpenStreetMap contributors (ODbL) via overpass.osm.lat",
                "Alcaldía de Pasto — Geoportal División Político-Administrativa (Barrios)",
                "NASA SRTM GL1 30m (N01W078.hgt.gz)",
            ],
        },
        "roads": roads,
        "buildings": buildings,
        "areas": areas,
        "blocks": blocks,
        "barrios": barrios,
        "places": places,
        "lines": lines,
        "walls": walls,
        "terrain": {
            "x0": float(x0),
            "z0": float(z0),
            "nx": int(nx),
            "nz": int(nz),
            "cell": float(CELL),
            "source": "SRTM",
            "median_elev_m": round(median_elev, 1),
        },
    }
    with open(out_dir / "map.json", "w", encoding="utf-8") as f:
        json.dump(out_map, f, separators=(",", ":"), ensure_ascii=False)

    print(
        f"[DONE] map.json ({(out_dir / 'map.json').stat().st_size / 1e6:.2f} MB), "
        f"terrain.bin ({(out_dir / 'terrain.bin').stat().st_size / 1e6:.2f} MB), "
        f"splat.png ({(out_dir / 'splat.png').stat().st_size / 1e6:.2f} MB)"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
