#!/usr/bin/env python3
"""Paisaje de montanas de Pasto: volcan Galeras + cerros que rodean el valle de Atriz.
Genera:  data/horizon.bin   (relieve, float32)      data/horizon.png  (color pintado del relieve)
Uso:     python build_horizon.py        (necesita numpy, scipy, pillow)

Sistema de coordenadas del juego: origen = Plaza de Narino, +X = este, +Z = sur (el norte es -Z).
Alturas en metros RELATIVAS a la Plaza de Narino (2527 m s.n.m.).

DATOS REALES usados (verificados):
  - Galeras: 1.22111 N, 77.35917 O, cima 4276 m  ->  X=-8658, Z=-795, altura relativa +1749 m
  - Plaza de Narino: 1.21361 N, 77.28111 O, 2527 m s.n.m.
  - Morasurco: volcan inactivo ~10 km al NE del Galeras (posicion APROXIMADA)
  - Bordoncillo: limite Pasto-Buesaco en 1 12' N, 77 07' 20'' O (posicion aproximada del macizo)
El resto (crestas, quebradas, parches de cultivo) es procedural, calibrado con las fotos de referencia.
"""
import os, math
import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "..", "data")

# ---------------------------------------------------------------- dominio
X0, X1 = -22000.0, 20000.0
Z0, Z1 = -20000.0, 14000.0
CELL = 50.0
NX = int(round((X1 - X0) / CELL)) + 1
NZ = int(round((Z1 - Z0) / CELL)) + 1
TEX_W, TEX_H = 2048, 1664

GALERAS = np.array([-8658.0, -795.0])
GAL_H = 1749.0
MORASURCO = np.array([-1900.0, -7300.0])
BORDONCILLO = np.array([16800.0, -1500.0])

rng = np.random.default_rng(2027)


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def smax(a, b, k):
    # maximo suave que NO sube el suelo cuando a y b estan lejos (polinomial)
    h = np.clip(k - np.abs(a - b), 0.0, None) / k
    return np.maximum(a, b) + h * h * k * 0.25


def noise(shape, sigma_cells, seed):
    r = np.random.default_rng(seed)
    n = ndimage.gaussian_filter(r.standard_normal(shape), sigma_cells, mode="reflect")
    n -= n.mean()
    n /= n.std() + 1e-9
    return n


def fbm01(shape, sigmas, weights, seed):
    acc = np.zeros(shape)
    for i, (s, w) in enumerate(zip(sigmas, weights)):
        acc += w * noise(shape, s, seed + i * 17)
    acc /= math.sqrt(sum(w * w for w in weights))
    return 0.5 + 0.5 * np.tanh(acc * 0.9)          # 0..1, media 0.5


def ridged01(shape, sigma, seed):
    n = noise(shape, sigma, seed)
    r = 1.0 - np.abs(np.tanh(n * 0.9))
    return r ** 1.6


# ---------------------------------------------------------------- relieve
xs = X0 + np.arange(NX) * CELL
zs = Z0 + np.arange(NZ) * CELL
X, Z = np.meshgrid(xs, zs)
shape = X.shape

# --- valle de Atriz (suelo plano ~0 m): elipse alargada norte-sur
VC = np.array([-1800.0, -1200.0])
VA = 4200.0
VB = np.where(Z < VC[1], 4800.0, 7000.0)                 # pared norte mas cerca, el valle sigue al sur
dval = np.sqrt(((X - VC[0]) / VA) ** 2 + ((Z - VC[1]) / VB) ** 2)
d_out = np.clip(dval - 0.85, 0.0, None) * 5000.0        # metros aprox. fuera del valle

# --- cerros que rodean el valle: altura media de cresta segun la distancia al valle
bp = np.interp(d_out, [0, 800, 2000, 4500, 8000, 14000, 40000],
               [0, 120, 340, 520, 640, 720, 800])
n_big = ridged01(shape, 3000.0 / CELL, 11)
n_mid = fbm01(shape, [1400 / CELL, 600 / CELL, 250 / CELL], [1.0, 0.6, 0.3], 31)
mix = 0.62 * n_big + 0.38 * n_mid
high = bp * (0.50 + 1.0 * mix)
# la pared sur y la oriental algo mas altas (Cordillera Oriental / Patascoy)
high *= 1.0 + 0.10 * smoothstep(3000, 9000, Z) + 0.08 * smoothstep(2000, 9000, X)

# --- cerros con nombre: Morasurco (norte) y Bordoncillo (este)
def bump(center, amp, rad, seed, ell=1.0):
    dx = (X - center[0]) / rad
    dz = (Z - center[1]) / (rad * ell)
    r = np.sqrt(dx * dx + dz * dz)
    wob = 1.0 + 0.28 * (noise(shape, 900 / CELL, seed) * 0.5)
    r = r * wob
    return amp * np.exp(-(r ** 1.7) * 1.2) * (0.85 + 0.3 * ridged01(shape, 500 / CELL, seed + 3))

high = np.maximum(high, 0) + bump(MORASURCO, 780.0, 2700.0, 41) + bump(BORDONCILLO, 700.0, 4200.0, 47, 1.3)

# --- Galeras: macizo ancho (no es un cono). Perfil concavo + cresta/caldera + quebradas radiales
dx = X - GALERAS[0]
dz = Z - GALERAS[1]
r_m = np.sqrt(dx * dx + dz * dz)
th = np.arctan2(dz, dx)
# deformar el radio por azimut: lobulos y hombros asimetricos (como en las fotos)
az = (0.16 * np.cos(2 * (th - 0.6)) + 0.10 * np.cos(3 * (th + 0.9)) + 0.07 * np.cos(5 * th + 1.3)
      + 0.05 * np.cos(7 * th - 0.4))
r_eff = r_m / (1.0 + az)
prof_r = np.array([0, 450, 900, 1300, 2000, 3000, 4000, 5000, 6000, 7000, 8000, 9500, 14000, 30000], dtype=float)
prof_h = np.array([1585, 1640, 1749, 1700, 1500, 1135, 805, 525, 300, 120, 35, 0, -250, -700], dtype=float)
hg = np.interp(r_eff, prof_r, prof_h)
# quebradas radiales: ruido en (azimut, radio) con largas crestas en la direccion radial
NTH, NR = 720, 400
pn = ndimage.gaussian_filter(np.random.default_rng(77).standard_normal((NTH, NR)), (7.0, 26.0), mode=("wrap", "nearest"))
pn = (pn - pn.mean()) / pn.std()
ti = (th + math.pi) / (2 * math.pi) * NTH
ri = np.clip(r_m / 50.0, 0, NR - 1.001)
gul = ndimage.map_coordinates(pn, [ti.ravel(), ri.ravel()], order=1, mode="wrap").reshape(shape)
gul_amp = 100.0 * smoothstep(700, 2400, r_m) * (1.0 - smoothstep(6500, 9500, r_m))
hg = hg + gul * gul_amp * (0.6 + 0.4 * ridged01(shape, 350 / CELL, 91))
hg = hg + 40.0 * (noise(shape, 220 / CELL, 93)) * smoothstep(300, 2500, r_m) * (1.0 - smoothstep(6000, 9000, r_m))

H = smax(high * 1.0, hg, 140.0)
# suelo del valle: casi plano con ondulacion suave
floor_noise = 14.0 * noise(shape, 700 / CELL, 123) + 5.0 * noise(shape, 200 / CELL, 124)
Vm = 1.0 - smoothstep(0.55, 1.05, dval)
H = H + floor_noise * Vm
H = np.clip(H, -400.0, 2100.0).astype(np.float32)

# ---------------------------------------------------------------- guardar relieve (float32)
with open(os.path.join(DATA, "horizon.bin"), "wb") as f:
    f.write(b"HZN1")
    f.write(np.array([NX, NZ], dtype="<u4").tobytes())
    f.write(np.array([CELL, X0, Z0], dtype="<f4").tobytes())
    f.write(H.astype("<f4").tobytes())
print("horizon.bin", NX, "x", NZ, "H", float(H.min()), float(H.max()))

# ---------------------------------------------------------------- color pintado (textura)
# 1) relieve a la resolucion de la textura
zoomf = (TEX_H / NZ, TEX_W / NX)
Ht = ndimage.zoom(H, zoomf, order=3)[:TEX_H, :TEX_W]
if Ht.shape != (TEX_H, TEX_W):
    Ht = np.pad(Ht, ((0, TEX_H - Ht.shape[0]), (0, TEX_W - Ht.shape[1])), mode="edge")
tx = X0 + (np.arange(TEX_W) + 0.5) / TEX_W * (X1 - X0)
tz = Z0 + (np.arange(TEX_H) + 0.5) / TEX_H * (Z1 - Z0)
TX, TZ = np.meshgrid(tx, tz)
mpx_x = (X1 - X0) / TEX_W
mpx_z = (Z1 - Z0) / TEX_H
gz, gx = np.gradient(ndimage.gaussian_filter(Ht, 2.0), mpx_z, mpx_x)
slope = np.degrees(np.arctan(np.hypot(gx, gz)))
smooth = ndimage.gaussian_filter(Ht, 6.0)
lap = ndimage.laplace(smooth) / (mpx_x * mpx_x)
ravine = np.clip(lap * 900.0, 0, 1)                # quebradas: curvatura concava
ridge_c = np.clip(-lap * 900.0, 0, 1)

# 2) celdas tipo Voronoi (parcelas) con tamano segun la altura
SP = 60.0
gxp = np.arange(X0, X1, SP)
gzp = np.arange(Z0, Z1, SP)
PX, PZ = np.meshgrid(gxp, gzp)
PX = PX + rng.uniform(-SP / 2, SP / 2, PX.shape)
PZ = PZ + rng.uniform(-SP / 2, SP / 2, PZ.shape)
ph = ndimage.map_coordinates(H, [(PZ - Z0) / CELL, (PX - X0) / CELL], order=1, mode="nearest")
size = np.interp(ph, [0, 300, 900, 1500], [70, 95, 150, 240]) * rng.uniform(0.7, 1.5, ph.shape)
keep = rng.random(ph.shape) < (SP / size) ** 2
pts = np.stack([PX[keep], PZ[keep]], 1)
ph = ph[keep]
tree = cKDTree(pts)
d, idx = tree.query(np.stack([TX.ravel(), TZ.ravel()], 1), k=2)
cell_id = idx[:, 0].reshape(TEX_H, TEX_W)
edge = ((d[:, 1] - d[:, 0]) < 9.0).reshape(TEX_H, TEX_W)       # setos / linderos entre parcelas

# 3) atributos por celda
ncell = len(pts)
ci = np.clip(((pts[:, 1] - Z0) / mpx_z).astype(int), 0, TEX_H - 1)
cj = np.clip(((pts[:, 0] - X0) / mpx_x).astype(int), 0, TEX_W - 1)
c_h = ph
c_rav = ravine[ci, cj]
c_slope = slope[ci, cj]
r1 = rng.random(ncell)
r2 = rng.random(ncell)
r3 = rng.random(ncell)

C = lambda *v: np.array(v, dtype=np.float32)
FIELDS = [C(.36, .55, .21), C(.45, .60, .24), C(.56, .55, .29), C(.50, .41, .26), C(.30, .47, .19),
          C(.60, .56, .31), C(.40, .52, .21), C(.52, .47, .28)]
_mean = np.mean(np.array(FIELDS), axis=0)
FIELDS = [0.55 * f + 0.45 * _mean for f in FIELDS]       # parcelas mas parejas (menos "camuflaje")
FOREST = [C(.13, .27, .13), C(.16, .30, .14), C(.11, .22, .12)]
SCRUB = [C(.23, .31, .16), C(.27, .33, .17), C(.21, .27, .15), C(.30, .31, .18)]
PARAMO = [C(.26, .28, .17), C(.22, .25, .16), C(.31, .29, .19), C(.19, .23, .15)]
ROCK = [C(.42, .38, .33), C(.48, .43, .36), C(.36, .33, .30)]

col = np.zeros((ncell, 3), dtype=np.float32)
p_field = 1.0 - smoothstep(80.0, 560.0, c_h)
p_scrub = smoothstep(200.0, 650.0, c_h) * (1.0 - smoothstep(1150.0, 1500.0, c_h))
for i in range(ncell):
    h = c_h[i]
    if h > 1500.0 or c_slope[i] > 36.0 and h > 1100.0:
        k = r1[i]
        if h > 1560.0 and k < 0.55 or c_slope[i] > 40.0:
            col[i] = ROCK[int(r2[i] * 3) % 3]
        else:
            col[i] = PARAMO[int(r2[i] * 4) % 4]
    elif c_rav[i] > 0.55 + 0.4 * r3[i] and h > 150.0:
        col[i] = FOREST[int(r2[i] * 3) % 3]
    elif r1[i] < p_field[i]:
        col[i] = FIELDS[int(r2[i] * len(FIELDS)) % len(FIELDS)]
        if r3[i] < 0.07:
            col[i] = FOREST[int(r2[i] * 3) % 3] * 1.1          # lotes de arboles
    elif r1[i] < p_field[i] + p_scrub[i] * 0.9:
        col[i] = SCRUB[int(r2[i] * 4) % 4]
    elif h < 1100.0 and r3[i] < 0.10:
        col[i] = FIELDS[int(r2[i] * len(FIELDS)) % len(FIELDS)] * 0.78
    elif h < 1000.0 and r2[i] < 0.62:
        col[i] = FOREST[int(r3[i] * 3) % 3]
    else:
        col[i] = PARAMO[int(r2[i] * 4) % 4] if h > 950.0 else SCRUB[int(r2[i] * 4) % 4]
    col[i] *= 0.92 + 0.16 * r3[i]

img = col[cell_id]                                             # (H, W, 3)
# setos oscuros entre parcelas (solo donde hay cultivo)
farm = (Ht < 900.0)[..., None]
img = np.where(edge[..., None] & farm, img * 0.62, img)
# terrazas / surcos que siguen las curvas de nivel
cont = 0.5 + 0.5 * np.sin(Ht / 7.0 + 3.0 * noise(Ht.shape, 6.0, 201))
img = img * (1.0 + 0.07 * (cont[..., None] - 0.5) * (1.0 - smoothstep(1100, 1500, Ht))[..., None])
# manchas finas
fine = noise(Ht.shape, 1.5, 202)
img = img * (1.0 + 0.07 * fine[..., None])
# quebradas oscuras y crestas algo mas claras
img = img * (1.0 - 0.14 * ravine[..., None]) * (1.0 + 0.06 * ridge_c[..., None])
# roca expuesta en pendientes fuertes de la parte alta
rock_m = (smoothstep(33, 48, slope) * smoothstep(900, 1400, Ht))[..., None]
img = img * (1 - rock_m) + np.array([.40, .37, .33], dtype=np.float32) * rock_m
# cenizas grises hacia la cima del Galeras
dg = np.hypot(TX - GALERAS[0], TZ - GALERAS[1])
ash = (smoothstep(1420, 1700, Ht) * (1.0 - smoothstep(2200, 3800, dg)))[..., None] * 0.6
img = img * (1 - ash) + np.array([.46, .42, .37], dtype=np.float32) * ash * (0.9 + 0.2 * fine[..., None])
luma = (img * np.array([0.3, 0.55, 0.15], dtype=np.float32)).sum(2, keepdims=True)
img = (img * 0.86 + luma * 0.14) * 0.93
img = np.clip(img, 0, 1)
Image.fromarray((img * 255).astype(np.uint8), "RGB").save(os.path.join(DATA, "horizon.png"), optimize=True)
print("horizon.png", TEX_W, "x", TEX_H)

# ---------------------------------------------------------------- vista previa (solo para revisar)
if os.environ.get("PREVIEW"):
    sh = ndimage.gaussian_filter(Ht, 1.0)
    gy, gxx = np.gradient(sh, mpx_z, mpx_x)
    nrm = np.dstack([-gxx, np.ones_like(gxx), -gy])
    nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
    L = np.array([0.5, 0.8, 0.3]); L /= np.linalg.norm(L)
    lam = np.clip(nrm @ L, 0, 1)[..., None]
    pv = np.clip(img * (0.45 + 0.75 * lam), 0, 1)
    Image.fromarray((pv * 255).astype(np.uint8)).resize((1024, 832), Image.LANCZOS).save(os.environ["PREVIEW"])
