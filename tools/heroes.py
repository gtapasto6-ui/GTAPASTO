"""Piezas especiales tomadas de las fotos de Street View (OSM no las trae)."""
import math
import numpy as np

CURB_W, SW = 0.12, 1.35

def _chain(d, name):
    return [r for r in d["roads"] if r["name"] == name]

def _offset_line(pts, hw, off, s0, s1):
    pts = np.array([p[:2] for p in pts]); cum = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]
    out = []
    s = s0
    while s <= min(s1, cum[-1]):
        i = int(np.searchsorted(cum, s)) - 1; i = max(0, min(i, len(pts) - 2))
        t = (s - cum[i]) / max(cum[i+1] - cum[i], 1e-6)
        p = pts[i] + (pts[i+1] - pts[i]) * t
        dv = pts[i+1] - pts[i]; dv /= np.linalg.norm(dv)
        n = np.array([-dv[1], dv[0]])
        out.append((p, dv, n))
        s += 3.0
    return out

def make_heroes(d):
    walls, extra = [], []
    rs = _chain(d, "Carrera 28A")
    if not rs: return walls, extra
    pts = rs[0]["pts"]; hw = rs[0]["w"] * 0.5
    line = _offset_line(pts, hw, 0, 0, 1e9)
    # lado con menos casas
    cents = np.array([np.mean(b["pts"], axis=0) for b in d["buildings"]])
    def count(side):
        n = 0
        for p, dv, nv in line:
            c = p + nv * side * (hw + 12)
            n += int(np.sum(np.linalg.norm(cents - c, axis=1) < 14))
        return n
    side = 1 if count(1) <= count(-1) else -1
    off = hw + CURB_W + SW + 0.7
    s_end = (len(line) - 1) * 3.0
    wall_pts, gate_pts = [], []
    for k, (p, dv, nv) in enumerate(line):
        q = p + nv * side * off
        (gate_pts if 9.0 <= k * 3.0 <= 18.0 else wall_pts).append([round(float(q[0]), 2), round(float(q[1]), 2)])
    # muro blanco con zocalo azul en tramos (antes y despues del porton)
    seg1 = [[round(float((p + nv * side * off)[0]), 2), round(float((p + nv * side * off)[1]), 2)] for k, (p, dv, nv) in enumerate(line) if k * 3.0 <= 9.0]
    seg2 = [[round(float((p + nv * side * off)[0]), 2), round(float((p + nv * side * off)[1]), 2)] for k, (p, dv, nv) in enumerate(line) if k * 3.0 >= 18.0]
    gate = [[round(float((p + nv * side * off)[0]), 2), round(float((p + nv * side * off)[1]), 2)] for k, (p, dv, nv) in enumerate(line) if 9.0 <= k * 3.0 <= 18.0]
    if len(seg1) >= 2: walls.append({"pts": seg1, "h": 3.0, "tex": "wall_whiteblue", "tint": [1, 1, 1]})
    if len(seg2) >= 2: walls.append({"pts": seg2, "h": 3.0, "tex": "wall_whiteblue", "tint": [1, 1, 1]})
    if len(gate) >= 2: walls.append({"pts": gate, "h": 3.0, "tex": "corrugated", "tint": [0.25, 0.42, 0.85]})
    # galpon detras del muro
    base = np.array([p for p, dv, nv in line])
    c0 = line[len(line) // 2]
    p, dv, nv = c0
    cc = p + nv * side * (off + 9.0)
    w, dep = 24.0, 12.0
    rect = [cc - dv * w / 2 - nv * side * dep / 2, cc + dv * w / 2 - nv * side * dep / 2,
            cc + dv * w / 2 + nv * side * dep / 2, cc - dv * w / 2 + nv * side * dep / 2]
    extra.append({"h": 5.5, "name": "", "btype": "warehouse", "id": 9_900_001, "barrio": "Nueva Aranda", "infill": True, "hero": True,
                  "pts": [[round(float(q[0]), 2), round(float(q[1]), 2)] for q in rect]})
    return walls, extra
