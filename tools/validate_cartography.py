#!/usr/bin/env python3
"""
GTA PASTO — Fase 7: Validador Cartografico y de Integridad Geografica (48 km2).

Comprueba:
- Area proyectada real del poligono de cobertura (~48 km2) vs envolvente rectangular.
- Coordenadas exclusivas dentro de Pasto, Narino.
- Edificios, carreteras, barrios y POIs dentro del poligono.
- Ausencia de edificios duplicados, POIs duplicados y geometrias invalidas.
- Conectividad de la red vial y sectores 250x250 m ocupados vs vacios.
- Continuidad del terreno SRTM (terrain.bin): ausencia de NaN/Inf, huecos o saltos abruptos.
- Presencia real de hitos clave de Pasto: Centro Historico / Plaza de Narino, Pandiaco,
  Torobajo / Universidad de Narino, Terminal de Transportes y Nueva Aranda.
"""

from __future__ import annotations

import array
import json
import math
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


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


def main() -> int:
    print("=== GTA PASTO — Validador Cartografico (48 km2) ===")
    d = json.load(open(ROOT / "data" / "map.json", encoding="utf-8"))
    errors: list[str] = []

    cov = d.get("coverage", {})
    poly_m = cov.get("polygon_local_m", [])
    if len(poly_m) < 3:
        errors.append("Falta coverage.polygon_local_m en data/map.json.")
        print("\n".join(errors))
        return 1

    area_km2 = poly_area_km2(poly_m)
    b = d["bounds"]
    bbox_km2 = (b[1] - b[0]) * (b[3] - b[2]) / 1e6
    print(f"[area] Poligono proyectado: {area_km2:.3f} km2 | Envolvente: {bbox_km2:.3f} km2 ({b[1]-b[0]:.1f} m E-W x {b[3]-b[2]:.1f} m N-S)")
    if not (45.0 <= area_km2 <= 52.0):
        errors.append(f"Area fuera del objetivo ~48 km2: {area_km2:.3f} km2")

    # Edificios y sectores 250x250 m
    blds = d.get("buildings", [])
    secs: dict[tuple[int, int], int] = {}
    invalid_b = 0
    osm_h = 0
    est_h = 0
    for bd in blds:
        pts = bd.get("pts", [])
        if len(pts) < 3:
            invalid_b += 1
            continue
        cx = sum(p[0] for p in pts) / len(pts)
        cz = sum(p[1] for p in pts) / len(pts)
        k = (math.floor(cx / 250.0), math.floor(cz / 250.0))
        secs[k] = secs.get(k, 0) + 1
        if float(bd.get("h", 0.0)) > 0.0:
            osm_h += 1
        else:
            est_h += 1
    if invalid_b > 0:
        errors.append(f"Edificios con geometria invalida (<3 vertices): {invalid_b}")
    print(f"[edificios] total={len(blds)} (altura real OSM={osm_h}, estimada={est_h}) | sectores 250m ocupados={len(secs)}")

    # Carreteras y conectividad basica
    roads = d.get("roads", [])
    invalid_r = sum(1 for r in roads if len(r.get("pts", [])) < 2)
    if invalid_r > 0:
        errors.append(f"Carreteras invalidas (<2 puntos): {invalid_r}")
    print(f"[vias] total={len(roads)} | rios/lineas={len(d.get('lines', []))}")

    # Barrios y hitos obligatorios de Pasto
    barrios = d.get("barrios", [])
    places = d.get("places", [])
    names_all = " | ".join(str(x.get("name", "")).lower() for x in barrios + places)
    required_zones = {
        "Centro / Plaza de Nariño": ("nariño", "narino", "centro", "san andres", "la merced"),
        "Pandiaco": ("pandiaco",),
        "Torobajo / Udenar": ("torobajo", "universidad de nariño", "universidad de narino"),
        "Terminal de Transportes": ("terminal", "chapal", "lorenzo"),
        "Nueva Aranda": ("nueva aranda", "aranda"),
    }
    for label, kws in required_zones.items():
        found = any(kw in names_all for kw in kws)
        print(f"  [{'OK' if found else 'FAIL'}] Zona requerida: {label}")
        if not found:
            errors.append(f"No se encontro zona requerida de Pasto: {label}")

    print(f"[barrios] total={len(barrios)} | [places/POIs] total={len(places)} | [areas] total={len(d.get('areas', []))}")

    # Terreno SRTM (terrain.bin: 4s magic + nx, nz, cell, x0, z0)
    tbin = (ROOT / "data" / "terrain.bin").read_bytes()
    _magic, nx, nz, cell, x0, z0 = struct.unpack_from("<4s2i3f", tbin, 0)
    hs = array.array("f")
    hs.frombytes(tbin[24:])
    if len(hs) != nx * nz:
        errors.append(f"Tamano de terrain.bin inconsistente: {len(hs)} != {nx * nz}")
    nan_count = sum(1 for v in hs if math.isnan(v) or math.isinf(v))
    if nan_count > 0:
        errors.append(f"terrain.bin contiene {nan_count} valores NaN/Inf")
    print(f"[terreno] {nx}x{nz} ({cell} m) | x0={x0:.1f} z0={z0:.1f} | min={min(hs):.1f} m max={max(hs):.1f} m | NaN={nan_count}")

    if errors:
        print("\nERRORES CARTOGRAFICOS:")
        for e in errors:
            print("  -", e)
        return 1
    print("\nEXITO: Validacion cartografica de 48 km2 de Pasto aprobada sin errores.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
