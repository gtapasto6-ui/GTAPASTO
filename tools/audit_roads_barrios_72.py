#!/usr/bin/env python3
"""
GTA PASTO — Fase 7.2: Auditoria detallada de Red Vial (37 componentes),
Reconciliacion de Barrios (444 Geoportal vs 38 base vs 451 integrados)
y Calidad Geometrica 3D (edificios vs terreno SRTM).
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


def point_to_poly_dist(x: float, z: float, poly: list[list[float]]) -> float:
    best = 1e18
    n = len(poly)
    for i in range(n):
        ax, az = poly[i]
        bx, bz = poly[(i + 1) % n]
        vx, vz = bx - ax, bz - az
        l2 = vx * vx + vz * vz + 1e-9
        u = max(0.0, min(1.0, ((x - ax) * vx + (z - az) * vz) / l2))
        d = math.hypot(x - (ax + u * vx), z - (az + u * vz))
        if d < best:
            best = d
    return best


def main() -> int:
    print("=== GTA PASTO — Auditoria Vial, Barrios y Geometria 3D (Fase 7.2) ===")
    d = json.load(open(ROOT / "data" / "map.json", encoding="utf-8"))
    poly_m = d["coverage"]["polygon_local_m"]

    # ------------------------------------------------------------------ 1. RED VIAL (37 COMPONENTES)
    roads = d["roads"]
    adj: dict[tuple[int, int], set[tuple[int, int]]] = {}
    node_pos: dict[tuple[int, int], tuple[float, float]] = {}
    node_types: dict[tuple[int, int], set[str]] = {}
    for r in roads:
        rtype = str(r.get("type", ""))
        pts = r.get("pts", [])
        for a, b in zip(pts[:-1], pts[1:]):
            ka = (round(a[0] * 2), round(a[1] * 2))
            kb = (round(b[0] * 2), round(b[1] * 2))
            node_pos[ka] = (a[0], a[1])
            node_pos[kb] = (b[0], b[1])
            adj.setdefault(ka, set()).add(kb)
            adj.setdefault(kb, set()).add(ka)
            node_types.setdefault(ka, set()).add(rtype)
            node_types.setdefault(kb, set()).add(rtype)

    visited: set[tuple[int, int]] = set()
    comps: list[list[tuple[int, int]]] = []
    for n in adj:
        if n in visited:
            continue
        q = deque([n])
        visited.add(n)
        comp = []
        while q:
            u = q.popleft()
            comp.append(u)
            for v in adj[u]:
                if v not in visited:
                    visited.add(v)
                    q.append(v)
        comps.append(comp)
    comps.sort(key=len, reverse=True)

    cats = Counter()
    isolated_nodes_total = 0
    for comp in comps[1:]:
        isolated_nodes_total += len(comp)
        types_in_c = set()
        min_border_d = 1e9
        for u in comp:
            types_in_c.update(node_types[u])
            px, pz = node_pos[u]
            min_border_d = min(min_border_d, point_to_poly_dist(px, pz, poly_m))
        if min_border_d < 120.0:
            cats["cortadas_por_poligono (<120m borde)"] += 1
        elif types_in_c.issubset({"footway", "path", "steps", "pedestrian", "cycleway"}):
            cats["senderos_peatonales_aislados"] += 1
        elif types_in_c.issubset({"service", "track", "unclassified"}):
            cats["accesos_privados_o_servicio"] += 1
        else:
            cats["calles_internas_aisladas"] += 1

    print(f"\n[1. RED VIAL] Componentes totales={len(comps)} | Principal={len(comps[0])} nodos ({100.0*len(comps[0])/len(adj):.2f}%)")
    print(f"              Componentes secundarias={len(comps)-1} ({isolated_nodes_total} nodos, {100.0*isolated_nodes_total/len(adj):.2f}%)")
    for k, v in cats.most_common():
        print(f"                - {k}: {v} componentes")

    # ------------------------------------------------------------------ 2. RECONCILIACION DE BARRIOS
    barrios = d["barrios"]
    base_b = [b for b in barrios if b.get("source") != "Geoportal Pasto"]
    gp_b = [b for b in barrios if b.get("source") == "Geoportal Pasto"]
    print(f"\n[2. BARRIOS]  Integrados en map.json: {len(barrios)} registros ({len(base_b)} base v31 + {len(gp_b)} Geoportal Pasto)")
    gp_path = GIS_DIR / "pasto_barrios.geojson"
    if gp_path.exists():
        gp = json.load(open(gp_path, encoding="utf-8"))
        feats = gp.get("features", [])
        raw_names = [str(f.get("properties", {}).get("sector", "")).strip() for f in feats]
        unnamed = sum(1 for n in raw_names if not n)
        cnt = Counter(n.lower() for n in raw_names if n)
        dups = {k: v for k, v in cnt.items() if v > 1}
        base_set = {str(b["name"]).strip().lower() for b in base_b}
        gp_set = set(cnt.keys())
        overlap = sorted(base_set & gp_set)
        base_only = sorted(base_set - gp_set)
        print(f"              Fuente Geoportal cruda: {len(feats)} poligonos | {len(gp_set)} nombres distintos | {unnamed} sin nombre | {len(dups)} nombres repetidos ({sum(v-1 for v in dups.values())} poligonos extra)")
        print(f"              Cruce Base v31 ({len(base_set)}) vs Geoportal ({len(gp_set)}): {len(overlap)} coinciden exactamente, {len(base_only)} solo en Base v31 (nomenclatura/conjuntos OSM)")
        print(f"              Nombres repetidos en Geoportal: {list(dups.items())[:8]}")

    # ------------------------------------------------------------------ 3. CALIDAD GEOMETRICA 3D (EDIFICIOS VS SRTM)
    tbin = (ROOT / "data" / "terrain.bin").read_bytes()
    _magic, nx, nz, cell, x0, z0 = struct.unpack_from("<4s2i3f", tbin, 0)
    hs = array.array("f")
    hs.frombytes(tbin[24:])

    def h_at(x: float, z: float) -> float:
        fx = max(0.0, min(nx - 1.001, (x - x0) / cell))
        fz = max(0.0, min(nz - 1.001, (z - z0) / cell))
        ix, iz = int(fx), int(fz)
        tx, tz = fx - ix, fz - iz
        i00 = iz * nx + ix
        return (
            (hs[i00] * (1.0 - tx) + hs[i00 + 1] * tx) * (1.0 - tz)
            + (hs[i00 + nx] * (1.0 - tx) + hs[i00 + nx + 1] * tx) * tz
        )

    floating = 0
    buried = 0
    max_abs_err = 0.0
    for bd in d["buildings"]:
        pts = bd.get("pts", [])
        if len(pts) < 3:
            continue
        y0 = float(bd.get("y0", 0.0))
        min_g = min(h_at(p[0], p[1]) for p in pts)
        diff = y0 - min_g
        if abs(diff) > max_abs_err:
            max_abs_err = abs(diff)
        if diff > 1.5:
            floating += 1
        elif diff < -2.0:
            buried += 1
    print(f"\n[3. GEOMETRIA 3D] {len(d['buildings'])} edificios vs terrain.bin:")
    print(f"                  Flotantes (>1.5m): {floating} | Enterrados (<-2.0m): {buried} | Max |y0 - min_terreno|: {max_abs_err:.3f} m")
    return 0


if __name__ == "__main__":
    sys.exit(main())
