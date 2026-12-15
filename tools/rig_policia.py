#!/usr/bin/env python3
"""Re-rig de ped_policia.glb: los BRAZOS pasan a ser huesos libres (antes iban pegados al torso con las manos atras).

El modelo original tiene los brazos "modelados" con las manos agarradas atras de la espalda. Para poder correr,
pelear y apuntar:
  - se separan brazos y manos del torso (capsulas alrededor de hombro-codo-muneca) y se les dan pesos de hueso
    (Arm / ForeArm / Hand, izquierdo y derecho);
  - la pose de enlace (matrices inversas) de esos huesos es la pose "manos atras", asi que con las rotaciones
    de ese pose el policia se ve igual que antes;
  - animaciones dentro del .glb:  walk = camina con las manos atras (patrullando) | walk_free = camina/corre con los
    brazos libres | stand = parado con las manos atras | aim = apunta con las dos manos (pistola).
Uso:  python3 tools/rig_policia.py   (lee y reescribe models/peatones/ped_policia.glb; guarda una copia .orig si no existe)
"""
import os, shutil, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from glb_util import *

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "models", "peatones")
SRC = os.path.join(ROOT, "ped_policia.glb")
BAK = os.path.join(ROOT, "ped_policia.orig.glb.bak")
if not os.path.exists(BAK):
    shutil.copy(SRC, BAK)

# ---- pose "manos atras" (metros; +x = izquierda del personaje, +z = frente)
SH = np.array([0.185, 1.395, -0.005])       # hombro (articulacion del brazo)
EL = np.array([0.290, 1.105, -0.045])       # codo
WR = np.array([0.040, 0.985, -0.185])       # muneca
HAND_LEN = 0.11
R_UP, R_FORE, R_HAND = 0.080, 0.070, 0.085  # radios de las capsulas
SIDES = {"Left": 1.0, "Right": -1.0}


def seg_dist(P, a, b):
    ab = b - a
    t = np.clip(((P - a) @ ab) / (ab @ ab), 0, 1)
    c = a + t[:, None] * ab
    return np.linalg.norm(P - c, axis=1), t


def smooth(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def main():
    j, blob = read_glb(BAK)
    pr = j["meshes"][0]["primitives"][0]
    P = accessor(j, blob, pr["attributes"]["POSITION"]).astype(np.float64)
    NRM = accessor(j, blob, pr["attributes"]["NORMAL"]).astype(np.float32)
    UV = accessor(j, blob, pr["attributes"]["TEXCOORD_0"]).astype(np.float32)
    IDX = accessor(j, blob, pr["indices"]).ravel().astype(np.uint16)
    JT = accessor(j, blob, pr["attributes"]["JOINTS_0"]).astype(int)
    WT = accessor(j, blob, pr["attributes"]["WEIGHTS_0"]).astype(np.float64)
    nodes = j["nodes"]
    joints = j["skins"][0]["joints"]
    names = {i: n["name"].split("_", 1)[1] for i, n in enumerate(nodes) if n.get("name", "").startswith("mixamorig")}
    by_name = {v: k for k, v in names.items()}
    col = {nd: c for c, nd in enumerate(joints)}
    parent = {c: i for i, n in enumerate(nodes) for c in n.get("children", [])}

    # ---- rest global (rotacion, posicion) de la cadena actual
    Rg, Pg = {}, {}
    order = []

    def walk(i, Rp, pp):
        n = nodes[i]
        R = quat_mat(n.get("rotation", [0, 0, 0, 1]))
        t = np.array(n.get("translation", [0, 0, 0]), float)
        Rg[i] = Rp @ R
        Pg[i] = pp + Rp @ t
        order.append(i)
        for c in n.get("children", []):
            walk(c, Rg[i], Pg[i])
    walk(0, np.eye(3), np.zeros(3))

    # ---- etiquetado por capsulas
    Wd = np.zeros((len(P), len(joints)))
    for v in range(len(P)):
        for k in range(4):
            Wd[v, JT[v, k]] += WT[v, k]
    arm_w = {}
    new_J = {}
    global OLD_W
    OLD_W = Wd.copy()
    for side, s in SIDES.items():
        sh, el, wr = SH * [s, 1, 1], EL * [s, 1, 1], WR * [s, 1, 1]
        hand_dir = (wr - el) / np.linalg.norm(wr - el)
        tip = wr + hand_dir * HAND_LEN
        dU, tU = seg_dist(P, sh, el)
        dF, tF = seg_dist(P, el, wr)
        dH, tH = seg_dist(P, wr, tip)
        # solo la parte que esta de ese lado (las manos se cruzan en el centro)
        side_ok = (P[:, 0] * s > -0.012)
        inU = 1 - smooth((dU - R_UP * 0.85) / (R_UP * 0.5))
        inF = 1 - smooth((dF - R_FORE * 0.85) / (R_FORE * 0.5))
        inH = 1 - smooth((dH - R_HAND * 0.85) / (R_HAND * 0.5))
        # hombro: la zona del hombro se mezcla poco a poco con el torso
        shoulder_fade = smooth((P[:, 1] - 1.38) / -0.07 + 0.0) if False else 1.0 - smooth((P[:, 1] - 1.34) / 0.09) * 0.0
        up = inU * np.where(P[:, 1] > 1.30, 1 - smooth((np.abs(P[:, 0]) - 0.0) * 0 + (P[:, 1] - 1.30) / 0.14) * 0.55, 1.0)
        fore = np.maximum(inF, 0)
        hand = inH
        a_any = np.maximum.reduce([up, fore, hand]) * side_ok * (1.0 - smooth((P[:, 1] - 1.30) / 0.09))
        # cadena: Arm antes del codo, ForeArm entre codo y muneca, Hand despues
        t_el = smooth((tU - 0.80) / 0.28)             # mezcla codo (sobre el segmento superior)
        w_arm = np.where(dU <= dF, 1.0 - np.where(dU <= dF, 0, 0), 0.0)
        # parametro a lo largo de la polilinea completa
        d_all = np.stack([dU, dF, dH])
        which = d_all.argmin(0)
        wa = np.zeros(len(P)); wf = np.zeros(len(P)); wh = np.zeros(len(P))
        wa[which == 0] = 1.0
        wf[which == 1] = 1.0
        wh[which == 2] = 1.0
        # suavizar codo y muneca por posicion
        elbow = smooth(((P - el) @ (hand_dir * 0 + (el - sh) / np.linalg.norm(el - sh)) + 0.05) / 0.10)
        wrist = smooth(((P - wr) @ hand_dir + 0.03) / 0.06)
        wa = (1 - elbow) * np.where(which <= 1, 1.0, 0.0)
        wf = elbow * (1 - wrist)
        wh = wrist
        tot = wa + wf + wh + 1e-9
        wa, wf, wh = wa / tot, wf / tot, wh / tot
        arm_w[side] = (a_any, wa, wf, wh)
        new_J[side] = (sh, el, wr)
    # ---- mezclar con los pesos anteriores
    for side, s in SIDES.items():
        a_any, wa, wf, wh = arm_w[side]
        ia, ifo, ih = col[by_name[side + "Arm"]], col[by_name[side + "ForeArm"]], col[by_name[side + "Hand"]]
        keep = 1.0 - a_any
        Wd *= keep[:, None]
        Wd[:, ia] += a_any * wa
        Wd[:, ifo] += a_any * wf
        Wd[:, ih] += a_any * wh
    Wd /= Wd.sum(1)[:, None]
    np.save("/tmp/police_labels.npy", np.stack([arm_w["Left"][0], arm_w["Right"][0]]))
    return j, blob, P, NRM, UV, IDX, Wd, nodes, joints, names, by_name, col, parent, Rg, Pg, new_J, {k: v[0] for k, v in arm_w.items()}



def _wv(n, d):
    w = np.zeros(n)
    for k, v in d.items():
        w[k] = v
    return w / w.sum()


def tube(a, b, r0, r1, seg=12, rings=3):
    ax = (b - a) / np.linalg.norm(b - a)
    u = np.cross(ax, [0, 1, 0] if abs(ax[1]) < 0.9 else [1, 0, 0]); u /= np.linalg.norm(u)
    v = np.cross(ax, u)
    V, Fc = [], []
    for r in range(rings + 1):
        t = r / rings
        c = a + (b - a) * t
        rad = r0 + (r1 - r0) * t
        for k in range(seg):
            ang = 2 * np.pi * k / seg
            V.append(c + (u * np.cos(ang) + v * np.sin(ang)) * rad)
    for r in range(rings):
        for k in range(seg):
            i0, i1 = r * seg + k, r * seg + (k + 1) % seg
            Fc += [(i0, i1, i0 + seg), (i1, i1 + seg, i0 + seg)]
    return np.array(V), np.array(Fc), np.array([r / rings for r in range(rings + 1) for _ in range(seg)])


def ball(c, rx, seg=10, rings=6, scale=(1, 1, 1), axis=None):
    V, Fc = [], []
    for r in range(rings + 1):
        th = np.pi * r / rings
        for k in range(seg):
            ph = 2 * np.pi * k / seg
            V.append(c + np.array([np.sin(th) * np.cos(ph) * scale[0], np.cos(th) * scale[1], np.sin(th) * np.sin(ph) * scale[2]]) * rx)
    for r in range(rings):
        for k in range(seg):
            i0, i1 = r * seg + k, r * seg + (k + 1) % seg
            Fc += [(i0, i0 + seg, i1), (i1, i0 + seg, i1 + seg)]
    return np.array(V), np.array(Fc)


def build():
    j, blob, P, NRM, UV, IDX, Wd, nodes, joints, names, by_name, col, parent, Rg, Pg, new_J, arm_labels = main()
    n_j = len(joints)
    old_ibm = accessor(j, blob, j["skins"][0]["inverseBindMatrices"]).reshape(-1, 4, 4).copy()   # filas = columnas glTF
    new_nodes = [dict(n) for n in nodes]
    poses = {}            # nombre de hueso -> rotacion local (cuat) por pose
    clasp, aim = {}, {}
    info = {}
    Rf_clasp, Pf_clasp = {}, {}
    for side, s in SIDES.items():
        iS, iA = by_name[side + "Shoulder"], by_name[side + "Arm"]
        iF, iH = by_name[side + "ForeArm"], by_name[side + "Hand"]
        finger = by_name.get(side + "HandMiddle1")
        sh = Pg[iA].copy()                              # el hombro de la pose es la articulacion del brazo en reposo
        el_est, wr_est = EL * [s, 1, 1], WR * [s, 1, 1]
        L1 = float(np.linalg.norm(el_est - SH * [s, 1, 1]))
        L2 = float(np.linalg.norm(wr_est - el_est))
        d1 = (el_est - SH * [s, 1, 1]) / L1
        d2 = (wr_est - el_est) / L2
        # eje de cada hueso (en su propio marco local) = direccion de la traslacion de su hijo
        tF = np.array(nodes[iF]["translation"], float)
        tH = np.array(nodes[iH]["translation"], float)
        aA, aF = tF / np.linalg.norm(tF), tH / np.linalg.norm(tH)
        if finger is not None:
            tf = np.array(nodes[finger]["translation"], float)
            aH = tf / np.linalg.norm(tf)
        else:
            aH = aF
        new_nodes[iF]["translation"] = (aA * L1).tolist()
        new_nodes[iH]["translation"] = (aF * L2).tolist()
        # ---- pose manos atras (global)
        RA = rot_between(Rg[iA] @ aA, d1) @ Rg[iA]
        RF = rot_between(Rg[iF] @ aF, d2) @ Rg[iF]
        RH = rot_between(Rg[iH] @ aH, d2) @ Rg[iH]
        e, wpos = sh + d1 * L1, sh + d1 * L1 + d2 * L2
        Rf_clasp[side] = (RA, RF, RH)
        Pf_clasp[side] = (sh, e, wpos)
        info[side] = dict(iS=iS, iA=iA, iF=iF, iH=iH, d1=d1, d2=d2, RA=RA, RF=RF, RH=RH)
    # ---- IBM de brazos = pose manos atras
    for side in SIDES:
        RA, RF, RH = Rf_clasp[side]
        sh, e, wpos = Pf_clasp[side]
        for nm, R, p in ((side + "Arm", RA, sh), (side + "ForeArm", RF, e), (side + "Hand", RH, wpos)):
            M = np.eye(4)
            M[:3, :3] = R.T
            M[:3, 3] = -R.T @ p
            old_ibm[col[by_name[nm]]] = M.T
    # ---- rotaciones GLOBALES de la cadena del torso segun la animacion original (hombros incluidos)
    oa0 = j["animations"][0]
    rot_tr = {}
    t_in = None
    for ch in oa0["channels"]:
        if ch["target"]["path"] == "rotation":
            smp = oa0["samplers"][ch["sampler"]]
            rot_tr[ch["target"]["node"]] = accessor(j, blob, smp["output"]).astype(float)
            if t_in is None:
                t_in = accessor(j, blob, smp["input"]).ravel()
    nkeys = len(t_in)
    memo = {}

    def G(node, i):
        if (node, i) in memo:
            return memo[(node, i)]
        if node in rot_tr and len(rot_tr[node]) == nkeys:
            R = quat_mat(rot_tr[node][i])
        else:
            R = quat_mat(nodes[node].get("rotation", [0, 0, 0, 1]))
        if node in parent:
            R = G(parent[node], i) @ R
        memo[(node, i)] = R
        return R
    clasp, aim = {}, {}
    free = {}                       # hueso -> lista de cuaterniones por cuadro (walk_free)
    chain_static = {}               # cadena del torso fija (para stand y aim) = cuadro 0 de la caminata
    for side, s in SIDES.items():
        I = info[side]
        iS, iA, iF, iH = I["iS"], I["iA"], I["iF"], I["iH"]
        Sg0 = G(iS, 0)
        RA, RF, RH = I["RA"], I["RF"], I["RH"]
        clasp[side + "Arm"] = mat_quat(Sg0.T @ RA)
        clasp[side + "ForeArm"] = mat_quat(RA.T @ RF)
        clasp[side + "Hand"] = mat_quat(RF.T @ RH)
        def roll(axis, ang):
            axis = axis / np.linalg.norm(axis)
            K = np.array([[0, -axis[2], axis[1]], [axis[2], 0, -axis[0]], [-axis[1], axis[0], 0]])
            return np.eye(3) + np.sin(ang) * K + (1 - np.cos(ang)) * K @ K
        d1, d2 = I["d1"], I["d2"]
        ad1 = np.array([-s * 0.16, -0.10, 1.0]); ad1 /= np.linalg.norm(ad1)
        ad2 = np.array([-s * 0.30, 0.02, 1.0]); ad2 /= np.linalg.norm(ad2)
        qA = roll(ad1, -s * np.pi / 2) @ rot_between(d1, ad1) @ RA
        qF = roll(ad2, -s * np.pi / 2) @ rot_between(d2, ad2) @ RF
        qH = rot_between(d2, ad2) @ RH
        aim[side + "Arm"] = mat_quat(Sg0.T @ qA)
        aim[side + "ForeArm"] = mat_quat(qA.T @ qF)
        aim[side + "Hand"] = mat_quat(qF.T @ qH)
        # ---- brazos libres que se balancean al caminar/correr (contrafase con la pierna del mismo lado)
        leg = by_name[side + "UpLeg"]
        kid = by_name[side + "Leg"]
        axis_leg = np.array(nodes[kid]["translation"], float)
        axis_leg /= np.linalg.norm(axis_leg)
        zs = np.array([(G(leg, i) @ axis_leg)[2] for i in range(nkeys)])
        zs = (zs - zs.mean()) / (np.abs(zs - zs.mean()).max() + 1e-9)
        qa_l, qf_l, qh_l = [], [], []
        for i in range(nkeys):
            phi = -zs[i] * 0.62 + 0.04                    # brazo adelante cuando la pierna va atras
            bend = 0.30 + 0.35 * max(0.0, phi / 0.6)       # el codo se dobla mas al ir adelante
            dd1 = np.array([s * 0.05, -np.cos(phi), np.sin(phi)])
            dd2 = np.array([s * 0.03, -np.cos(phi + bend), np.sin(phi + bend)])
            dd1 /= np.linalg.norm(dd1); dd2 /= np.linalg.norm(dd2)
            fa = rot_between(d1, dd1) @ RA
            ff = rot_between(d2, dd2) @ RF
            fh = rot_between(d2, dd2) @ RH
            Sg = G(iS, i)
            qa_l.append(mat_quat(Sg.T @ fa)); qf_l.append(mat_quat(fa.T @ ff)); qh_l.append(mat_quat(ff.T @ fh))
        free[side + "Arm"], free[side + "ForeArm"], free[side + "Hand"] = qa_l, qf_l, qh_l
    for nm in ("Hips", "Spine", "Spine1", "Spine2", "LeftShoulder", "RightShoulder"):
        nd = by_name[nm]
        if nd in rot_tr:
            chain_static[nm] = rot_tr[nd][0]
    # ---- el escaneo no tiene la cara interior de los brazos (estaban pegados al torso): se cambia la
    #      lamina parcial de mangas/guantes por tubos cerrados con el mismo color
    import io
    from PIL import Image
    img0 = j["images"][0]
    v0 = j["bufferViews"][img0["bufferView"]]
    tex = np.array(Image.open(io.BytesIO(bytes(blob[v0.get("byteOffset", 0):v0.get("byteOffset", 0) + v0["byteLength"]]))).convert("RGB"))
    th, tw = tex.shape[:2]

    def texel(uv):
        return tex[np.clip((uv[:, 1] * th).astype(int), 0, th - 1), np.clip((uv[:, 0] * tw).astype(int), 0, tw - 1)].astype(float)
    a_l, a_r = arm_labels["Left"], arm_labels["Right"]
    a_all = np.maximum(a_l, a_r)
    sleeve_idx = np.where((a_all > 0.6) & (P[:, 1] > 1.08) & (P[:, 1] < 1.33))[0]
    glove_idx = np.where((a_all > 0.6) & (P[:, 1] < 0.99) & (np.abs(P[:, 0]) < 0.12))[0]

    def pick_uv(idx, fallback):
        if len(idx) == 0:
            return fallback
        cols = texel(UV[idx])
        med = np.median(cols, 0)
        k = int(np.argmin(np.linalg.norm(cols - med, axis=1)))
        return UV[idx[k]]
    uv_sleeve = pick_uv(sleeve_idx, UV[0])
    uv_glove = pick_uv(glove_idx, uv_sleeve)
    drop = (a_all[IDX.reshape(-1, 3)].mean(1) > 0.5) & (P[IDX.reshape(-1, 3), 1].mean(1) < 1.37)
    keep_tris = IDX.reshape(-1, 3)[~drop]
    used = np.unique(keep_tris)
    remap = -np.ones(len(P), int)
    remap[used] = np.arange(len(used))
    P2, N2, UV2, Wd2 = P[used], NRM[used], UV[used], OLD_W[used]
    F2 = remap[keep_tris]
    addV, addN, addUV, addW, addF = [], [], [], [], []
    base = len(P2)

    def add_mesh(V, Fc, uv, wvec_fn):
        nonlocal base
        Nn = np.zeros_like(V)
        for f in Fc:
            n = np.cross(V[f[1]] - V[f[0]], V[f[2]] - V[f[0]])
            Nn[f[0]] += n; Nn[f[1]] += n; Nn[f[2]] += n
        Nn /= np.linalg.norm(Nn, axis=1)[:, None] + 1e-9
        c = V.mean(0)
        flip = np.mean([(np.cross(V[f[1]] - V[f[0]], V[f[2]] - V[f[0]]) @ (V[f[0]] - c)) for f in Fc]) < 0
        for i, vv in enumerate(V):
            addV.append(vv); addN.append(Nn[i] * (-1 if flip else 1)); addUV.append(uv); addW.append(wvec_fn(i))
        for f in Fc:
            addF.append([base + f[0], base + f[2], base + f[1]] if flip else [base + f[0], base + f[1], base + f[2]])
        base += len(V)
    iSp = col[by_name["Spine2"]]
    for side, s in SIDES.items():
        sh, e, wpos = Pf_clasp[side]
        ia, ifo, ih = col[by_name[side + "Arm"]], col[by_name[side + "ForeArm"]], col[by_name[side + "Hand"]]
        top = sh + np.array([-s * 0.005, 0.015, 0.0])
        V, Fc, T = tube(top, e, 0.062, 0.050, 12, 4)
        add_mesh(V, Fc, uv_sleeve, lambda i, T=T: (lambda w: w)(_wv(n_j, {ia: 1.0 - 0.6 * max(0.0, 1.0 - T[i] * 5.0), iSp: 0.6 * max(0.0, 1.0 - T[i] * 5.0)})))
        V, Fc, T = tube(e, wpos, 0.050, 0.040, 12, 4)
        add_mesh(V, Fc, uv_sleeve, lambda i, T=T: _wv(n_j, {ia: max(0.0, 1.0 - T[i] * 6.0) * 0.5 + (0 if T[i] > 0 else 0), ifo: 1.0 - max(0.0, 1.0 - T[i] * 6.0) * 0.5}))
        V, Fc = ball(e, 0.052, 10, 6)
        add_mesh(V, Fc, uv_sleeve, lambda i: _wv(n_j, {ia: 0.5, ifo: 0.5}))
        dirh = (wpos - e) / np.linalg.norm(wpos - e)
        V, Fc = ball(wpos + dirh * 0.045, 0.05, 10, 6, (0.9, 1.0, 1.25))
        add_mesh(V, Fc, uv_glove, lambda i: _wv(n_j, {ih: 1.0}))
    P = np.vstack([P2, np.array(addV)])
    NRM = np.vstack([N2, np.array(addN, np.float32)]).astype(np.float32)
    UV = np.vstack([UV2, np.array(addUV, np.float32)]).astype(np.float32)
    Wd = np.vstack([Wd2, np.array(addW)])
    IDX = np.vstack([F2, np.array(addF)]).ravel().astype(np.uint16)
    # ---- top-4 de pesos
    top = np.argsort(-Wd, 1)[:, :4]
    wt = np.take_along_axis(Wd, top, 1)
    wt /= wt.sum(1)[:, None]
    jt = top.astype(np.uint8)
    jt[wt < 1e-5] = 0
    # ---- escribir
    w = Writer()
    ibm_acc = w.add(old_ibm.reshape(-1, 16).astype(np.float32), 5126, "MAT4")
    attrs = {
        "POSITION": w.add(P.astype(np.float32), 5126, "VEC3", 34962, True),
        "NORMAL": w.add(NRM, 5126, "VEC3", 34962),
        "TEXCOORD_0": w.add(UV, 5126, "VEC2", 34962),
        "JOINTS_0": w.add(jt, 5121, "VEC4", 34962),
        "WEIGHTS_0": w.add(wt.astype(np.float32), 5126, "VEC4", 34962),
    }
    idx = w.add(IDX, 5123, "SCALAR", 34963)
    img = j["images"][0]
    v = j["bufferViews"][img["bufferView"]]
    s0 = v.get("byteOffset", 0)
    image_view = w.view(bytes(blob[s0:s0 + v["byteLength"]]))
    # animaciones
    oa = j["animations"][0]
    chans, samps = [], []
    cache = {}

    def copy_acc(i):
        if i not in cache:
            arr = accessor(j, blob, i)
            ct = j["accessors"][i]["componentType"]
            tp = j["accessors"][i]["type"]
            cache[i] = w.add(arr.astype(np.float32).reshape(len(arr), -1) if arr.shape[1] > 1 else arr.astype(np.float32).ravel(), ct, tp, None, tp == "SCALAR")
        return cache[i]
    arm_names = {sd + b for sd in SIDES for b in ("Arm", "ForeArm", "Hand")}
    out_anims = []
    length = float(accessor(j, blob, oa["samplers"][0]["input"]).max())

    def anim_from_original(name, const, swing):
        ch_list, sm_list = [], []
        for ch in oa["channels"]:
            node = ch["target"]["node"]
            s_ = oa["samplers"][ch["sampler"]]
            bname = names.get(node, "")
            if bname in arm_names and ch["target"]["path"] == "rotation" and (const is not None or swing is not None):
                if const is not None:
                    t = w.add(np.array([0.0, length], np.float32), 5126, "SCALAR", None, True)
                    o = w.add(np.array([const[bname], const[bname]], np.float32), 5126, "VEC4")
                else:
                    t = copy_acc(s_["input"])
                    o = w.add(np.array(swing[bname], np.float32), 5126, "VEC4")
                sm_list.append({"input": t, "output": o, "interpolation": "LINEAR"})
            else:
                sm_list.append({"input": copy_acc(s_["input"]), "output": copy_acc(s_["output"]), "interpolation": s_.get("interpolation", "LINEAR")})
            ch_list.append({"sampler": len(sm_list) - 1, "target": {"node": ch["target"]["node"], "path": ch["target"]["path"]}})
        return {"name": name, "channels": ch_list, "samplers": sm_list}

    def static_anim(name, pose):
        ch_list, sm_list = [], []
        hips = by_name["Hips"]
        t = w.add(np.array([0.0, 1.0], np.float32), 5126, "SCALAR", None, True)
        rest = np.array(nodes[hips]["translation"], np.float32)
        o = w.add(np.array([rest, rest], np.float32), 5126, "VEC3")
        sm_list.append({"input": t, "output": o, "interpolation": "LINEAR"})
        ch_list.append({"sampler": 0, "target": {"node": hips, "path": "translation"}})
        full = dict(pose)
        for nm, q in chain_static.items():
            full[nm] = q
        for bn, q in full.items():
            o = w.add(np.array([q, q], np.float32), 5126, "VEC4")
            sm_list.append({"input": t, "output": o, "interpolation": "LINEAR"})
            ch_list.append({"sampler": len(sm_list) - 1, "target": {"node": by_name[bn], "path": "rotation"}})
        return {"name": name, "channels": ch_list, "samplers": sm_list}
    out_anims.append(anim_from_original("walk", clasp, None))
    out_anims.append(anim_from_original("walk_free", None, free))
    out_anims.append(static_anim("stand", clasp))
    out_anims.append(static_anim("aim", aim))
    jn = dict(j)
    jn["nodes"] = new_nodes
    jn["skins"] = [dict(j["skins"][0], inverseBindMatrices=ibm_acc)]
    jn["meshes"] = [{"name": j["meshes"][0]["name"], "primitives": [{"attributes": attrs, "indices": idx, "material": 0}]}]
    jn["images"] = [{"mimeType": img["mimeType"], "bufferView": image_view}]
    jn["animations"] = out_anims
    save_glb(SRC, jn, w)
    print("listo", SRC, os.path.getsize(SRC) // 1024, "KB")


if __name__ == "__main__" and "--preview" not in sys.argv:
    build()
    sys.exit(0)
if __name__ == "__main__":
    out = main()
    P = out[2]
    lab = np.load("/tmp/police_labels.npy")
    import matplotlib; matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    fig, ax = plt.subplots(1, 3, figsize=(21, 8))
    m = (P[:, 1] > 0.8) & (P[:, 1] < 1.55)
    c = np.where(lab[0] > 0.5, 1, np.where(lab[1] > 0.5, 2, 0))
    cm = np.array(["#bbbbbb", "#d62728", "#1f77b4"])
    ax[0].scatter(-P[m, 0], P[m, 1], c=cm[c[m]], s=3); ax[0].set_aspect("equal"); ax[0].set_title("trasera")
    ax[1].scatter(P[m, 2], P[m, 1], c=cm[c[m]], s=3); ax[1].set_aspect("equal"); ax[1].set_title("lateral")
    ax[2].scatter(P[m, 0], P[m, 2], c=cm[c[m]], s=3); ax[2].set_aspect("equal"); ax[2].set_title("planta")
    plt.tight_layout(); plt.savefig("/home/claude/shots/police_labels.png", dpi=60)
    print("brazo izq", int((lab[0] > 0.5).sum()), "der", int((lab[1] > 0.5).sum()))
