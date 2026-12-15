#!/usr/bin/env python3
"""Convierte los modelos pesados de policia y transito en peatones livianos y con esqueleto.

Uso:  python3 tools/make_uniformed.py policia_con_textura.glb transito.glb
Salida: models/peatones/ped_policia.glb y ped_transito.glb (pocos poligonos, textura 1024,
esqueleto y caminata copiados de ped_p6 y ajustados a cada cuerpo).
Necesita: numpy, pillow, scipy, opencv, fast-simplification.
"""
import io, json, os, struct, sys
import numpy as np
import cv2, fast_simplification
from PIL import Image, ImageDraw, ImageFont
from scipy.sparse import coo_matrix, csr_matrix
from scipy.sparse.csgraph import breadth_first_order, connected_components, maximum_flow
from scipy.spatial import cKDTree

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "models", "peatones")
DONOR = os.path.join(ROOT, "ped_p6.glb")
HEIGHT, TRIS, TEX = 1.77, 11000, 1024


def read_glb(path):
    with open(path, "rb") as f:
        data = f.read()
    n = struct.unpack_from("<I", data, 12)[0]
    return json.loads(data[20:20 + n]), data[28 + n:]


def accessor(j, blob, i):
    a = j["accessors"][i]
    v = j["bufferViews"][a["bufferView"]]
    dt = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8}[a["componentType"]]
    k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
    start = v.get("byteOffset", 0) + a.get("byteOffset", 0)
    size = dt().itemsize * k
    stride = v.get("byteStride") or size
    if stride == size:
        return np.frombuffer(blob, dt, a["count"] * k, start).reshape(-1, k)
    raw = np.frombuffer(blob, np.uint8)
    idx = start + np.arange(a["count"])[:, None] * stride + np.arange(size)
    return raw[idx].copy().view(dt).reshape(-1, k)


def smooth01(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3 - 2 * x)


# ------------------------------------------------------------------ malla y color
def load_model(path, kind):
    """Devuelve vertices soldados (de pie, mirando a +Z, altura 1), triangulos y datos de textura."""
    j, blob = read_glb(path)
    pr = j["meshes"][0]["primitives"][0]
    P = accessor(j, blob, pr["attributes"]["POSITION"]).astype(np.float64)
    I = accessor(j, blob, pr["indices"]).ravel().astype(np.int64)
    if kind == "policia":
        P = np.stack([-P[:, 2], P[:, 1], P[:, 0]], 1)        # mira a +X -> +Z
    else:
        P = np.stack([P[:, 0], -P[:, 2], P[:, 1]], 1)        # Z arriba -> Y arriba
    P -= [0, P[:, 1].min(), 0]
    P /= P[:, 1].max()
    uv = tex = None
    mat = j["materials"][0]["pbrMetallicRoughness"]
    if "baseColorTexture" in mat:
        uv = accessor(j, blob, pr["attributes"]["TEXCOORD_0"])
        img = j["images"][j["textures"][mat["baseColorTexture"]["index"]]["source"]]
        v = j["bufferViews"][img["bufferView"]]
        s = v.get("byteOffset", 0)
        tex = np.array(Image.open(io.BytesIO(blob[s:s + v["byteLength"]])).convert("RGB"))
    V, inv = np.unique(P.astype(np.float32), axis=0, return_inverse=True)
    return V.astype(np.float64), inv.ravel()[I].reshape(-1, 3), P, I.reshape(-1, 3), uv, tex


def _pixels(t):
    """Celdas cuyo centro cae dentro del triangulo 2D."""
    lo, hi = np.floor(t.min(0)).astype(int), np.ceil(t.max(0)).astype(int)
    xs, ys = np.meshgrid(np.arange(lo[0], hi[0]) + 0.5, np.arange(lo[1], hi[1]) + 0.5)
    (ax, ay), (bx, by), (cx, cy) = t
    d = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay)
    if abs(d) < 1e-9 or xs.size == 0:
        return set()
    u = ((xs - ax) * (cy - ay) - (cx - ax) * (ys - ay)) / d
    v = ((bx - ax) * (ys - ay) - (xs - ax) * (by - ay)) / d
    m = (u > 0.02) & (v > 0.02) & (u + v < 0.98)
    return set(zip(xs[m].astype(int).tolist(), ys[m].astype(int).tolist()))


def unwrap(V, F, pad=2):
    """Desenvuelve proyectando cada trozo sobre el eje al que mas mira y empaca los trozos en filas."""
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    edges = {}
    for f, t in enumerate(F.tolist()):
        for k in range(3):
            edges.setdefault((min(t[k], t[k - 1]), max(t[k], t[k - 1])), []).append(f)
    pairs = np.array([(a, b) for fs in edges.values() for a in fs for b in fs if a != b])
    n = fn.copy()
    for _ in range(4):                                      # suaviza para que salgan menos trozos
        acc = n.copy()
        np.add.at(acc, pairs[:, 0], n[pairs[:, 1]])
        n = acc / 2
    axis = np.abs(n).argmax(1)
    label = axis * 2 + (n[np.arange(len(F)), axis] < 0)
    same = pairs[label[pairs[:, 0]] == label[pairs[:, 1]]]
    # trozos sin solapes: una cara que caeria encima de otra ya puesta pasa a un trozo nuevo
    vmap, F2, charts, base = [], np.zeros_like(F), [], 0
    pending = np.ones(len(F), bool)
    while pending.any():
        same = pairs[pending[pairs[:, 0]] & pending[pairs[:, 1]] & (label[pairs[:, 0]] == label[pairs[:, 1]])]
        g = coo_matrix((np.ones(len(same)), (same[:, 0], same[:, 1])), (len(F), len(F)))
        _, comp = connected_components(g, directed=False)
        groups = {}
        for f in np.where(pending)[0]:
            groups.setdefault(comp[f], []).append(f)
        for faces in groups.values():
            ax = label[faces[0]] // 2
            flat = [k for k in range(3) if k != ax]
            used, ok = set(), []
            for f in faces:
                px = _pixels(V[F[f]][:, flat] * 700)
                if len(px & used) <= len(px) * 0.03:
                    used |= px
                    ok.append(f)
            faces = np.array(ok)
            pending[faces] = False
            ids, local = np.unique(F[faces], return_inverse=True)
            q = V[ids][:, flat]
            q = q - q.min(0)
            if q[:, 1].max() > q[:, 0].max():
                q = q[:, ::-1]
            if V[ids, 1].mean() > 0.70:
                q = q * 1.5                                  # mas detalle en cara, gorra y pecho
            F2[faces] = local.reshape(-1, 3) + base
            vmap.append(ids)
            charts.append(q)
            base += len(ids)
    count = len(charts)
    sizes = np.array([q.max(0) for q in charts])
    order = np.argsort(-sizes[:, 1])

    def pack(scale):
        off = np.zeros((count, 2))
        x = y = row = 0.0
        for c in order:
            w, h = sizes[c] * scale + 2 * pad + 1
            if x + w > TEX:
                x, y, row = 0.0, y + row, 0.0
            if w > TEX or y + h > TEX:
                return None
            off[c] = (x + pad, y + pad)
            x, row = x + w, max(row, h)
        return off

    lo, hi = 10.0, 20000.0
    for _ in range(30):
        mid = (lo + hi) / 2
        lo, hi = (mid, hi) if pack(mid) is not None else (lo, mid)
    off = pack(lo)
    uv = np.concatenate([(charts[c] * lo + off[c]) / TEX for c in range(count)])
    return np.concatenate(vmap), F2, uv


def bake(V, F, N_low, source, arm_face):
    """Desenvuelve la malla liviana y hornea el color de la original en una textura de TEX px."""
    vmap, F2, uv = unwrap(V, F)
    pos = np.zeros((TEX, TEX, 3))
    mask = np.zeros((TEX, TEX), bool)
    on_arm = np.zeros((TEX, TEX), bool)
    inner = np.zeros((TEX, TEX), bool)
    pix = uv * TEX - 0.5
    for fi, tri in enumerate(F2):
        p = pix[tri]
        lo = np.maximum(np.floor(p.min(0) - 1).astype(int), 0)
        hi = np.minimum(np.ceil(p.max(0) + 1).astype(int), TEX - 1)
        if np.any(hi < lo):
            continue
        xs, ys = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
        T = np.array([p[1] - p[0], p[2] - p[0]]).T
        if abs(np.linalg.det(T)) < 1e-9:
            continue
        b = np.linalg.solve(T, np.stack([xs.ravel() - p[0, 0], ys.ravel() - p[0, 1]])).T
        w = np.column_stack([1 - b.sum(1), b])
        core = w.min(1) >= 0
        ok = core | ((w.min(1) > -0.08) & ~inner[ys.ravel(), xs.ravel()])
        inner[ys.ravel()[core], xs.ravel()[core]] = True
        pos[ys.ravel()[ok], xs.ravel()[ok]] = w[ok] @ V[vmap[tri]]
        mask[ys.ravel()[ok], xs.ravel()[ok]] = True
        on_arm[ys.ravel()[ok], xs.ravel()[ok]] = arm_face[fi]
    img = np.zeros((TEX, TEX, 3), np.uint8)
    img[mask] = np.clip(source(pos[mask], on_arm[mask]), 0, 255)
    empty = (~mask).astype(np.uint8)
    img = cv2.inpaint(img, empty, 4, cv2.INPAINT_TELEA)
    return vmap.astype(np.int64), F2, uv, img


# ------------------------------------------------------------------ esqueleto
def quat_mat(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


ARM_X = [0.40, 0.45, 0.50, 0.54, 0.575, 0.61, 0.65, 0.70, 0.775, 0.83]     # altura
ARM_B = [0.118, 0.120, 0.124, 0.128, 0.126, 0.112, 0.102, 0.103, 0.101, 0.106]  # borde del torso


def arm_weight(V):
    h, ax = V[:, 1], np.abs(V[:, 0])
    b = np.interp(h, ARM_X, ARM_B)
    soft = 0.002 + 0.016 * smooth01((h - 0.73) / 0.06)
    w = smooth01((ax - b + soft) / (2 * soft))
    return w * ((h > 0.42) & (h < 0.845))


def arm_labels(V, F):
    """Separa brazos y torso con un corte minimo sobre la malla (corta por donde estan pegados)."""
    h, ax = V[:, 1], np.abs(V[:, 0])
    b = np.interp(h, ARM_X, ARM_B)
    band = (h > 0.43) & (h < 0.76)
    sure_arm = band & (ax > b + 0.010)
    sure_body = (ax < b - 0.022) | (h < 0.42) | (h > 0.845)
    e = np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), axis=1)
    e = np.unique(e, axis=0)
    length = np.linalg.norm(V[e[:, 0]] - V[e[:, 1]], axis=1)
    cap = np.maximum(length / length.mean() * 100, 1).astype(np.int32)
    n = len(V)
    src, dst = n, n + 1
    a, t = np.where(sure_arm)[0], np.where(sure_body)[0]
    rows = np.concatenate([e[:, 0], e[:, 1], np.full(len(a), src), t])
    cols = np.concatenate([e[:, 1], e[:, 0], a, np.full(len(t), dst)])
    vals = np.concatenate([cap, cap, np.full(len(a) + len(t), 10 ** 7, np.int32)])
    G = csr_matrix((vals, (rows, cols)), (n + 2, n + 2), dtype=np.int32)
    res = G - maximum_flow(G, src, dst).flow
    res.data = (res.data > 0).astype(np.int8)
    res.eliminate_zeros()
    lab = np.zeros(n + 2)
    lab[breadth_first_order(res, src, return_predecessors=False)] = 1
    return lab[:n]


def joint_positions(V, kind):
    """Articulaciones (unidades de altura=1) ajustadas al cuerpo, en la pose original."""
    def zmid(x, h, dx=0.035):
        m = (np.abs(V[:, 1] - h) < 0.012) & (np.abs(V[:, 0] - x) < dx)
        return float((V[m, 2].min() + V[m, 2].max()) / 2) if m.any() else 0.0

    J = {}
    zt = zmid(0, 0.70, 0.05)
    for n, h in (("Hips", 0.545), ("Spine", 0.60), ("Spine1", 0.665), ("Spine2", 0.74), ("Neck", 0.84)):
        J[n] = (0, h, zt - 0.005)
    J["Head"] = (0, 0.875, zt)
    J["HeadTop_End"] = (0, 1.0, zt + 0.02)
    for side, s in (("Left", 1), ("Right", -1)):
        J[side + "Shoulder"] = (s * 0.035, 0.815, zt - 0.005)
        J[side + "Arm"] = (s * 0.108, 0.800, zt - 0.005)
        J[side + "ForeArm"] = (s * 0.140, 0.655, zt - 0.010)
        J[side + "Hand"] = (s * 0.149, 0.515, zt + 0.010)
        J[side + "UpLeg"] = (s * 0.052, 0.520, zmid(s * 0.06, 0.43))
        J[side + "Leg"] = (s * 0.064, 0.290, zmid(s * 0.065, 0.29))
        zf = zmid(s * 0.075, 0.075)
        J[side + "Foot"] = (s * 0.075, 0.055, zf - 0.008)
        J[side + "ToeBase"] = (s * 0.079, 0.016, zf + 0.045)
        J[side + "Toe_End"] = (s * 0.082, 0.012, zf + 0.080)
    return {k: np.array(v, float) for k, v in J.items()}


def skin(V, F, J, kind, hard=None):
    """Pesos por hueso (diccionario nombre -> columna)."""
    names = list(J.keys())
    W = np.zeros((len(V), len(names)))
    col = {n: i for i, n in enumerate(names)}
    x, h, z = V[:, 0], V[:, 1], V[:, 2]

    def chain(mask_w, value, bones, cuts, blend):
        acc = np.ones(len(V))
        for i, b in enumerate(bones):
            up = smooth01((value - cuts[i] + blend) / (2 * blend)) if i < len(cuts) else np.zeros(len(V))
            W[:, col[b]] += mask_w * acc * (1 - up)
            acc = acc * up

    if hard is None:
        arm = np.zeros(len(V))
    else:                                                   # corte neto; solo el hombro se funde suave
        t = smooth01((h - 0.74) / 0.04)
        arm = hard * (1 - t) + arm_weight(V) * t
    # pierna: peso total segun altura (la union con la cadera se mezcla suave)
    leg = smooth01((0.545 - h) / 0.085)
    center = smooth01(np.abs(x) / 0.022)
    leg = np.where(h > 0.43, leg * (0.35 + 0.65 * center), leg)
    if kind == "policia":                                   # manos, fundas y correa van con la cadera
        leg = np.where((h > 0.47) & ((z < -0.065) | (np.abs(x) > 0.11)), leg * smooth01((0.50 - h) / 0.03), leg)
    leg *= 1 - arm
    torso = (1 - arm - leg).clip(0, 1)
    chain(torso, h, ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head"],
          [0.585, 0.645, 0.715, 0.838, 0.866], 0.022)
    left = smooth01((x + 0.012) / 0.024)
    for side, sw in (("Left", left), ("Right", 1 - left)):
        chain(leg * sw, -h, [side + "UpLeg", side + "Leg", side + "Foot"], [-0.29, -0.062], 0.028)
        am = arm * (x > 0 if side == "Left" else x <= 0)
        chain(am, -h, [side + "Arm", side + "ForeArm", side + "Hand"], [-0.655, -0.515], 0.022)
    # suaviza pesos (menos los brazos separados del torso)
    a = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]])
    a = np.concatenate([a, a[:, ::-1]])
    for _ in range(3):
        S = np.zeros_like(W)
        c = np.zeros(len(V))
        np.add.at(S, a[:, 0], W[a[:, 1]])
        np.add.at(c, a[:, 0], 1)
        W = np.where(c[:, None] > 0, 0.5 * W + 0.5 * S / np.maximum(c, 1)[:, None], W)
    return names, W / W.sum(1)[:, None]


def to_t_pose(V, J, names, W):
    """El transito viene con los brazos abajo: se llevan a la pose T que usan las animaciones."""
    out = V.copy()
    newJ = dict(J)
    for side, s in (("Left", 1.0), ("Right", -1.0)):
        pivot = J[side + "Arm"]
        d = J[side + "Hand"] - pivot
        d = d / np.linalg.norm(d)
        t = np.array([s, 0.0, 0.0])
        v = np.cross(d, t)
        K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
        R = np.eye(3) + K + K @ K / (1 + d @ t)
        w = W[:, [names.index(side + b) for b in ("Arm", "ForeArm", "Hand")]].sum(1)
        out += w[:, None] * (((V - pivot) @ R.T + pivot) - V)
        for b in ("ForeArm", "Hand"):
            newJ[side + b] = R @ (J[side + b] - pivot) + pivot
    return out, newJ


# ------------------------------------------------------------------ escritura del .glb
class Writer:
    def __init__(self):
        self.blob, self.views, self.acc = bytearray(), [], []

    def view(self, data, target=None):
        while len(self.blob) % 4:
            self.blob.append(0)
        v = {"buffer": 0, "byteOffset": len(self.blob), "byteLength": len(data)}
        if target:
            v["target"] = target
        self.blob += data
        self.views.append(v)
        return len(self.views) - 1

    def add(self, arr, ctype, typ, target=None, minmax=False):
        a = {"bufferView": self.view(arr.tobytes(), target), "componentType": ctype, "count": len(arr), "type": typ}
        if minmax:
            a["min"] = np.atleast_1d(arr.min(0)).tolist()
            a["max"] = np.atleast_1d(arr.max(0)).tolist()
        self.acc.append(a)
        return len(self.acc) - 1


def write_ped(path, name, V, F, N, uv, img, names, W, J):
    dj, dblob = read_glb(DONOR)
    nodes = dj["nodes"]
    bone = {i: n["name"].split(":")[-1].split("_", 1)[1] for i, n in enumerate(nodes)
            if n.get("name", "").startswith("mixamorig")}
    order = sorted(bone)                                    # Hips primero
    new_index = {old: i + 1 for i, old in enumerate(order)}
    parent = {c: i for i, n in enumerate(nodes) for c in n.get("children", [])}

    rot, pos, newpos, out_nodes = {}, {}, {}, [{"name": name, "children": []}]
    for i in order:                                         # los padres vienen antes que los hijos
        n, b, p = nodes[i], bone[i], parent[i]
        R = quat_mat(n.get("rotation", [0, 0, 0, 1]))
        t = np.array(n.get("translation", [0, 0, 0]), float)
        Rp, pp, npp = (rot[p], pos[p], newpos[p]) if p in bone else (np.eye(3), np.zeros(3), np.zeros(3))
        rot[i] = Rp @ R
        pos[i] = pp + Rp @ t
        newpos[i] = J[b] * HEIGHT if b in J else npp + (pos[i] - pp)
        nt = Rp.T @ (newpos[i] - npp)
        node = {"name": n["name"], "translation": nt.tolist()}
        if "rotation" in n:
            node["rotation"] = n["rotation"]
        kids = [new_index[c] for c in n.get("children", []) if c in bone]
        if kids:
            node["children"] = kids
        out_nodes.append(node)
        if p not in bone:
            out_nodes[0]["children"].append(new_index[i])

    w = Writer()
    ibm = []
    for i in order:
        M = np.eye(4)
        M[:3, :3] = rot[i].T
        M[:3, 3] = -rot[i].T @ newpos[i]
        ibm.append(M.T.ravel())
    ibm = w.add(np.array(ibm, np.float32), 5126, "MAT4")

    cols = {names.index(bone[i]): k for k, i in enumerate(order) if bone[i] in names}
    top = np.argsort(-W, 1)[:, :4]
    wt = np.take_along_axis(W, top, 1)
    wt /= wt.sum(1)[:, None]
    jt = np.vectorize(lambda c: cols.get(c, 0))(top).astype(np.uint8)
    jt[wt < 1e-5] = 0

    attrs = {
        "POSITION": w.add((V * HEIGHT).astype(np.float32), 5126, "VEC3", 34962, True),
        "NORMAL": w.add(N.astype(np.float32), 5126, "VEC3", 34962),
        "TEXCOORD_0": w.add(uv.astype(np.float32), 5126, "VEC2", 34962),
        "JOINTS_0": w.add(jt, 5121, "VEC4", 34962),
        "WEIGHTS_0": w.add(wt.astype(np.float32), 5126, "VEC4", 34962),
    }
    idx = w.add(F.astype(np.uint16).ravel(), 5123, "SCALAR", 34963)

    buf = io.BytesIO()
    Image.fromarray(img).save(buf, "JPEG", quality=90)
    image_view = w.view(buf.getvalue())

    anim = dj["animations"][0]
    hips = next(i for i in order if bone[i] == "Hips")
    scale = newpos[hips][1] / pos[hips][1]
    channels, samplers, times = [], [], {}
    for ch in anim["channels"]:
        node = ch["target"]["node"]
        if node not in bone:
            continue
        s = anim["samplers"][ch["sampler"]]
        if s["input"] not in times:
            times[s["input"]] = w.add(accessor(dj, dblob, s["input"]).astype(np.float32).ravel(), 5126, "SCALAR", None, True)
        vals = accessor(dj, dblob, s["output"]).astype(np.float32).copy()
        if ch["target"]["path"] == "translation":
            vals *= np.float32(scale)
        typ = "VEC4" if vals.shape[1] == 4 else "VEC3"
        samplers.append({"input": times[s["input"]], "output": w.add(vals, 5126, typ),
                         "interpolation": s.get("interpolation", "LINEAR")})
        channels.append({"sampler": len(samplers) - 1,
                         "target": {"node": new_index[node], "path": ch["target"]["path"]}})

    out_nodes.append({"name": name + "_cuerpo", "mesh": 0, "skin": 0})
    out_nodes[0]["children"].append(len(out_nodes) - 1)
    j = {
        "asset": {"version": "2.0", "generator": "make_uniformed.py"},
        "scene": 0, "scenes": [{"nodes": [0]}], "nodes": out_nodes,
        "meshes": [{"name": name, "primitives": [{"attributes": attrs, "indices": idx, "material": 0}]}],
        "materials": [{"name": name + "_mat", "doubleSided": True,
                       "pbrMetallicRoughness": {"baseColorTexture": {"index": 0},
                                                "metallicFactor": 0, "roughnessFactor": 0.9}}],
        "textures": [{"source": 0, "sampler": 0}], "samplers": [{}],
        "images": [{"mimeType": "image/jpeg", "bufferView": image_view}],
        "skins": [{"inverseBindMatrices": ibm, "joints": [new_index[i] for i in order], "skeleton": new_index[hips]}],
        "animations": [{"name": "walk", "channels": channels, "samplers": samplers}],
        "accessors": w.acc, "bufferViews": w.views,
    }
    while len(w.blob) % 4:
        w.blob.append(0)
    j["buffers"] = [{"byteLength": len(w.blob)}]
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(w.blob)))
        f.write(struct.pack("<I4s", len(js), b"JSON") + js)
        f.write(struct.pack("<I4s", len(w.blob), b"BIN\0") + bytes(w.blob))


def normals(V, F):
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    _, key = np.unique(np.round(V, 6), axis=0, return_inverse=True)
    key = key.ravel()
    N = np.zeros((key.max() + 1, 3))
    for k in range(3):
        np.add.at(N, key[F[:, k]], fn)
    N = N[key]
    return N / (np.linalg.norm(N, axis=1)[:, None] + 1e-20)


def clean_sleeves(source):
    """Las mangas venian pegadas al chaleco: se limpian. La derecha (x<0), que era la mas danada,
    toma el color de la izquierda en espejo (la bandera se conserva)."""
    def painted(X, on_arm):
        C = source(X).astype(float)
        x, h, ax = X[:, 0], X[:, 1], np.abs(X[:, 0])
        arm = on_arm & (h > 0.528) & (h < 0.80)
        flag = (x < 0) & (h > 0.735) & (ax > 0.122)
        mirror = arm & (x < 0) & ~flag
        if mirror.any():
            C[mirror] = source(X[mirror] * [-1, 1, 1])

        blue = (C[:, 2] > 120) & (C[:, 2] > C[:, 0] + 25) & (C[:, 1] > C[:, 0])
        if (arm & blue).any():
            shirt = np.median(C[arm & blue], 0)
            inner = ax < np.interp(h, [0.52, 0.65, 0.80], [0.155, 0.146, 0.120])
            C[mirror & ~blue] = shirt
            C[arm & (x >= 0) & inner & ~blue] = shirt * 0.9
        return C
    return painted


# palabra, posicion de la tilde (0..1), color y zonas (x0, x1, altura del renglon, media altura)
LETREROS = {
    "transito": ("TRANSITO", 0.31, 235, [
        (-0.0315, 0.0315, lambda u: 0.980 - 0.008 * (2 * u - 1) ** 2, 0.0054),     # gorra
        (0.031, 0.091, lambda u: 0.7275 - 0.006 * u, 0.0052)]),                    # pecho
    "policia": ("POLICIA", 0.76, (196, 222, 48), [
        (-0.033, 0.034, lambda u: 0.977 - 0.004 * (2 * u - 1) ** 2, 0.0060),       # gorra
        (0.038, 0.098, lambda u: 0.7385 + 0 * u, 0.0050)]),                        # pecho
}


def relabel(source, kind):
    """Los modelos originales traen las letras ilegibles: se vuelven a escribir en gorra y pecho."""
    word, accent, color, regions = LETREROS[kind]
    W, H = 640, 120
    im = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(im)
    font = ImageFont.load_default(size=96)
    x0, y0, x1, y1 = d.textbbox((0, 0), word, font=font, stroke_width=2)
    text = Image.new("L", (x1 - x0, y1 - y0), 0)
    ImageDraw.Draw(text).text((-x0, -y0), word, 255, font=font, stroke_width=2, stroke_fill=255)
    im.paste(text.resize((W, 88)), (0, 32))
    d.line([(W * (accent - 0.02), 24), (W * (accent + 0.02), 4)], fill=255, width=11)    # tilde
    mask = np.array(im) / 255.0

    def painted(X, on_arm):
        C = source(X, on_arm).astype(float)
        x, h, z = X[:, 0], X[:, 1], X[:, 2]
        for (xa, xb, line, half) in regions:
            u = (x - xa) / (xb - xa)
            dh = h - line(np.clip(u, 0, 1))
            area = (u > -0.07) & (u < 1.07) & (np.abs(dh) < half * 1.5) & (z > 0.02) & ~on_arm
            if not area.any():
                continue
            if kind == "transito":
                cloth = area & (C[:, 2] > C[:, 0] + 15) & (C.sum(1) < 260)
            else:
                cloth = area & (C.sum(1) < 150)
            base = np.median(C[cloth], 0) if cloth.any() else np.array([20.0, 24.0, 34.0])
            C[area & ~cloth] = base
            top, bottom = half * 1.55, -half                             # la tilde sube mas que las letras
            sel = area & (u >= 0) & (u < 1) & (dh < top) & (dh > bottom)
            a = mask[((top - dh[sel]) / (top - bottom) * (H - 1)).astype(int), (u[sel] * (W - 1)).astype(int)]
            C[sel] = base * (1 - a[:, None]) + np.array(color) * a[:, None]
        return C
    return painted


def build(src, kind):
    V, F, P, I, uv_src, tex = load_model(src, kind)
    Vl, Fl = fast_simplification.simplify(V.astype(np.float32), F.astype(np.int32), target_count=TRIS)
    Vl, Fl = Vl.astype(np.float64), Fl.astype(np.int64)

    rng = np.random.default_rng(1)
    a, b, c = P[I[:, 0]], P[I[:, 1]], P[I[:, 2]]
    area = np.linalg.norm(np.cross(b - a, c - a), axis=1)
    t = rng.choice(len(I), 2500000, p=area / area.sum())
    r1, r2 = np.sqrt(rng.random(len(t))), rng.random(len(t))
    bw = np.stack([1 - r1, r1 * (1 - r2), r1 * r2], 1)
    S = (P[I[t]] * bw[:, :, None]).sum(1)
    suv = (uv_src[I[t]] * bw[:, :, None]).sum(1) % 1.0
    th, tw = tex.shape[:2]
    small = cv2.resize(tex, (2048, 2048), interpolation=cv2.INTER_AREA)
    col = small[(suv[:, 1] * 2047).astype(int), (suv[:, 0] * 2047).astype(int)]
    tree = cKDTree(S)

    def source(X, on_arm=None):
        _, i = tree.query(X, workers=-1)
        return col[i]

    lab = arm_labels(Vl, Fl) if kind == "transito" else None
    arm_face = np.zeros(len(Fl), bool)
    if lab is not None:
        source = clean_sleeves(source)
        arm_face = lab[Fl].min(1) > 0.5
    source = relabel(source, kind)
    vmap, F2, uv, img = bake(Vl, Fl, normals(Vl, Fl), source, arm_face)

    J = joint_positions(Vl, kind)
    names, W = skin(Vl, Fl, J, kind)
    if kind == "transito":
        # quita los triangulos que pegan el brazo con el torso (por debajo del hombro)
        keep = ~((lab[Fl].max(1) > lab[Fl].min(1)) & (Vl[Fl, 1].mean(1) < 0.75))
        F2 = F2[keep]
        names, W = skin(Vl, Fl[keep], J, kind, lab)
        Vl, J = to_t_pose(Vl, J, names, W)
    V2, W2 = Vl[vmap], W[vmap]
    out = os.path.join(ROOT, "ped_%s.glb" % kind)
    write_ped(out, kind, V2, F2, normals(V2, F2), uv, img, names, W2, J)
    print(kind, "triangulos:", len(F2), "vertices:", len(V2), "KB:", os.path.getsize(out) // 1024)


if __name__ == "__main__":
    build(sys.argv[1], "policia")
    build(sys.argv[2], "transito")
