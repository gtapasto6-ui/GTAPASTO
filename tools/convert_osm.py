#!/usr/bin/env python3
"""Paso 1: convierte uno o varios .osm a data/map.json (calles, edificios, zonas, manzanas).
Uso:  python convert_osm.py barrio1.osm barrio2.osm ...
      python convert_osm.py --sumar nuevo.osm      (agrega sobre el mapa que ya existe)
Todos usan el mismo origen (Plaza de Nariño) y se fusionan sin duplicados.
Datos (c) OpenStreetMap contributors, licencia ODbL."""
import sys, json, math, hashlib, os, re
import xml.etree.ElementTree as ET
import numpy as np
from matplotlib.path import Path as MPath

LAT0, LON0 = 1.21361, -77.28111   # Plaza de Nariño, Pasto = (0,0)
KLAT = 110574.0
KLON = 111320.0 * math.cos(math.radians(LAT0))

# ancho total de calzada (m). Las vias de un solo sentido (Cra 29, Cl 33) son calzadas separadas.
ROAD_W = {"primary":12,"secondary":11,"tertiary":9,"residential":7,"unclassified":6,"living_street":5,
          "service":4.5,"track":3,"footway":1.8,"pedestrian":4,"path":1.5,"steps":2,"cycleway":2}
AREA_KIND = {("leisure","park"):"park",("landuse","grass"):"park",("landuse","meadow"):"park",
             ("landuse","greenfield"):"park",("natural","wood"):"park",("leisure","pitch"):"pitch",
             ("leisure","playground"):"pitch",("amenity","parking"):"parking"}

def proj(lat, lon):
    return [round((lon-LON0)*KLON,2), round(-(lat-LAT0)*KLAT,2)]  # x este, z = -norte

def tags_of(e): return {t.get("k"):t.get("v") for t in e.findall("tag")}

def build_h(wid, tags):
    try:
        if "height" in tags: return max(3.0, float(tags["height"].split()[0]))
        if "building:levels" in tags: return max(1,float(tags["building:levels"]))*3.0
    except ValueError: pass
    return 0.0   # 0 = sin dato; lo decide el juego segun la calle y el barrio

def barrio_of(block_name):
    n = re.split(r"\s+(Mz|MZ|Mz\.|Manzana)\b", block_name)[0]
    n = re.sub(r"^MZ [A-Z] ", "", n).strip(" -")
    n = re.sub(r"\s+(I|II|III|1|2|3)$", "", n)
    return n

# ------------------------------------------------------------------ lugares especiales
def place_kind(t):
    n = t.get("name","")
    if t.get("amenity") == "place_of_worship" and (n.startswith("Virgen") or n.startswith("Monumento") or n.startswith("Arc")): return "shrine"
    a = t.get("amenity",""); l = t.get("leisure",""); b = t.get("building","")
    if a == "place_of_worship" or b == "church": return "church"
    if a == "school": return "school"
    if a in ("hospital","police","prison","library","pharmacy","restaurant","music_school"): return a
    if a == "community_centre": return "community"
    if t.get("landuse") == "cemetery": return "cemetery"
    if l == "sports_centre": return "sports_roof"
    if l == "pitch": return "pitch"
    if l in ("playground","fitness_station"): return "playground"
    if l in ("park","garden") or t.get("landuse") == "recreation_ground": return "park"
    if l == "swimming_pool": return "pool"
    if t.get("natural") == "water": return "water"
    if t.get("man_made") == "cross": return "cross"
    return ""

def rings(segs):
    """Une los tramos 'outer' de un multipoligono en anillos cerrados (listas de ids de nodo)."""
    segs = [list(s) for s in segs]; out = []
    while segs:
        r = segs.pop(0); changed = True
        while r[0] != r[-1] and changed:
            changed = False
            for i, s in enumerate(segs):
                if s[0] == r[-1]: r += s[1:]
                elif s[-1] == r[-1]: r += s[::-1][1:]
                elif s[-1] == r[0]: r = s[:-1] + r
                elif s[0] == r[0]: r = s[::-1][:-1] + r
                else: continue
                segs.pop(i); changed = True; break
        out.append(r)
    return out

def extract_places(root, nodes):
    places, lines = [], []
    ways = {w.get("id"): [nd.get("ref") for nd in w.findall("nd")] for w in root.findall("way")}
    def P(refs): return [proj(*nodes[i]) for i in refs if i in nodes]
    for tag in ("node","way","relation"):
        for e in root.findall(tag):
            t = tags_of(e)
            if not t: continue
            eid = tag[0] + e.get("id")
            if tag == "way" and t.get("waterway") == "river":
                lines.append({"id":eid,"kind":"river","name":t.get("name",""),"pts":P(ways[e.get("id")])}); continue
            k = place_kind(t)
            if tag == "way" and not k and t.get("barrier") in ("wall","fence") and "building" not in t:
                lines.append({"id":eid,"kind":t["barrier"],"name":"","pts":P(ways[e.get("id")])}); continue
            if not k: continue
            if tag == "node": polys = [[proj(*nodes[e.get("id")])]]
            elif tag == "way":
                polys = [P(ways[e.get("id")])]
                if len(polys[0]) < 4: continue
                polys = [polys[0][:-1]]
            else:
                outer = [ways[m.get("ref")] for m in e.findall("member")
                         if m.get("type")=="way" and m.get("role")=="outer" and m.get("ref") in ways]
                polys = [P(r)[:-1] for r in rings(outer) if len(r) >= 4]
            for n, poly in enumerate(polys):
                places.append({"id":"%s_%d"%(eid,n),"kind":k,"name":t.get("name",""),"sport":t.get("sport",""),
                               "node":tag=="node","building":"building" in t,"pts":poly})
    return places, lines

AREA_FOR_PLACE = {"cemetery":"cemetery","school":"school","hospital":"hospital","prison":"prison",
                  "pool":"water","water":"water","playground":"park","park":"park","pitch":"pitch"}

def dedupe_roads(old, new):
    """Quita de 'new' los tramos que ya existen en 'old' (misma calle exportada dos veces)."""
    cells = {}
    for r in old:
        for a, b in zip(r["pts"][:-1], r["pts"][1:]):
            for x, z in (a, b): cells.setdefault((int(x//25), int(z//25)), []).append((a, b))
    def on_old(p):
        cx, cz = int(p[0]//25), int(p[1]//25)
        for i in range(cx-4, cx+5):
            for j in range(cz-4, cz+5):
                for a, b in cells.get((i,j), []):
                    dx, dz = b[0]-a[0], b[1]-a[1]; L2 = dx*dx+dz*dz+1e-9
                    u = max(0.0, min(1.0, ((p[0]-a[0])*dx+(p[1]-a[1])*dz)/L2))
                    if math.hypot(p[0]-a[0]-u*dx, p[1]-a[1]-u*dz) < 0.8: return True
        return False
    out = []
    for r in new:
        run = []
        for a, b in zip(r["pts"][:-1], r["pts"][1:]):
            mid = [(a[0]+b[0])/2, (a[1]+b[1])/2]
            if on_old(a) and on_old(b) and on_old(mid):
                if len(run) > 1: out.append(dict(r, pts=run))
                run = []
            else:
                if not run: run = [a]
                run.append(b)
        if len(run) > 1: out.append(dict(r, pts=run))
    return out

def clip_line(pts, box):
    """Recorta una polilinea al rectangulo [x0,x1,z0,z1]; devuelve los tramos que quedan dentro."""
    x0,x1,z0,z1 = box; out, run = [], []
    for a, b in zip(pts[:-1], pts[1:]):
        dx, dz = b[0]-a[0], b[1]-a[1]; t0, t1 = 0.0, 1.0
        for p, q in ((-dx, a[0]-x0), (dx, x1-a[0]), (-dz, a[1]-z0), (dz, z1-a[1])):
            if p == 0:
                if q < 0: t0, t1 = 1.0, 0.0
            elif p < 0: t0 = max(t0, q/p)
            else: t1 = min(t1, q/p)
        if t0 > t1:
            if len(run) > 1: out.append(run)
            run = []; continue
        A = [round(a[0]+dx*t0,2), round(a[1]+dz*t0,2)] if t0 > 0 else a
        B = [round(a[0]+dx*t1,2), round(a[1]+dz*t1,2)] if t1 < 1 else b
        if not run: run = [A]
        run.append(B)
        if t1 < 1:
            out.append(run); run = []
    if len(run) > 1: out.append(run)
    return out

def centro(p): return np.mean(np.array(p["pts"]), axis=0)

def merge(base, new):
    new_roads = dedupe_roads(base["roads"], new["roads"])
    base["roads"] += new_roads
    ids = {b["id"] for b in base["buildings"]}
    base["buildings"] += [b for b in new["buildings"] if b["id"] not in ids]
    for key in ("areas","blocks","barrios"):
        for it in new[key]:
            c = np.array(it["p"]) if key == "barrios" else centro(it)
            if any(o["name"] == it["name"] and np.linalg.norm((np.array(o["p"]) if key=="barrios" else centro(o)) - c) < 3.0 for o in base[key]):
                continue
            base[key].append(it)
    for key in ("places","lines"):
        have = {p["id"] for p in base.get(key, [])}
        base[key] = base.get(key, []) + [p for p in new[key] if p["id"] not in have]
    return len(new_roads)

def assign_use(data):
    """Marca que edificios son iglesia, colegio, hospital, etc."""
    B = data["buildings"]
    C = np.array([np.mean(np.array(b["pts"]), axis=0) for b in B])
    order = ["school","hospital","prison","community","library","police","church","sports_roof"]
    for kind in order:                       # los ultimos mandan
        for p in data["places"]:
            if p["kind"] != kind or p["node"]: continue
            poly = np.array(p["pts"])
            inside = np.nonzero(MPath(poly).contains_points(C))[0]
            if p["building"]:
                d = np.linalg.norm(C - poly.mean(axis=0), axis=1); i = int(d.argmin())
                inside = [i] if d[i] < 4.0 else []
            for i in inside:
                B[i]["use"] = kind; B[i]["label"] = p["name"]
    # lugares sin edificio en OSM: se levanta uno en el sitio
    roofs = [np.array(b["pts"]) for b in B]
    pitches = [np.array(p["pts"]) for p in data["places"] if p["kind"] in ("pitch","playground") and not p["node"]]
    segs = [(np.array(a[:2]), np.array(b[:2])) for r in data["roads"] for a, b in zip(r["pts"][:-1], r["pts"][1:])]
    def libre(poly):
        mp = MPath(poly); q = [poly[i]*(1-u)+poly[(i+1)%len(poly)]*u for i in range(len(poly)) for u in (0,.25,.5,.75)] + [poly.mean(axis=0)]
        for o in roofs + pitches:
            if np.abs(o.mean(axis=0)-poly.mean(axis=0)).max() > 80: continue
            if MPath(o).contains_points(q).any() or mp.contains_points(o).any(): return False
        for a, b in segs:
            if np.abs(a-poly[0]).max() > 150: continue
            ab = b-a; L2 = ab@ab+1e-9
            for x in q:
                u = min(1, max(0, (x-a)@ab/L2))
                if np.linalg.norm(x-a-ab*u) < 4.8: return False
        return True
    nid = 9_800_000
    for p in data["places"]:
        if p["node"] or p["building"] or p["kind"] not in ("church","hospital","school","community"): continue
        poly = np.array(p["pts"])
        if MPath(poly).contains_points(C).any(): continue
        c = poly.mean(axis=0)
        e = max((poly[(i+1)%len(poly)]-poly[i] for i in range(len(poly))), key=np.linalg.norm)
        u = e/np.linalg.norm(e); v = np.array([-u[1],u[0]])
        w, h = np.ptp((poly-c)@u), np.ptp((poly-c)@v)
        mx = {"church":(14,22),"hospital":(34,16),"school":(26,10),"community":(14,10)}[p["kind"]]
        done = False
        for k in (0.9, 0.75, 0.6, 0.45):
            hw, hh = min(w*k, mx[0])/2, min(h*k, mx[1])/2
            if hw < 2.5 or hh < 2.5: break
            for off in (0, .25, -.25):
                cc = c + v*off*h
                rect = np.array([cc-u*hw-v*hh, cc+u*hw-v*hh, cc+u*hw+v*hh, cc-u*hw+v*hh])
                if libre(rect):
                    nid += 1
                    B.append({"id":nid,"h":9.0 if p["kind"]=="hospital" else 6.0 if p["kind"]=="school" else 4.0,"name":"","btype":"yes",
                              "barrio":"","pts":[[round(float(x),2),round(float(z),2)] for x,z in rect],"use":p["kind"],"label":p["name"]})
                    roofs.append(rect); done = True; break
            if done: break
    # carcel: OSM solo trae el perimetro; se reparten pabellones dentro
    for p in data["places"]:
        if p["kind"] != "prison" or p["node"]: continue
        poly = np.array(p["pts"]); mp = MPath(poly)
        if MPath(poly).contains_points(C).sum() > 3: continue
        e = max((poly[(i+1)%len(poly)]-poly[i] for i in range(len(poly))), key=np.linalg.norm)
        u = e/np.linalg.norm(e); v = np.array([-u[1],u[0]]); o = poly.mean(axis=0)
        for a in range(-4,5):
            for b in range(-5,6):
                cc = o + u*a*30 + v*b*19
                rect = np.array([cc-u*11-v*5, cc+u*11-v*5, cc+u*11+v*5, cc-u*11+v*5])
                grande = np.array([cc-u*16-v*10, cc+u*16-v*10, cc+u*16+v*10, cc-u*16+v*10])
                if mp.contains_points(grande).all() and libre(rect):
                    nid += 1
                    B.append({"id":nid,"h":9.0 if (a+b)%3 else 6.0,"name":"","btype":"yes","barrio":"",
                              "pts":[[round(float(x),2),round(float(z),2)] for x,z in rect],"use":"prison","label":""})
                    roofs.append(rect)
    for b in B:
        if b.get("btype") == "roof": b["use"] = "sports_roof"
    for p in data["places"]:                 # puntos sueltos: letrero en la casa mas cercana
        if not p["node"] or p["kind"] == "cross": continue
        d = np.linalg.norm(C - np.array(p["pts"][0]), axis=1); i = int(d.argmin())
        if d[i] < 22.0 and not B[i].get("use"):
            B[i]["use"] = p["kind"]; B[i]["label"] = p["name"]

def main(files, sumar=False):
    roads, builds, areas, barrios, blocks = {}, {}, {}, {}, {}
    places, lines = {}, {}
    for f in files:
        root = ET.parse(f).getroot()
        nodes = {n.get("id"):(float(n.get("lat")),float(n.get("lon"))) for n in root.findall("node")}
        for n in root.findall("node"):
            t = tags_of(n)
            if t.get("place") in ("neighbourhood","suburb","quarter") and t.get("name"):
                barrios[n.get("id")] = {"name":t["name"],"p":proj(float(n.get("lat")),float(n.get("lon")))}
        bd = root.find("bounds"); box = None
        if bd is not None:
            a = proj(float(bd.get("maxlat")), float(bd.get("minlon"))); b = proj(float(bd.get("minlat")), float(bd.get("maxlon")))
            box = [a[0]-40, b[0]+40, a[1]-40, b[1]+40]
        pl, ln = extract_places(root, nodes)
        places.update({p["id"]:p for p in pl}); 
        for l in ln:
            for k, run in enumerate(clip_line(l["pts"], box) if box else [l["pts"]]):
                lines["%s_%d"%(l["id"],k)] = dict(l, id="%s_%d"%(l["id"],k), pts=run)
        for w in root.findall("way"):
            wid = w.get("id"); t = tags_of(w)
            pts = [proj(*nodes[nd.get("ref")]) for nd in w.findall("nd") if nd.get("ref") in nodes]
            if len(pts) < 2: continue
            if "highway" in t and t["highway"] in ROAD_W and t.get("area")!="yes":
                width = ROAD_W[t["highway"]]
                ow = t.get("oneway") in ("yes","1","true")
                if ow and t["highway"] in ("tertiary","secondary","primary"): width = 6.4   # una calzada de la avenida
                elif ow and t["highway"]=="residential": width = 6.0
                try:
                    if "width" in t: width = float(t["width"].split()[0])
                except ValueError: pass
                for k, run in enumerate(clip_line(pts, box) if box else [pts]):
                    roads["%s_%d"%(wid,k)] = {"name":t.get("name",""),"type":t["highway"],"w":width,"ow":ow,
                                  "surf":t.get("surface",""),"pts":run}
            elif "building" in t and len(pts) >= 4:
                builds[wid] = {"h":build_h(wid,t),"name":t.get("name",""),"btype":t["building"],
                               "pts":pts[:-1],"id":int(wid)}
            elif t.get("place")=="city_block" and len(pts)>=4 and t.get("name"):
                blocks[wid] = {"name":t["name"],"barrio":barrio_of(t["name"]),"pts":pts[:-1]}
            else:
                for (k,v),kind in AREA_KIND.items():
                    if t.get(k)==v and len(pts)>=4:
                        areas[wid] = {"kind":kind,"name":t.get("name",""),"pts":pts[:-1]}; break
    # barrio de cada edificio (por manzana)
    bl = list(blocks.values())
    paths = [MPath(np.array(b["pts"])) for b in bl]
    for b in builds.values():
        c = np.mean(np.array(b["pts"]),axis=0)
        b["barrio"] = ""
        for p,blk in zip(paths,bl):
            if p.contains_point(c): b["barrio"] = blk["barrio"]; break
    for p in places.values():
        k = AREA_FOR_PLACE.get(p["kind"])
        if k and not p["node"] and p["id"] not in areas:
            if k in ("park","pitch") and p["id"][1:].split("_")[0] in areas: continue
            areas[p["id"]] = {"kind":k,"name":p["name"],"pts":p["pts"]}
    new = {"roads":list(roads.values()),"buildings":list(builds.values()),"areas":list(areas.values()),
           "blocks":bl,"barrios":list(barrios.values()),"places":list(places.values()),"lines":list(lines.values())}
    dest = os.path.join(os.path.dirname(os.path.abspath(__file__)),"..","data","map_raw.json")
    if sumar:
        out = json.load(open(dest, encoding="utf-8"))
        print("tramos de calle nuevos:", merge(out, new))
    else:
        out = dict(origin={"lat":LAT0,"lon":LON0}, **new)
    assign_use(out)
    allp = [p for r in out["roads"] for p in r["pts"]]
    out["bounds"] = [min(p[0] for p in allp),max(p[0] for p in allp),min(p[1] for p in allp),max(p[1] for p in allp)]
    json.dump(out, open(dest,"w",encoding="utf-8"), ensure_ascii=False, separators=(",",":"))
    print(f"OK: {len(out['roads'])} calles, {len(out['buildings'])} edificios, {len(out['places'])} lugares, {len(out['barrios'])} barrios -> map_raw.json")

if __name__ == "__main__":
    if len(sys.argv) < 2: sys.exit(__doc__)
    main([a for a in sys.argv[1:] if a != "--sumar"], "--sumar" in sys.argv)
