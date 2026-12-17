#!/usr/bin/env python3
"""
GTA PASTO — Fase 7.1: Auditoria Cartografica Independiente y Mapa Diagnostico SVG.

Comprueba de forma independiente (sin confiar en contadores del generador):
1. Superficie del poligono en proyeccion Transverse Mercator EPSG:3115 (MAGNA-SIRGAS / Colombia West)
   y en proyeccion equirectangular local centrada en Plaza de Narino.
2. Capa oficial de barrios del Geoportal de Pasto (MapServer/1): total registros, nombres distintos,
   duplicados, sin nombre, comunas, y comparacion frente a los 38 barrios base.
3. Edificios separados por origen: OSM real (con altura explicita vs estimada) vs sinteticos/infill vs invalidos.
4. Conectividad real de la red vial: nodos, segmentos, intersecciones, componentes conexas,
   cruces entre sectores 250x250 m y vias duplicadas.
5. Auditoria del DEM SRTM GL1 (~30 m fuente vs rejilla interpolada de 8,0 m) y verificacion de Galeras.
6. Generacion de mapa diagnostico vectorial en docs/diagnostics/pasto_48km2_overview.svg.
"""

from __future__ import annotations

import array
import json
import math
import struct
import sys
from collections import Counter, deque
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GIS_DIR = Path("/tmp/gtapasto_gis")
DIAG_SVG = ROOT / "docs" / "diagnostics" / "pasto_48km2_overview.svg"

# Parametros EPSG:3115 (MAGNA-SIRGAS / Colombia West zone, Transverse Mercator)
# Ellipsoid GRS80: a=6378137.0, f=1/298.257222101, lat0=4.5962004167, lon0=-77.0775079167, k0=1.0, FE=1000000, FN=1000000
GRS80_A = 6378137.0
GRS80_F = 1.0 / 298.257222101
GRS80_E2 = 2.0 * GRS80_F - GRS80_F * GRS80_F
EPSG3115_LAT0 = math.radians(4.596200416666667)
EPSG3115_LON0 = math.radians(-77.077507916666667)

LAT0, LON0 = 1.21361, -77.28111
KLAT = 110574.0
KLON = 111320.0 * math.cos(math.radians(LAT0))
GALERAS_LL = (1.22111, -77.35917)


def wgs84_to_epsg3115(lat_deg: float, lon_deg: float) -> tuple[float, float]:
    """Proyeccion Transverse Mercator (GRS80) para EPSG:3115 (MAGNA-SIRGAS Colombia West)."""
    phi = math.radians(lat_deg)
    lam = math.radians(lon_deg)
    e2 = GRS80_E2
    ep2 = e2 / (1.0 - e2)
    sin_p = math.sin(phi)
    cos_p = math.cos(phi)
    tan_p = math.tan(phi)
    N = GRS80_A / math.sqrt(1.0 - e2 * sin_p * sin_p)
    T = tan_p * tan_p
    C = ep2 * cos_p * cos_p
    A = cos_p * (lam - EPSG3115_LON0)

    def meridional_arc(p: float) -> float:
        return GRS80_A * (
            (1.0 - e2 / 4.0 - 3.0 * e2 * e2 / 64.0 - 5.0 * e2 ** 3 / 256.0) * p
            - (3.0 * e2 / 8.0 + 3.0 * e2 * e2 / 32.0 + 45.0 * e2 ** 3 / 1024.0) * math.sin(2.0 * p)
            + (15.0 * e2 * e2 / 256.0 + 45.0 * e2 ** 3 / 1024.0) * math.sin(4.0 * p)
            - (35.0 * e2 ** 3 / 3072.0) * math.sin(6.0 * p)
        )

    M = meridional_arc(phi)
    M0 = meridional_arc(EPSG3115_LAT0)
    E = 1000000.0 + N * (
        A
        + (1.0 - T + C) * A ** 3 / 6.0
        + (5.0 - 18.0 * T + T * T + 72.0 * C - 58.0 * ep2) * A ** 5 / 120.0
    )
    No = 1000000.0 + (M - M0) + N * tan_p * (
        A * A / 2.0
        + (5.0 - T + 9.0 * C + 4.0 * C * C) * A ** 4 / 24.0
        + (61.0 - 58.0 * T + T * T + 600.0 * C - 330.0 * ep2) * A ** 6 / 720.0
    )
    return E, No


def poly_area_km2(pts: list[tuple[float, float]]) -> float:
    s = 0.0
    n = len(pts)
    for i in range(n):
        x1, y1 = pts[i]
        x2, y2 = pts[(i + 1) % n]
        s += x1 * y2 - x2 * y1
    return abs(s) * 0.5 / 1e6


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


def main() -> int:
    print("=== GTA PASTO — Auditoria Cartografica Independiente (Fase 7.1) ===")
    d = json.load(open(ROOT / "data" / "map.json", encoding="utf-8"))
    cov = d["coverage"]
    poly_ll = cov["polygon_wgs84"]
    poly_local = cov["polygon_local_m"]

    # 1) Superficie independiente en EPSG:3115 vs local
    pts_3115 = [wgs84_to_epsg3115(lat, lon) for lat, lon in poly_ll]
    area_3115 = poly_area_km2(pts_3115)
    area_local = poly_area_km2([(p[0], p[1]) for p in poly_local])
    e_vals = [p[0] for p in pts_3115]
    n_vals = [p[1] for p in pts_3115]
    bbox_3115 = (max(e_vals) - min(e_vals)) * (max(n_vals) - min(n_vals)) / 1e6
    print(f"[1. SUPERFICIE] EPSG:3115 = {area_3115:.3f} km2 | Local = {area_local:.3f} km2 | Delta = {abs(area_3115 - area_local):.4f} km2")
    print(f"                EPSG:3115 E-W = {max(e_vals)-min(e_vals):.1f} m | N-S = {max(n_vals)-min(n_vals):.1f} m | Envolvente = {bbox_3115:.3f} km2")

    # 2) Auditoria independiente de Barrios (Geoportal crudo + map.json)
    gp_path = GIS_DIR / "pasto_barrios.geojson"
    if gp_path.exists():
        gp = json.load(open(gp_path, encoding="utf-8"))
        feats = gp.get("features", [])
        raw_names = [str(f.get("properties", {}).get("sector", "")).strip() for f in feats]
        unnamed = sum(1 for n in raw_names if not n)
        distinct_raw = {n.lower() for n in raw_names if n}
        comunas = Counter(str(f.get("properties", {}).get("comuna", "")).strip() for f in feats)
        dup_names = {n: c for n, c in Counter(n.lower() for n in raw_names if n).items() if c > 1}
        print(f"[2. GEOPORTAL]  Registros totales={len(feats)} | Nombres distintos={len(distinct_raw)} | Sin nombre={unnamed} | Nombres repetidos={len(dup_names)} | Comunas={len(comunas)}")
    barrios = d.get("barrios", [])
    b_names = [str(b.get("name", "")).strip() for b in barrios]
    b_distinct = {n.lower() for n in b_names if n}
    b_base = sum(1 for b in barrios if b.get("source") != "Geoportal Pasto")
    b_gp = sum(1 for b in barrios if b.get("source") == "Geoportal Pasto")
    print(f"    [map.json]  Registros={len(barrios)} | Nombres distintos={len(b_distinct)} | Base v31={b_base} | Geoportal={b_gp}")

    # 3) Edificios por procedencia
    blds = d.get("buildings", [])
    b_infill = sum(1 for b in blds if b.get("infill"))
    b_osm = len(blds) - b_infill
    b_h_real = sum(1 for b in blds if float(b.get("h", 0.0)) > 0.0)
    b_h_est = len(blds) - b_h_real
    b_invalid = sum(1 for b in blds if len(b.get("pts", [])) < 3)
    secs_b = {}
    for b in blds:
        pts = b["pts"]
        if len(pts) < 3:
            continue
        cx = sum(p[0] for p in pts) / len(pts)
        cz = sum(p[1] for p in pts) / len(pts)
        k = (math.floor(cx / 250.0), math.floor(cz / 250.0))
        secs_b[k] = secs_b.get(k, 0) + 1
    urban_km2 = len(secs_b) * 0.0625
    print(f"[3. EDIFICIOS]  Total={len(blds)} | Huellas OSM/base={b_osm} | Sinteticos/infill={b_infill} | Altura real={b_h_real} | Altura estimada={b_h_est} | Invalidos={b_invalid}")
    print(f"                Sectores 250m urbanizados={len(secs_b)} (~{urban_km2:.2f} km2), zonas naturales/periferia=~{max(0.0, area_3115 - urban_km2):.2f} km2")

    # 4) Conectividad vial
    roads = d.get("roads", [])
    adj: dict[tuple[int, int], set[tuple[int, int]]] = {}
    seg_count = 0
    cross_sec = 0
    for r in roads:
        pts = r.get("pts", [])
        for a, b in zip(pts[:-1], pts[1:]):
            seg_count += 1
            ka = (round(a[0] * 2), round(a[1] * 2))
            kb = (round(b[0] * 2), round(b[1] * 2))
            adj.setdefault(ka, set()).add(kb)
            adj.setdefault(kb, set()).add(ka)
            if (math.floor(a[0] / 250.0), math.floor(a[1] / 250.0)) != (math.floor(b[0] / 250.0), math.floor(b[1] / 250.0)):
                cross_sec += 1
    visited: set[tuple[int, int]] = set()
    comp_sizes: list[int] = []
    for node in adj:
        if node in visited:
            continue
        q = deque([node])
        visited.add(node)
        cnt = 0
        while q:
            u = q.popleft()
            cnt += 1
            for v in adj[u]:
                if v not in visited:
                    visited.add(v)
                    q.append(v)
        comp_sizes.append(cnt)
    comp_sizes.sort(reverse=True)
    intersections = sum(1 for n, nbs in adj.items() if len(nbs) >= 3)
    largest_pct = (100.0 * comp_sizes[0] / max(1, len(adj))) if comp_sizes else 0.0
    print(f"[4. VIALIDAD]   Vias={len(roads)} | Segmentos={seg_count} | Nodos={len(adj)} | Intersecciones(>=3)={intersections} | Cruces sector={cross_sec}")
    print(f"                Componentes conexas={len(comp_sizes)} | Red principal={comp_sizes[0] if comp_sizes else 0} nodos ({largest_pct:.1f}%)")

    # 5) DEM y Galeras
    tbin = (ROOT / "data" / "terrain.bin").read_bytes()
    magic, nx, nz, cell, x0, z0 = struct.unpack_from("<4s2i3f", tbin, 0)
    hs = array.array("f")
    hs.frombytes(tbin[24:])
    nan_cnt = sum(1 for v in hs if math.isnan(v) or math.isinf(v))
    max_step = 0.0
    for iz in range(nz):
        row = iz * nx
        for ix in range(nx - 1):
            df = abs(hs[row + ix + 1] - hs[row + ix])
            if df > max_step:
                max_step = df
    gx = (GALERAS_LL[1] - LON0) * KLON
    gz = -(GALERAS_LL[0] - LAT0) * KLAT
    gal_dist_km = math.hypot(gx, gz) / 1000.0
    gal_inside = point_in_poly(gx, gz, poly_local)
    print(f"[5. DEM/GALERAS] terrain.bin magic={magic.decode()} {nx}x{nz} cell={cell}m (interpolado desde SRTM ~30m) | NaN={nan_cnt} | max_delta_celda={max_step:.2f} m")
    print(f"                 Volcan Galeras local=({gx:.0f}, {gz:.0f}) m | dist a Plaza de Narino={gal_dist_km:.2f} km | dentro del poligono={gal_inside}")

    # 6) Generar mapa diagnostico SVG ligero
    DIAG_SVG.parent.mkdir(parents=True, exist_ok=True)
    W, H = 900, 900
    min_x, max_x = min(p[0] for p in poly_local) - 250, max(p[0] for p in poly_local) + 250
    min_z, max_z = min(p[1] for p in poly_local) - 250, max(p[1] for p in poly_local) + 250
    sc = min((W - 80) / (max_x - min_x), (H - 80) / (max_z - min_z))

    def sx(x: float) -> float:
        return 40.0 + (x - min_x) * sc

    def sz(z: float) -> float:
        return 40.0 + (z - min_z) * sc

    svg = [
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}">',
        '<rect width="100%" height="100%" fill="#0d1117"/>',
        '<g stroke="#1f2937" stroke-width="0.6">',
    ]
    # Cuadricula 250m + sectores urbanizados
    for (cx, cz), cnt in secs_b.items():
        x_m, z_m = cx * 250.0, cz * 250.0
        alpha = min(0.55, 0.12 + cnt / 450.0)
        svg.append(f'<rect x="{sx(x_m):.1f}" y="{sz(z_m):.1f}" width="{250.0*sc:.1f}" height="{250.0*sc:.1f}" fill="#3b82f6" fill-opacity="{alpha:.2f}"/>')
    svg.append("</g>")
    # Vias principales
    svg.append('<g fill="none" stroke="#9ca3af" stroke-width="0.6" stroke-opacity="0.65">')
    for r in roads:
        if r.get("type") in ("trunk", "primary", "secondary", "tertiary"):
            pts_str = " ".join(f"{sx(p[0]):.1f},{sz(p[1]):.1f}" for p in r["pts"])
            svg.append(f'<polyline points="{pts_str}"/>')
    svg.append("</g>")
    # Poligono de 48 km2
    poly_str = " ".join(f"{sx(p[0]):.1f},{sz(p[1]):.1f}" for p in poly_local)
    svg.append(f'<polygon points="{poly_str}" fill="none" stroke="#facc15" stroke-width="2.5"/>')
    # Hitos clave
    hits = [
        ("Plaza de Narino", 0.0, 0.0, "#ef4444"),
        ("Pandiaco", -1156.0, -1204.0, "#22c55e"),
        ("Torobajo/Udenar", -1323.0, -2033.0, "#22c55e"),
        ("Terminal", 1347.0, 1394.0, "#f97316"),
        ("Nueva Aranda", 1025.0, -1350.0, "#38bdf8"),
    ]
    for nm, hx, hz, col in hits:
        svg.append(f'<circle cx="{sx(hx):.1f}" cy="{sz(hz):.1f}" r="5" fill="{col}"/>')
        svg.append(f'<text x="{sx(hx)+7:.1f}" y="{sz(hz)+4:.1f}" fill="#f8fafc" font-family="sans-serif" font-size="12">{nm}</text>')
    svg.append(f'<text x="20" y="24" fill="#facc15" font-family="sans-serif" font-size="14">GTA PASTO — Diagnostico 48.0 km2 (EPSG:3115={area_3115:.2f} km2 | {len(blds)} edif | {len(roads)} vias | {len(secs_b)} sectores)</text>')
    svg.append('<text x="20" y="885" fill="#94a3b8" font-family="sans-serif" font-size="11">← Volcan Galeras (8.73 km al Oeste, horizonte visual fuera del poligono jugable) | Fuentes: OSM (ODbL), Geoportal Pasto, SRTM GL1</text>')
    svg.append("</svg>")
    DIAG_SVG.write_text("\n".join(svg), encoding="utf-8")
    print(f"[6. DIAGNOSTICO] Mapa vectorial generado en {DIAG_SVG.relative_to(ROOT)} ({DIAG_SVG.stat().st_size / 1024:.1f} KB)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
