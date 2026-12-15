#!/usr/bin/env python3
"""Paso 2: relieve real de las calles.  data/map_raw.json  ->  data/map.json + terrain.bin + splat.png
Uso:   python build_terrain.py                     (relieve PROVISIONAL, suave)
       python build_terrain.py --dem N01W078.hgt   (relieve REAL SRTM; acepta .hgt o .hgt.gz)
El archivo SRTM se baja gratis (sin cuenta) de:
  https://elevation-tiles-prod.s3.amazonaws.com/skadi/N01/N01W078.hgt.gz
"""
import sys, json, math, gzip, os, argparse
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import infill, heroes
from scipy import ndimage
from matplotlib.path import Path as MPath
from PIL import Image

LAT0, LON0 = 1.21361, -77.28111
KLAT = 110574.0
KLON = 111320.0 * math.cos(math.radians(LAT0))
CELL = 3.0
MARGIN = 140.0
PATHS = ("footway","pedestrian","path","steps","cycleway")
SIDEWALK = 1.35      # anden (m) a cada lado de la calzada
BLEND = 9.0          # talud entre la calle y la ladera natural (m)
rng = np.random.default_rng(7)

def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)

# ------------------------------------------------------------------ relieve base
def load_hgt(path):
    op = gzip.open if path.endswith(".gz") else open
    with op(path, "rb") as f:
        raw = f.read()
    n = int(math.isqrt(len(raw) // 2))
    a = np.frombuffer(raw, dtype=">i2").reshape(n, n).astype(np.float32)
    a[a < -1000] = np.nan
    return a

def dem_sample(a, name, lat, lon):
    # nombre tipo N01W078: esquina SW del tile
    la0 = int(name[1:3]) * (1 if name[0] == "N" else -1)
    lo0 = int(name[4:7]) * (1 if name[3] == "E" else -1)
    n = a.shape[0]
    r = (la0 + 1 - lat) * (n - 1)
    c = (lon - lo0) * (n - 1)
    return ndimage.map_coordinates(a, [r, c], order=1, mode="nearest")

def base_height(X, Z, dem):
    if dem:
        a = load_hgt(dem)
        if np.isnan(a).any():
            m = np.isnan(a); a[m] = np.nanmean(a)
        name = os.path.basename(dem)[:7]
        lat = LAT0 - Z / KLAT
        lon = LON0 + X / KLON
        h = dem_sample(a, name, lat, lon)
        h = ndimage.gaussian_filter(h, 12.0 / CELL)       # SRTM tiene ruido: suavizar ~12 m
        return h - float(np.median(h)), "SRTM"
    # PROVISIONAL: ladera que sube hacia el noreste + ondulacion suave (NO es el relieve real)
    cx, cz = np.mean(X), np.mean(Z)
    u = np.array([0.45, -0.89])
    along = (X - cx) * u[0] + (Z - cz) * u[1]
    n1 = ndimage.gaussian_filter(rng.standard_normal(X.shape), 45.0 / CELL)
    n1 = n1 / (n1.std() + 1e-9)
    h = 0.04 * along + 3.0 * n1
    return h - float(np.median(h)), "PROVISIONAL"

def bilinear(G, x0, z0, x, z):
    fx = (np.asarray(x) - x0) / CELL
    fz = (np.asarray(z) - z0) / CELL
    return ndimage.map_coordinates(G, [fz, fx], order=1, mode="nearest")

# ------------------------------------------------------------------ main
def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dem", default=None)
    args = ap.parse_args()
    here = os.path.dirname(os.path.abspath(__file__))
    dd = os.path.join(here, "..", "data")
    d = json.load(open(os.path.join(dd, "map_raw.json"), encoding="utf-8"))

    inf = infill.make_infill(d)
    walls, extra = heroes.make_heroes(d)
    d["walls"] = walls
    d["buildings"] = d["buildings"] + extra + inf
    print("casas de relleno:", len(inf))
    allp = [p for r in d["roads"] for p in r["pts"]] + [p for b in d["buildings"] for p in b["pts"]]
    P = np.array(allp)
    x0 = math.floor((P[:,0].min() - MARGIN) / CELL) * CELL
    z0 = math.floor((P[:,1].min() - MARGIN) / CELL) * CELL
    nx = int((P[:,0].max() + MARGIN - x0) / CELL) + 2
    nz = int((P[:,1].max() + MARGIN - z0) / CELL) + 2
    gx = x0 + np.arange(nx) * CELL
    gz = z0 + np.arange(nz) * CELL
    X, Z = np.meshgrid(gx, gz)             # shape (nz, nx)
    H0, src = base_height(X, Z, args.dem)
    print(f"rejilla {nx}x{nz} celdas de {CELL} m, relieve {src}: min {H0.min():.1f} max {H0.max():.1f} m")

    # ---------------- calles: densificar, unificar nodos, suavizar perfil
    key = lambda p: (round(p[0] * 20), round(p[1] * 20))
    node_id, node_xy, chains = {}, [], []
    for r in d["roads"]:
        pts = r["pts"]
        ch = []
        for i in range(len(pts) - 1):
            a, b = np.array(pts[i]), np.array(pts[i + 1])
            L = np.linalg.norm(b - a)
            k = max(1, int(math.ceil(L / 5.0)))
            for s in range(k):
                q = a + (b - a) * (s / k)
                kk = key(q)
                if kk not in node_id:
                    node_id[kk] = len(node_xy); node_xy.append(q)
                if not ch or ch[-1] != node_id[kk]: ch.append(node_id[kk])
        kk = key(pts[-1])
        if kk not in node_id:
            node_id[kk] = len(node_xy); node_xy.append(np.array(pts[-1]))
        if ch[-1] != node_id[kk]: ch.append(node_id[kk])
        chains.append(ch)
    NXY = np.array(node_xy)
    H0n = bilinear(H0, x0, z0, NXY[:,0], NXY[:,1])
    nb = [set() for _ in node_xy]
    for ch in chains:
        for a, b in zip(ch[:-1], ch[1:]):
            nb[a].add(b); nb[b].add(a)
    y = H0n.copy()
    deg = np.array([len(s) for s in nb])
    for it in range(80):
        ynew = y.copy()
        for i, s in enumerate(nb):
            if s:
                m = sum(y[j] for j in s) / len(s)
                ynew[i] = 0.55 * y[i] + 0.45 * m
        y = 0.97 * ynew + 0.03 * H0n
    print("calles: %d nodos, desnivel de calle max %.1f m" % (len(y), y.max() - y.min()))

    # ---------------- estampar corredores de calle sobre el terreno
    best_d = np.full((nz, nx), 1e9, np.float32)
    best_y = np.zeros((nz, nx), np.float32)
    best_cw = np.zeros((nz, nx), np.float32)
    best_hw = np.zeros((nz, nx), np.float32)
    for r, ch in zip(d["roads"], chains):
        hw = r["w"] * 0.5
        cw = hw + (0.7 if r["type"] in PATHS else SIDEWALK + 0.15)
        R = cw + BLEND
        for a, b in zip(ch[:-1], ch[1:]):
            pa, pb = NXY[a], NXY[b]
            lo = np.minimum(pa, pb) - R; hi = np.maximum(pa, pb) + R
            i0 = max(0, int((lo[0] - x0) / CELL)); i1 = min(nx - 1, int((hi[0] - x0) / CELL) + 1)
            j0 = max(0, int((lo[1] - z0) / CELL)); j1 = min(nz - 1, int((hi[1] - z0) / CELL) + 1)
            if i1 < i0 or j1 < j0: continue
            xs = gx[i0:i1 + 1][None, :]; zs = gz[j0:j1 + 1][:, None]
            ab = pb - pa; L2 = float(ab @ ab) + 1e-9
            t = np.clip(((xs - pa[0]) * ab[0] + (zs - pa[1]) * ab[1]) / L2, 0, 1)
            dx = xs - (pa[0] + t * ab[0]); dz = zs - (pa[1] + t * ab[1])
            dist = np.sqrt(dx * dx + dz * dz)
            sub = best_d[j0:j1 + 1, i0:i1 + 1]
            m = dist < sub
            if m.any():
                yy = y[a] + (y[b] - y[a]) * t
                sub[m] = dist[m]
                best_y[j0:j1 + 1, i0:i1 + 1][m] = yy[m]
                best_cw[j0:j1 + 1, i0:i1 + 1][m] = cw
                best_hw[j0:j1 + 1, i0:i1 + 1][m] = hw
    near = best_d < 1e8
    w = np.where(near, 1.0 - smoothstep(best_cw, best_cw + BLEND, best_d), 0.0)
    target = best_y - 0.06
    delta = np.where(near, (target - H0) * w, 0.0)
    corridor = near & (best_d <= best_cw + 0.6)
    ds = ndimage.gaussian_filter(delta, 1.3)
    delta = np.where(corridor, delta, ds)
    H = H0 + delta

    # ---------------- casas: piso por lote (escalonado en la ladera) y plataforma
    bld = d["buildings"]
    pad_val = np.full((nz, nx), np.nan, np.float32)
    foot = np.zeros((nz, nx), bool)
    seg_ab = []  # para distancia a calle: usar best_d
    for b in bld:
        poly = np.array(b["pts"])
        hv = bilinear(H, x0, z0, poly[:,0], poly[:,1])
        c = poly.mean(axis=0)
        ci = int(np.clip((c[0] - x0) / CELL, 0, nx - 1)); cj = int(np.clip((c[1] - z0) / CELL, 0, nz - 1))
        dr = float(best_d[cj, ci] - best_hw[cj, ci])
        if dr < 30.0:
            # vertice del contorno mas cercano a la calle = altura del frente
            dv = []
            for q in poly:
                qi = int(np.clip((q[0] - x0) / CELL, 0, nx - 1)); qj = int(np.clip((q[1] - z0) / CELL, 0, nz - 1))
                dv.append(best_d[qj, qi])
            fi = int(np.argmin(dv))
            qi = int(np.clip((poly[fi][0] - x0) / CELL, 0, nx - 1)); qj = int(np.clip((poly[fi][1] - z0) / CELL, 0, nz - 1))
            yref = float(best_y[qj, qi])
        else:
            yref = float(hv.mean())
        r = (b["id"] * 2654435761 % 1000) / 1000.0
        rise = 0.12 + (0.0 if r < 0.45 else 0.22 if r < 0.7 else 0.45 if r < 0.88 else 0.9)
        y0 = yref + rise
        y0 = float(np.clip(y0, hv.min() - 0.6, hv.max() + 1.2))
        b["y0"] = round(y0, 2)
        i0 = max(0, int((poly[:,0].min() - x0) / CELL) - 1); i1 = min(nx - 1, int((poly[:,0].max() - x0) / CELL) + 2)
        j0 = max(0, int((poly[:,1].min() - z0) / CELL) - 1); j1 = min(nz - 1, int((poly[:,1].max() - z0) / CELL) + 2)
        gxx, gzz = np.meshgrid(gx[i0:i1 + 1], gz[j0:j1 + 1])
        inside = MPath(poly).contains_points(np.c_[gxx.ravel(), gzz.ravel()], radius=-0.9).reshape(gxx.shape)
        inside &= ~(best_d[j0:j1 + 1, i0:i1 + 1] < best_cw[j0:j1 + 1, i0:i1 + 1] - 0.3)
        sl = (slice(j0, j1 + 1), slice(i0, i1 + 1))
        pad_val[sl][inside] = y0 - 0.05
        foot[sl] |= inside
    has = ~np.isnan(pad_val)
    dist_to_pad, (ij, ii) = ndimage.distance_transform_edt(~has, return_indices=True)
    nearest_val = pad_val[ij, ii]
    ring = (~has) & (dist_to_pad <= 2.0) & ~corridor
    wr = (1.0 - dist_to_pad / 3.0)
    H = np.where(has, pad_val, np.where(ring, H * (1 - wr) + nearest_val * wr, H))
    # ---------------- canchas, piscinas y laguitos: superficie plana
    def cells(poly):
        i0 = max(0, int((poly[:,0].min() - x0) / CELL) - 2); i1 = min(nx - 1, int((poly[:,0].max() - x0) / CELL) + 3)
        j0 = max(0, int((poly[:,1].min() - z0) / CELL) - 2); j1 = min(nz - 1, int((poly[:,1].max() - z0) / CELL) + 3)
        gxx, gzz = np.meshgrid(gx[i0:i1 + 1], gz[j0:j1 + 1])
        return (slice(j0, j1 + 1), slice(i0, i1 + 1)), np.c_[gxx.ravel(), gzz.ravel()], gxx.shape
    for p in d.get("places", []):
        if p["node"] or p["kind"] not in ("pitch", "pool", "water", "playground"): continue
        poly = np.array(p["pts"])
        sl, q, shp = cells(poly)
        ins = MPath(poly).contains_points(q).reshape(shp)
        if not ins.any(): continue
        level = float(np.median(H[sl][ins]))
        grow = ndimage.binary_dilation(ins, iterations=1) & ~(corridor[sl] | foot[sl])
        H[sl] = np.where(grow, level, H[sl])
        p["y"] = round(level, 2)
    # ---------------- rio: cauce excavado y nivel del agua
    for l in d.get("lines", []):
        if l["kind"] != "river": continue
        pts = []
        for a, b in zip(l["pts"][:-1], l["pts"][1:]):
            k = max(1, int(math.dist(a[:2], b[:2]) / 3.0))
            pts += [[a[0] + (b[0] - a[0]) * s / k, a[1] + (b[1] - a[1]) * s / k] for s in range(k)]
        pts.append(l["pts"][-1][:2])
        P2 = np.array(pts)
        bank = bilinear(H, x0, z0, P2[:,0], P2[:,1])
        bank = ndimage.uniform_filter1d(bank, 15, mode="nearest")
        for (x, z), yb in zip(P2, bank):
            i0 = max(0, int((x - 14 - x0) / CELL)); i1 = min(nx - 1, int((x + 14 - x0) / CELL) + 1)
            j0 = max(0, int((z - 14 - z0) / CELL)); j1 = min(nz - 1, int((z + 14 - z0) / CELL) + 1)
            sl = (slice(j0, j1 + 1), slice(i0, i1 + 1))
            dist = np.hypot(gx[i0:i1 + 1][None, :] - x, gz[j0:j1 + 1][:, None] - z)
            prof = (yb - 3.0) + smoothstep(5.0, 11.0, dist) * 3.0
            H[sl] = np.where((dist < 11.0) & ~corridor[sl] & ~foot[sl], np.minimum(H[sl], prof), H[sl])
        l["pts"] = [[round(float(x), 2), round(float(z), 2), round(float(yb - 2.1), 2)] for (x, z), yb in zip(P2, bank)]
    H = H.astype(np.float32)

    # ---------------- mapa de superficies (R pasto, G tierra, B concreto)
    noise = ndimage.gaussian_filter(rng.standard_normal((nz, nx)), 2.0)
    noise = (noise - noise.mean()) / (noise.std() + 1e-9)
    n2 = ndimage.gaussian_filter(rng.standard_normal((nz, nx)), 0.8)
    n2 = (n2 - n2.mean()) / (n2.std() + 1e-9)
    grass = np.clip(0.72 + 0.22 * noise, 0.05, 1.0)
    dirt = 1.0 - grass
    conc = np.zeros((nz, nx), np.float32)
    gy, gxg = np.gradient(H, CELL)
    slope = np.hypot(gx_ := gxg, gy)
    steep = smoothstep(0.22, 0.6, slope)
    dirt = np.maximum(dirt, steep * 0.9); grass = np.minimum(grass, 1 - steep * 0.7)
    verge = near & (best_d > best_cw) & (best_d < best_cw + 4.5)
    grass = np.where(verge, np.clip(0.8 + 0.2 * n2, 0, 1), grass)
    dirt = np.where(verge, 1 - grass, dirt)
    conc = np.where(near & (best_d <= best_cw + 0.6), 1.0, conc)
    ringc = ndimage.distance_transform_edt(~foot)
    patio = (~foot) & (ringc < 2.2) & ~corridor
    conc = np.where(foot, 1.0, np.where(patio, np.clip(0.6 - ringc * 0.2, 0, 1), conc))
    for a in d["areas"]:
        poly = np.array(a["pts"])
        i0 = max(0, int((poly[:,0].min() - x0) / CELL) - 1); i1 = min(nx - 1, int((poly[:,0].max() - x0) / CELL) + 2)
        j0 = max(0, int((poly[:,1].min() - z0) / CELL) - 1); j1 = min(nz - 1, int((poly[:,1].max() - z0) / CELL) + 2)
        gxx, gzz = np.meshgrid(gx[i0:i1 + 1], gz[j0:j1 + 1])
        ins = MPath(poly).contains_points(np.c_[gxx.ravel(), gzz.ravel()]).reshape(gxx.shape)
        sl = (slice(j0, j1 + 1), slice(i0, i1 + 1))
        if a["kind"] == "park":
            grass[sl][ins] = 1.0; dirt[sl][ins] = 0.0; conc[sl][ins] = np.where(corridor[sl][ins], conc[sl][ins], 0)
        elif a["kind"] == "cemetery":
            grass[sl][ins] = 0.85; dirt[sl][ins] = 0.15; conc[sl][ins] = np.where(corridor[sl][ins], conc[sl][ins], 0)
        elif a["kind"] in ("school", "hospital", "prison"):
            conc[sl][ins] = np.maximum(conc[sl][ins], 0.75)
        elif a["kind"] == "pitch":
            conc[sl][ins] = 0.85; grass[sl][ins] = 0.1; dirt[sl][ins] = 0.05
        elif a["kind"] == "parking":
            conc[sl][ins] = 1.0
    tot = grass * (1 - conc) + dirt * (1 - conc) + conc + 1e-6
    sp = np.stack([grass * (1 - conc), dirt * (1 - conc), conc], axis=-1) / tot[..., None]
    img = Image.fromarray((np.clip(sp, 0, 1) * 255).astype(np.uint8), "RGB")
    img.save(os.path.join(dd, "splat.png"))

    # ---------------- guardar
    with open(os.path.join(dd, "terrain.bin"), "wb") as f:
        f.write(b"TRN1")
        f.write(np.array([nx, nz], np.int32).tobytes())
        f.write(np.array([CELL, x0, z0], np.float32).tobytes())
        f.write(H.astype(np.float32).tobytes())
    ymap = {}
    for r, ch in zip(d["roads"], chains):
        r["pts"] = [[round(float(NXY[i][0]), 2), round(float(NXY[i][1]), 2), round(float(y[i]), 2)] for i in ch]
    d["terrain"] = {"x0": x0, "z0": z0, "nx": nx, "nz": nz, "cell": CELL, "source": src}
    json.dump(d, open(os.path.join(dd, "map.json"), "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
    # imagen de control (sombreado)
    ls = ndimage.sobel(H, axis=1) * 0.5 + ndimage.sobel(H, axis=0) * 0.5
    sh = np.clip(128 + ls * 6, 0, 255).astype(np.uint8)
    Image.fromarray(sh).save("/tmp/hillshade.png")
    print("OK -> map.json, terrain.bin, splat.png   (altura min %.1f max %.1f)" % (H.min(), H.max()))

if __name__ == "__main__":
    main()
