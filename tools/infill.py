"""Rellena con casas los frentes de calle donde OSM no tiene edificios (zonas urbanas ya construidas).
No toca ni mueve ningun edificio real de OSM. Las casas generadas llevan "infill": true."""
import math
import numpy as np
from scipy.spatial import cKDTree
from matplotlib.path import Path as MPath

CURB_W, SW = 0.12, 1.35
FORCE = ("Calle 30", "Carrera 28A", "Calle 31", "Calle 32")
ROAD_OK = ("residential", "service", "tertiary", "unclassified")
PATHS = ("footway", "pedestrian", "path", "steps", "cycleway")

def make_infill(d, seed=11, vacancy=0.12):
    rng = np.random.default_rng(seed)
    roads = d["roads"]
    # --- muestras de todas las calles (para distancia al borde)
    rs, rh = [], []
    for r in roads:
        if r["type"] in PATHS: continue
        pts = np.array([p[:2] for p in r["pts"]])
        for a, b in zip(pts[:-1], pts[1:]):
            L = np.linalg.norm(b - a)
            k = max(1, int(L / 1.0))
            for s in range(k + 1):
                rs.append(a + (b - a) * (s / k)); rh.append(r["w"] * 0.5)
    rs = np.array(rs); rh = np.array(rh)
    rtree = cKDTree(rs)
    # --- edificios existentes
    bpaths, bcent, bbox = [], [], []
    for b in d["buildings"]:
        p = np.array(b["pts"]); bpaths.append(MPath(p)); bcent.append(p.mean(axis=0))
        bbox.append((p[:, 0].min(), p[:, 1].min(), p[:, 0].max(), p[:, 1].max()))
    bcent = np.array(bcent); btree = cKDTree(bcent); bbox = np.array(bbox)
    # --- zonas no edificables
    apaths = [MPath(np.array(a["pts"])) for a in d["areas"] if a["kind"] in ("park", "pitch", "parking", "cemetery", "school", "hospital", "prison", "water")]
    # franja libre a lado y lado del rio
    river = [p for l in d.get("lines", []) if l["kind"] == "river" for a, b in zip(l["pts"][:-1], l["pts"][1:])
             for p in np.linspace(a, b, max(2, int(math.dist(a, b) / 3.0)))]
    wtree = cKDTree(river) if river else None
    # --- uniones
    deg = {}
    for r in roads:
        if r["type"] in PATHS: continue
        ps = r["pts"]
        for i, p in enumerate(ps):
            k = (round(p[0] * 20), round(p[1] * 20))
            s = deg.setdefault(k, set())
            if i > 0: s.add((round(ps[i-1][0] * 20), round(ps[i-1][1] * 20)))
            if i < len(ps) - 1: s.add((round(ps[i+1][0] * 20), round(ps[i+1][1] * 20)))
    jpts = np.array([[k[0] / 20.0, k[1] / 20.0] for k, s in deg.items() if len(s) >= 3]) if deg else np.zeros((0, 2))
    jtree = cKDTree(jpts) if len(jpts) else None
    # --- indice espacial de edificios
    def near_buildings(box, m=1.0):
        x0, y0, x1, y1 = box
        idx = np.where((bbox[:, 2] > x0 - m) & (bbox[:, 0] < x1 + m) & (bbox[:, 3] > y0 - m) & (bbox[:, 1] < y1 + m))[0]
        return idx
    placed, placed_boxes = [], []
    def sample_pts(poly):
        pts = [poly[i] for i in range(4)]
        for i in range(4):
            a, b = poly[i], poly[(i + 1) % 4]
            for t in (0.25, 0.5, 0.75): pts.append(a + (b - a) * t)
        pts.append(poly.mean(axis=0))
        return np.array(pts)
    out = []
    nid = 9_000_000
    for r in roads:
        if r["type"] not in ROAD_OK: continue
        pts = np.array([p[:2] for p in r["pts"]])
        hw = r["w"] * 0.5
        cum = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]
        total = cum[-1]
        if total < 12: continue
        for side in (1, -1):
            s = 4.0
            setback = 0.3; run = 0
            while s < total - 4.0:
                if run <= 0:
                    setback = float(rng.choice([0.3, 0.3, 0.3, 0.3, 1.2, 2.8])); run = int(rng.integers(3, 8))
                w = float(rng.uniform(5.2, 7.4)); dep = float(rng.uniform(8.5, 13.0))
                s0, s1 = s, s + w
                if s1 > total - 3.0: break
                s += w; run -= 1
                if rng.random() < 0.10: s += float(rng.uniform(2.5, 4.0))     # pasaje
                # posicion y direccion en el centro del lote
                sm = (s0 + s1) / 2
                i = int(np.searchsorted(cum, sm)) - 1; i = max(0, min(i, len(pts) - 2))
                t = (sm - cum[i]) / max(cum[i+1] - cum[i], 1e-6)
                p = pts[i] + (pts[i+1] - pts[i]) * t
                dv = pts[i+1] - pts[i]; dv /= np.linalg.norm(dv) + 1e-9
                nv = np.array([-dv[1], dv[0]]) * side
                off0 = hw + CURB_W + SW + setback
                c0 = p + nv * off0
                rect = np.array([c0 - dv * w / 2, c0 + dv * w / 2,
                                 c0 + dv * w / 2 + nv * dep, c0 - dv * w / 2 + nv * dep])
                if rng.random() < vacancy: continue
                sp = sample_pts(rect)
                ctr = rect.mean(axis=0)
                # cerca de union
                if jtree is not None and jtree.query(ctr)[0] < 11.0: continue
                # no sobre otras calles
                dd, ii = rtree.query(sp, k=1)
                if np.any(dd - rh[ii] - (CURB_W + SW) < 0.15):
                    # permitir que la propia calle (borde del anden) quede a >= setback
                    continue
                # zona urbana: suficientes casas cerca
                if r["name"] not in FORCE and len(btree.query_ball_point(ctr, 70.0)) < 2: continue
                # no en parques / canchas
                if any(ap.contains_point(ctr) for ap in apaths): continue
                if wtree is not None and wtree.query(ctr)[0] < 17.0: continue
                # no sobre edificios existentes ni ya generados
                box = (rect[:, 0].min(), rect[:, 1].min(), rect[:, 0].max(), rect[:, 1].max())
                bad = False
                rp = MPath(rect)
                for bi in near_buildings(box, 0.8):
                    if np.any(bpaths[bi].contains_points(sp, radius=0.0)) or np.any(rp.contains_points(np.array(d["buildings"][bi]["pts"]))):
                        bad = True; break
                    ex = sample_pts(np.array(d["buildings"][bi]["pts"][:4])) if len(d["buildings"][bi]["pts"]) >= 4 else None
                    if ex is not None and np.min(np.linalg.norm(ex[:, None] - sp[None], axis=2)) < 0.9:
                        bad = True; break
                if bad: continue
                for (qb, qp) in placed_boxes:
                    if box[0] < qb[2] + 0.2 and box[2] > qb[0] - 0.2 and box[1] < qb[3] + 0.2 and box[3] > qb[1] - 0.2:
                        if np.any(qp.contains_points(sp)) or np.any(rp.contains_points(sample_pts(np.array(qp.vertices[:4])))):
                            bad = True; break
                if bad: continue
                placed_boxes.append((box, rp))
                nid += 1
                out.append({"h": 0.0, "name": "", "btype": "house", "pts": [[round(float(q[0]), 2), round(float(q[1]), 2)] for q in rect],
                            "id": nid, "barrio": "", "infill": True, "setback": setback})
    return out
