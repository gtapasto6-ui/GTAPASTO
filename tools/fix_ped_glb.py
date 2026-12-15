#!/usr/bin/env python3
"""Corrige la transparencia de los peatones EN LOS PROPIOS .glb (solo toca el JSON, no la geometria).

Causa del problema (exportacion de Mixamo/Blender):
  * TODOS los materiales traian baseColorFactor con alfa = 0.8  -> ropa y piel al 80 %.
  * ped_p9: el material del CUERPO estaba en alphaMode BLEND   -> cuerpo entero semitransparente (fantasma).
  * El pelo es BLEND (alfa mezclado): se ordena mal con la ropa y tambien se ve fantasma.
Arreglo:
  * baseColorFactor alfa = 1.0 en todos.
  * Cuerpo / ropa: alphaMode OPAQUE (se quita la clave).
  * Pelo / pestanas / barba: alphaMode MASK (recorte, cutoff 0.42) y doble cara: solido y sin ordenar.
Uso:  python tools/fix_ped_glb.py   (se puede correr varias veces sin problema)
"""
import glob, json, os, struct, sys

CUT_WORDS = ("hair", "pelo", "lash", "brow", "beard", "barba")
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "models")
files = sorted(glob.glob(os.path.join(root, "peatones", "ped_*.glb"))) + [os.path.join(root, "gilberto.glb")]
for f in files:
    d = open(f, "rb").read()
    magic, ver, total = struct.unpack("<4sII", d[:12])
    jlen, jtype = struct.unpack("<I4s", d[12:20])
    assert magic == b"glTF" and jtype == b"JSON", f
    j = json.loads(d[20:20 + jlen])
    rest = d[20 + jlen:]
    changed = []
    for m in j.get("materials", []):
        name = (m.get("name") or "").lower()
        pbr = m.setdefault("pbrMetallicRoughness", {})
        bc = pbr.get("baseColorFactor")
        if bc and bc[3] < 1.0:
            bc[3] = 1.0
            changed.append("alfa")
        if any(w in name for w in CUT_WORDS):
            if m.get("alphaMode") != "MASK":
                m["alphaMode"] = "MASK"
                changed.append("pelo->MASK")
            m["alphaCutoff"] = 0.42
            m["doubleSided"] = True
        elif m.get("alphaMode") in ("BLEND", "MASK"):
            del m["alphaMode"]
            m.pop("alphaCutoff", None)
            changed.append("%s->OPAQUE" % m.get("name"))
    if not changed:
        print("sin cambios:", os.path.basename(f))
        continue
    jb = json.dumps(j, separators=(",", ":")).encode()
    jb += b" " * ((4 - len(jb) % 4) % 4)
    out = struct.pack("<4sII", b"glTF", ver, 12 + 8 + len(jb) + len(rest)) + struct.pack("<I4s", len(jb), b"JSON") + jb + rest
    open(f, "wb").write(out)
    print("corregido:", os.path.basename(f), sorted(set(changed)))
