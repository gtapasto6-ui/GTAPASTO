import json, math, sys
d = json.load(open('/home/claude/v3/data/map.json'))
def chain(name, idx=0):
    rs = [r for r in d['roads'] if r['name'] == name]
    return rs[idx]['pts']
def at(pts, f):
    L = [0]
    for a, b in zip(pts[:-1], pts[1:]): L.append(L[-1] + math.dist(a[:2], b[:2]))
    s = f * L[-1]
    for i in range(len(pts) - 1):
        if L[i+1] >= s:
            t = (s - L[i]) / max(L[i+1] - L[i], 1e-6)
            x = pts[i][0] + (pts[i+1][0] - pts[i][0]) * t; z = pts[i][1] + (pts[i+1][1] - pts[i][1]) * t
            dx, dz = pts[i+1][0] - pts[i][0], pts[i+1][1] - pts[i][1]; l = math.hypot(dx, dz)
            return x, z, dx / l, dz / l
def view(name, f, idx=0, back=False, off=0.0, h=2.4, pitch=-4, hour=10.5):
    x, z, dx, dz = at(chain(name, idx), f)
    if back: dx, dz = -dx, -dz
    nx, nz = -dz, dx
    x += nx * off; z += nz * off
    yaw = math.degrees(math.atan2(-dx, -dz))
    return {"x": round(x, 1), "z": round(z, 1), "yaw_deg": round(yaw, 1), "pitch_deg": pitch, "hour": hour, "h": h}
V = {
 "cra28a": view("Carrera 28A", 0.15),
 "cl30_a": view("Calle 30", 0.12, off=1.5),
 "cl30_b": view("Calle 30", 0.45, off=1.5),
 "cl30_c": view("Calle 30", 0.75, back=True, off=-1.5),
 "cra29_a": view("Carrera 29", 0.30, 0, off=1.5),
 "cra29_b": view("Carrera 29", 0.65, 0, off=1.5),
 "cl33": view("Calle 33", 0.10, 0, off=1.5),
}
json.dump(list(V.values()), open('/tmp/views_na.json', 'w'))
ST = [
 ("Cra 28A", "NV1", view("Carrera 28A", 0.15)),
 ("Calle 30 - inicio", "NV2-NV3", view("Calle 30", 0.04, off=1.5)),
 ("Calle 30 - tramo 1", "NV4-NV5", view("Calle 30", 0.20, off=1.5)),
 ("Calle 30 - tramo 2", "NV6-NV7", view("Calle 30", 0.38, off=1.5)),
 ("Calle 30 - tramo 3", "NV8-NV9", view("Calle 30", 0.56, off=1.5)),
 ("Calle 30 - final", "NV10-NV11", view("Calle 30", 0.78, off=1.5)),
 ("Carrera 29 - sur", "NV12-NV13", view("Carrera 29", 0.12, 0, off=1.5)),
 ("Carrera 29 - centro", "NV14-NV15", view("Carrera 29", 0.45, 0, off=1.5)),
 ("Carrera 29 - norte", "NV16-NV17", view("Carrera 29", 0.80, 0, off=1.5)),
 ("Calle 33", "NV18-NV19", view("Calle 33", 0.06, 0, off=1.5)),
]
json.dump([{"name": n, "fotos": f, "x": v["x"], "z": v["z"], "yaw_deg": v["yaw_deg"]} for n, f, v in ST], open('/home/claude/v3/data/recorrido.json', 'w'), ensure_ascii=False)

