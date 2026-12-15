#!/usr/bin/env python3
"""Genera texturas con relieve (albedo + normal map) con numpy + Pillow.  Uso: python make_textures.py
Cada textura X.png tiene su normal X_n.png. Puedes reemplazarlas por fotos reales (mismo nombre).
En las fachadas el ALPHA del albedo marca los vidrios (el juego los ilumina de noche)."""
import os, numpy as np
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "textures")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(1234)

def fbm(h, w=None, beta=2.0, seed=None):
    w = w or h
    r = np.random.default_rng(seed) if seed is not None else rng
    F = np.fft.fft2(r.standard_normal((h, w)))
    fy = np.fft.fftfreq(h)[:, None]; fx = np.fft.fftfreq(w)[None, :]
    f = np.sqrt(fx * fx + fy * fy); f[0, 0] = 1.0
    F = F / (f ** (beta / 2.0)); F[0, 0] = 0
    o = np.real(np.fft.ifft2(F))
    return (o - o.min()) / (o.max() - o.min() + 1e-9)

def rgb(r, g, b): return np.array([r, g, b], dtype=float) / 255.0
def colorize(v, c0, c1): return c0[None, None, :] * (1 - v[..., None]) + c1[None, None, :] * v[..., None]

def save(name, arr):
    a = np.clip(arr, 0, 1)
    Image.fromarray((a * 255).astype(np.uint8), "RGBA" if a.shape[2] == 4 else "RGB").save(os.path.join(OUT, name))

def save_normal(name, height, strength=3.0):
    """height 0..1 -> normal map estilo OpenGL (Godot)"""
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 0.5
    gy = (np.roll(height, 1, 0) - np.roll(height, -1, 0)) * 0.5   # pendiente hacia arriba
    n = np.dstack([-gx * strength, -gy * strength, np.ones_like(height)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    save(name, n * 0.5 + 0.5)

def blur(a, k=1):
    for _ in range(k):
        a = (a + np.roll(a, 1, 0) + np.roll(a, -1, 0) + np.roll(a, 1, 1) + np.roll(a, -1, 1)) / 5.0
    return a

# =============================================================== suelos
def asphalt(n=1024):
    base = fbm(n, beta=2.6, seed=1) * 0.45 + fbm(n, beta=1.3, seed=2) * 0.35 + fbm(n, beta=0.6, seed=22) * 0.2
    img = colorize(base, rgb(44, 45, 48), rgb(84, 84, 86))
    stones = rng.random((n, n))
    hgt = fbm(n, beta=1.0, seed=3) * 0.4 + (rng.random((n, n)) * 0.6)
    hgt = blur(hgt, 1)
    img += ((stones > 0.975)[..., None] * rng.random((n, n, 1)) * 0.22)
    img -= ((stones < 0.015)[..., None] * 0.07)
    im = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8))
    d = ImageDraw.Draw(im, "RGBA")
    hm = Image.fromarray((hgt * 255).astype(np.uint8)); dh = ImageDraw.Draw(hm)
    for _ in range(6):   # parches de reparacion
        x, y = rng.integers(0, n, 2); w, h = rng.integers(80, 260, 2)
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                d.rectangle([x+ox, y+oy, x+ox+w, y+oy+h], fill=(28, 28, 30, 28))
                dh.rectangle([x+ox, y+oy, x+ox+w, y+oy+h], outline=150, width=2)
    for _ in range(18):  # grietas
        x, y = rng.integers(0, n, 2); pts = [(x, y)]
        for _ in range(14):
            x += rng.integers(-26, 27); y += rng.integers(-26, 27); pts.append((x, y))
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                p = [(px+ox, py+oy) for px, py in pts]
                d.line(p, fill=(14, 14, 16, 230), width=2); dh.line(p, fill=0, width=3)
    save("asphalt.png", np.asarray(im).astype(float) / 255.0)
    save_normal("asphalt_n.png", np.asarray(hm).astype(float) / 255.0, 4.0)

def sidewalk(n=512):
    base = fbm(n, beta=2.2, seed=3)
    img = colorize(base, rgb(146, 144, 138), rgb(186, 184, 176))
    cells = 4; s = n // cells; hm = np.ones((n, n)) * 0.7
    tint = rng.random((cells, cells)) * 0.10 - 0.05
    for i in range(cells):
        for j in range(cells):
            img[i*s:(i+1)*s, j*s:(j+1)*s] += tint[i, j]
    for k in range(cells):
        img[k*s:k*s+4, :] *= 0.5; img[:, k*s:k*s+4] *= 0.5
        hm[k*s:k*s+4, :] = 0.0; hm[:, k*s:k*s+4] = 0.0
    grain = (rng.random((n, n)) - 0.5)
    img += grain[..., None] * 0.05; hm += grain * 0.08 + base * 0.1
    save("sidewalk.png", img); save_normal("sidewalk_n.png", blur(hm), 3.0)

def paver(n=512):
    img = np.zeros((n, n, 3)); hm = np.zeros((n, n)); bh, bw = 32, 64
    base = fbm(n, beta=1.8, seed=4)
    for r in range(n // bh):
        off = (bw // 2) * (r % 2)
        for c in range(n // bw + 1):
            x0 = (c * bw + off) % n; tone = rng.random()
            col = rgb(168, 98, 78) * (0.78 + 0.4 * tone) if rng.random() < 0.6 else rgb(150, 144, 132) * (0.85 + 0.3 * tone)
            xs = [(x0 + dx) % n for dx in range(bw)]
            img[r*bh:(r+1)*bh, xs] = col; hm[r*bh:(r+1)*bh, xs] = 0.75 + 0.2 * rng.random()
        img[r*bh:r*bh+4, :] = rgb(60, 56, 50); hm[r*bh:r*bh+4, :] = 0
        for c in range(n // bw + 1):
            x = (c * bw + off) % n
            img[r*bh:(r+1)*bh, x:x+4] = rgb(60, 56, 50); hm[r*bh:(r+1)*bh, x:x+4] = 0
    img *= (0.86 + 0.28 * base[..., None])
    save("paver.png", img); save_normal("paver_n.png", blur(hm), 4.0)

def grass(n=512):
    a = fbm(n, beta=2.6, seed=5); b = fbm(n, beta=1.0, seed=6); c = fbm(n, beta=0.5, seed=56)
    img = colorize(a * 0.5 + b * 0.3 + c * 0.2, rgb(46, 84, 36), rgb(118, 152, 66))
    blades = rng.random((n, n))
    img *= (0.85 + 0.3 * blades[..., None])
    img += ((blades > 0.985)[..., None] * 0.12)
    save("grass.png", img); save_normal("grass_n.png", blur(blades * 0.6 + a * 0.4), 2.0)

def ground(n=512):
    a = fbm(n, beta=2.8, seed=7); b = fbm(n, beta=1.4, seed=8); c = rng.random((n, n))
    img = colorize(a, rgb(88, 100, 58), rgb(140, 132, 86)) * (0.84 + 0.3 * b[..., None])
    img = img * (0.92 + 0.16 * c[..., None])
    save("ground.png", img); save_normal("ground_n.png", blur(c * 0.5 + b * 0.5), 2.0)

def dirt(n=512):
    a = fbm(n, beta=2.4, seed=9); c = rng.random((n, n))
    img = colorize(a, rgb(146, 90, 60), rgb(196, 128, 84)) * (0.9 + 0.2 * c[..., None])
    save("dirt.png", img); save_normal("dirt_n.png", blur(c * 0.5 + a * 0.5), 2.5)

def concrete(n=512):
    a = fbm(n, beta=2.0, seed=10); c = rng.random((n, n)); hm = a * 0.4 + c * 0.2
    img = colorize(a, rgb(116, 116, 114), rgb(170, 170, 166)) * (0.95 + 0.1 * c[..., None])
    for k in range(0, n, 256):
        img[k:k+4, :] *= 0.55; img[:, k:k+4] *= 0.55; hm[k:k+4, :] = 0; hm[:, k:k+4] = 0
    save("concrete.png", img); save_normal("concrete_n.png", blur(hm), 3.0)

def roof_teja(n=512):
    noise = fbm(n, beta=1.6, seed=11)
    cols = 12; cw = n // cols; rows = 8; rh = n // rows
    xs = np.arange(n)[None, :]; ys = np.arange(n)[:, None]
    prof = np.sin((xs % cw) / cw * np.pi)
    ry = (ys % rh) / rh
    hm = prof * (0.55 + 0.45 * ry)                       # lomo de cada teja, traslape en escalones
    hm[(np.arange(n) % rh) < 3, :] = 0.0
    tone = 0.8 + 0.4 * rng.random((rows, cols))
    t = np.kron(tone, np.ones((rh + 1, cw + 1)))[:n, :n]
    base = colorize(noise, rgb(148, 62, 38), rgb(198, 100, 58))
    img = base * (0.35 + 0.65 * hm[..., None]) * t[..., None]
    moss = (fbm(n, beta=2.0, seed=12) > 0.72)[..., None] * rgb(60, 70, 40)[None, None, :]
    img = np.where(moss > 0, img * 0.6 + moss * 0.5, img)
    save("roof_teja.png", img); save_normal("roof_teja_n.png", hm, 6.0)

# =============================================================== fachadas (1 piso = 4 m x 3 m -> 512 x 384)
W, H = 512, 384
def plaster(seed, light=(236, 233, 225), streaks=True):
    n = fbm(512, beta=2.2, seed=seed)[:H, :W]; fine = rng.random((H, W))
    img = np.ones((H, W, 3)) * (np.array(light) / 255.0)[None, None, :]
    img *= (0.92 + 0.12 * n[..., None]) * (0.97 + 0.05 * fine[..., None])
    if streaks:   # manchas de lluvia que bajan desde la cornisa
        col = blur(rng.random((1, W)), 2)[0]; col = (col - col.min()) / (col.max() - col.min() + 1e-9)
        grad = np.linspace(0, 1, H)[:, None] ** 1.5
        img *= (1 - 0.14 * col[None, :, None] * grad[..., None])
        img[: H // 3] *= 0.99
    hm = 0.5 + 0.06 * n + 0.04 * fine
    img[-5:, :] *= 0.78; hm[-5:, :] = 0.7                   # losa / zocalo
    img[:6, :] *= 0.86; hm[:6, :] = 0.62                    # cornisa superior
    return img, hm

def glass(h, w):
    g = np.linspace(0, 1, h)[:, None]
    base = rgb(78, 100, 120)[None, None, :] * (1 - g[..., None]) + rgb(30, 42, 54)[None, None, :] * g[..., None]
    base = np.broadcast_to(base, (h, w, 3)).copy()
    xs = np.arange(w)[None, :]; ys = np.arange(h)[:, None]
    base[((xs + ys * 0.9) % 140) < 28] += 0.09
    return base

def window(img, a, hm, x0, x1, y0, y1, frame=rgb(246, 246, 242), div=(1, 1), sill=True, grille=False):
    fb = 10
    img[y0-fb:y1+fb, x0-fb:x1+fb] = frame; hm[y0-fb:y1+fb, x0-fb:x1+fb] = 0.82
    img[y0:y1, x0:x1] = glass(y1-y0, x1-x0); hm[y0:y1, x0:x1] = 0.15      # vidrio hundido
    a[y0:y1, x0:x1] = 1.0
    for i in range(1, div[0]):
        x = x0 + (x1-x0)*i//div[0]; img[y0:y1, x-3:x+3] = frame; hm[y0:y1, x-3:x+3] = 0.8; a[y0:y1, x-3:x+3] = 0
    for j in range(1, div[1]):
        y = y0 + (y1-y0)*j//div[1]; img[y-3:y+3, x0:x1] = frame; hm[y-3:y+3, x0:x1] = 0.8; a[y-3:y+3, x0:x1] = 0
    if sill:
        img[y1+fb:y1+fb+12, x0-fb-14:x1+fb+14] = rgb(204, 200, 192); hm[y1+fb:y1+fb+12, x0-fb-14:x1+fb+14] = 0.95
    if grille:
        for x in range(x0+8, x1, 22):
            img[y0:y1, x:x+4] = rgb(24, 24, 26); hm[y0:y1, x:x+4] = 0.9; a[y0:y1, x:x+4] = 0.0
        for y in range(y0+20, y1, 50):
            img[y:y+4, x0:x1] = rgb(24, 24, 26); hm[y:y+4, x0:x1] = 0.9

def out(name, img, a, hm, strength=4.0):
    save(name, np.dstack([img, a])); save_normal(name.replace(".png", "_n.png"), blur(hm, 1), strength)

def facade_plain():
    img, hm = plaster(12); a = np.zeros((H, W))
    window(img, a, hm, 172, 340, 104, 264, div=(2, 2))
    out("facade_plain.png", img, a, hm)

def facade_plain2():     # ventana alta con balcon de reja
    img, hm = plaster(15, (240, 236, 226)); a = np.zeros((H, W))
    window(img, a, hm, 200, 312, 70, 270, div=(1, 3), sill=False)
    img[262:282, 150:362] = rgb(210, 206, 198); hm[262:282, 150:362] = 0.95
    for x in range(156, 362, 18):
        img[170+0:262, x:x+4] = rgb(30, 30, 32); hm[170:262, x:x+4] = 0.9
    img[170:176, 150:362] = rgb(30, 30, 32)
    out("facade_plain2.png", img, a, hm)

def facade_brick():
    n = fbm(512, beta=1.6, seed=13)[:H, :W]; hm = np.zeros((H, W)); img = np.zeros((H, W, 3)); bh, bw = 16, 48
    for r in range(H // bh + 1):
        off = (bw // 2) * (r % 2)
        for c in range(-1, W // bw + 2):
            x0 = c * bw + off; tone = 0.82 + 0.3 * rng.random()
            xa, xb = max(x0, 0), max(min(x0 + bw, W), 0)
            img[r*bh:min((r+1)*bh, H), xa:xb] = rgb(176, 98, 74) * tone; hm[r*bh:min((r+1)*bh, H), xa:xb] = 0.8
            img[r*bh:r*bh+2, :] = rgb(205, 195, 180); hm[r*bh:r*bh+2, :] = 0
            if xa < xb: img[r*bh:min((r+1)*bh, H), xa:xa+2] = rgb(205, 195, 180); hm[r*bh:min((r+1)*bh, H), xa:xa+2] = 0
    img *= (0.9 + 0.2 * n[..., None]); img = img / img.max() * 0.98
    a = np.zeros((H, W)); window(img, a, hm, 180, 332, 108, 262, div=(1, 1), grille=True)
    out("facade_brick.png", img, a, hm, 5.0)

def facade_modern():
    img, hm = plaster(14, (226, 226, 224)); a = np.zeros((H, W))
    y0, y1 = 90, 296
    img[y0:y1, :] = glass(y1-y0, W); hm[y0:y1, :] = 0.15
    for k in range(0, W, 128):
        img[y0:y1, k:k+6] = rgb(200, 200, 200); hm[y0:y1, k:k+6] = 0.9
    img[y0-6:y0+6, :] = rgb(200, 200, 200); img[y1-6:y1+6, :] = rgb(200, 200, 200)
    hm[y0-6:y0+6, :] = 0.9; hm[y1-6:y1+6, :] = 0.9
    a[y0+6:y1-6, :] = 1.0
    for k in range(0, W, 128): a[:, k:k+6] = 0
    out("facade_modern.png", img, a, hm)

def facade_door():       # planta baja de casa: puerta + ventana con reja
    img, hm = plaster(16, (232, 228, 218), streaks=False); a = np.zeros((H, W))
    img[60:H-5, 50:190] = rgb(246, 246, 242); hm[60:H-5, 50:190] = 0.8       # marco puerta
    img[74:H-5, 62:178] = rgb(98, 62, 38); hm[74:H-5, 62:178] = 0.3
    for x in range(76, 178, 28): img[74:H-5, x:x+3] = rgb(70, 42, 26); hm[74:H-5, x:x+3] = 0.15
    img[210:222, 152:166] = rgb(210, 180, 80)                                   # manija
    window(img, a, hm, 290, 440, 140, 270, div=(2, 1), grille=True)
    img[H-18:, :] *= 0.75
    out("facade_door.png", img, a, hm)

def facade_garage():     # porton metalico
    img, hm = plaster(17, (232, 228, 218), streaks=False); a = np.zeros((H, W))
    img[60:H-4, 40:W-40] = rgb(246, 246, 242); hm[60:H-4, 40:W-40] = 0.8
    ys = np.arange(H - 4 - 76)[:, None]
    panel = rgb(86, 110, 128)[None, None, :] * (0.78 + 0.22 * (np.sin(ys * 0.62) * 0.5 + 0.5))[..., None]
    img[76:H-4, 56:W-56] = np.broadcast_to(panel, (H-4-76, W-112, 3)); hm[76:H-4, 56:W-56] = (np.sin(ys * 0.62) * 0.5 + 0.5) * 0.5 + 0.2
    img[250:262, 240:272] = rgb(200, 200, 205)
    out("facade_garage.png", img, a, hm)

def shopfront():
    img = np.ones((H, W, 3)) * rgb(238, 234, 226)[None, None, :]; hm = np.ones((H, W)) * 0.5; a = np.zeros((H, W))
    sign = 90
    img[:sign] = rgb(250, 250, 250); hm[:sign] = 0.7
    img[sign-6:sign] = rgb(80, 80, 80); hm[sign-6:sign] = 0.9
    ys = np.arange(H - sign)[:, None]
    stripe = 0.55 + 0.25 * (np.sin(ys * 0.52) * 0.5 + 0.5)
    img[sign:] = rgb(150, 154, 158)[None, None, :] * stripe[..., None]
    hm[sign:] = (np.sin(ys * 0.52) * 0.5 + 0.5)[:, :1] * 0.6 + 0.2
    img[sign:sign+12] *= 0.55; hm[sign:sign+12] = 0.85
    img[-12:] = rgb(110, 108, 104)
    img[sign+26:H-12, 50:190] = rgb(56, 76, 68); hm[sign+26:H-12, 50:190] = 0.35      # puerta vidriera
    for e in ((50, 58), (182, 190)): img[sign+26:H-12, e[0]:e[1]] = rgb(235, 235, 230); hm[sign+26:H-12, e[0]:e[1]] = 0.8
    img[sign+26:sign+36, 50:190] = rgb(235, 235, 230)
    out("shopfront.png", img, a, hm)

def foliage(n=256):
    a = fbm(n, beta=1.6, seed=31); b = rng.random((n, n))
    img = colorize(a, rgb(34, 70, 28), rgb(112, 150, 60)) * (0.8 + 0.4 * b[..., None])
    leaves = (b > 0.9)[..., None] * 0.15
    save("foliage.png", np.clip(img + leaves, 0, 1)); save_normal("foliage_n.png", blur(b * 0.6 + a * 0.4), 3.0)

for fn in (asphalt, sidewalk, paver, grass, ground, dirt, concrete, roof_teja, facade_plain, facade_plain2,
           facade_brick, facade_modern, facade_door, facade_garage, shopfront, foliage):
    fn(); print("ok", fn.__name__)
