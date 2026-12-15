#!/usr/bin/env python3
"""Texturas para el estilo de Nueva Aranda (fotos de Street View): concreto, ladrillo a la vista, repello, rejas, persianas, zinc.
Uso: python make_textures_na.py     (escribe en ../textures/, con su normal map X_n.png)
En las fachadas el ALPHA marca los vidrios. Las 'plaster_*' son casi blancas: el juego les aplica el color de pintura."""
import os, numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "textures")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(2026)

def fbm(h, w=None, beta=2.0, seed=None):
    w = w or h
    r = np.random.default_rng(seed) if seed is not None else rng
    F = np.fft.fft2(r.standard_normal((h, w)))
    fy = np.fft.fftfreq(h)[:, None]; fx = np.fft.fftfreq(w)[None, :]
    f = np.sqrt(fx * fx + fy * fy); f[0, 0] = 1.0
    F = F / (f ** (beta / 2.0)); F[0, 0] = 0
    o = np.real(np.fft.ifft2(F))
    return (o - o.min()) / (o.max() - o.min() + 1e-9)

def save(name, arr):
    a = np.clip(arr, 0, 1)
    Image.fromarray((a * 255).astype(np.uint8), "RGBA" if a.shape[2] == 4 else "RGB").save(os.path.join(OUT, name))

def save_normal(name, height, strength=3.0):
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 0.5
    gy = (np.roll(height, 1, 0) - np.roll(height, -1, 0)) * 0.5
    n = np.dstack([-gx * strength, -gy * strength, np.ones_like(height)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    save(name, n * 0.5 + 0.5)

def col(*c): return np.array(c, float) / 255.0

# ============================================================ concreto de calle (losas ~4 x 5 m)
def road_concrete(n=1024):
    base = fbm(n, beta=2.4, seed=5) * 0.5 + fbm(n, beta=1.2, seed=6) * 0.3 + fbm(n, beta=0.5, seed=7) * 0.2
    c0, c1 = col(168, 165, 157), col(208, 204, 194)
    img = c0 + (c1 - c0) * base[..., None]
    h = fbm(n, beta=1.6, seed=8) * 0.3
    # losas: tile = 8 m  ->  2 x 2 losas de 4 m ; juntas finas con ligero desfase de tono
    slab = np.zeros((n, n))
    for i in range(2):
        for j in range(2):
            t = (rng.random() - 0.5) * 0.09
            slab[i * n // 2:(i + 1) * n // 2, j * n // 2:(j + 1) * n // 2] = t
    img += slab[..., None]
    k = max(2, n // 256)
    for pos in (0, n // 2):
        img[pos:pos + k, :] *= 0.55; img[:, pos:pos + k] *= 0.55
        h[pos:pos + k, :] -= 0.5; h[:, pos:pos + k] -= 0.5
    # huellas de llantas (dos franjas) mas oscuras / manchas de aceite
    ys = np.arange(n)[None, :]
    for cx in (0.3, 0.7):
        w = np.exp(-((ys / n - cx) / 0.06) ** 2)
        img *= (1 - 0.10 * w[..., None])
    for _ in range(14):
        x, y = rng.integers(0, n, 2); r = rng.integers(10, 40)
        yy, xx = np.ogrid[:n, :n]
        m = np.exp(-(((xx - x) ** 2 + (yy - y) ** 2) / (r * r)))
        img *= (1 - 0.18 * m[..., None])
    im = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8))
    d = ImageDraw.Draw(im, "RGBA")
    for _ in range(26):    # grietas
        x, y = rng.integers(0, n, 2); pts = [(x, y)]
        for _ in range(rng.integers(5, 14)):
            x += rng.integers(-18, 19); y += rng.integers(-18, 19); pts.append((x, y))
        d.line(pts, fill=(40, 38, 35, 170), width=1)
    for _ in range(5):     # parches de asfalto
        x, y = rng.integers(0, n - 200, 2); w, hh = rng.integers(60, 200, 2)
        d.rectangle([x, y, x + w, y + hh], fill=(120, 120, 120, 22))
    a = np.asarray(im).astype(float) / 255.0
    save("road_concrete.png", a)
    save_normal("road_concrete_n.png", h + fbm(n, beta=0.9, seed=9) * 0.15, 4.0)

def sidewalk_conc(n=512):
    base = fbm(n, beta=2.2, seed=11) * 0.6 + fbm(n, beta=1.0, seed=12) * 0.4
    img = col(150, 147, 140) + (col(190, 186, 176) - col(150, 147, 140)) * base[..., None]
    h = fbm(n, beta=1.4, seed=13) * 0.25
    for pos in (0, n // 3, 2 * n // 3):
        img[:, pos:pos + 2] *= 0.6; h[:, pos:pos + 2] -= 0.4
    img[0:2, :] *= 0.6; h[0:2, :] -= 0.4
    save("sidewalk_conc.png", img); save_normal("sidewalk_conc_n.png", h, 3.0)

def curb(n=256):
    base = fbm(n, beta=2.0, seed=14)
    img = col(165, 162, 154) + (col(200, 197, 188) - col(165, 162, 154)) * base[..., None]
    save("curb.png", img)

def grass2(n=1024):
    a = fbm(n, beta=2.6, seed=21); b = fbm(n, beta=1.2, seed=22); c = fbm(n, beta=0.6, seed=23)
    img = col(78, 104, 48) * (1 - a[..., None]) + col(112, 134, 58) * a[..., None]
    dry = np.clip((b - 0.45) * 3.2, 0, 1)[..., None]
    img = img * (1 - 0.55 * dry) + col(150, 140, 70) * 0.55 * dry          # pasto seco amarillento
    bare = np.clip((c - 0.62) * 3.5, 0, 1)[..., None]
    img = img * (1 - 0.7 * bare) + col(112, 90, 62) * 0.7 * bare           # tierra pelada
    blades = rng.random((n, n))[..., None] * 0.14
    img = img * (0.9 + blades)
    save("grass2.png", img); save_normal("grass2_n.png", fbm(n, beta=0.9, seed=24) * 0.6 + rng.random((n, n)) * 0.2, 2.5)

def dirt2(n=512):
    a = fbm(n, beta=2.2, seed=31); b = fbm(n, beta=1.0, seed=32)
    img = col(122, 96, 68) + (col(166, 136, 100) - col(122, 96, 68)) * a[..., None]
    img *= (0.85 + 0.3 * b[..., None])
    pebbles = rng.random((n, n)) > 0.992
    img[pebbles] = col(190, 180, 165)
    save("dirt2.png", img); save_normal("dirt2_n.png", a * 0.6 + rng.random((n, n)) * 0.3, 3.0)

# ============================================================ fachadas (1 piso = 4 m x 3 m)
W, H = 768, 576   # 192 px por metro

def new_tile(color, noise=0.05, seed=0):
    a = fbm(H, W, beta=2.4, seed=seed) * 0.6 + fbm(H, W, beta=1.0, seed=seed + 50) * 0.4
    img = np.ones((H, W, 3)) * color + (a[..., None] - 0.5) * noise * 2
    return img, np.zeros((H, W)), np.zeros((H, W)) + 0.5   # rgb, alpha(glass), height

def stains(img, h, strength=0.25, seed=0):
    # humedad abajo + manchas verticales por escurrimiento
    ys = np.linspace(0, 1, H)[:, None]
    bottom = np.clip((ys - 0.82) / 0.18, 0, 1)
    img *= (1 - 0.30 * bottom[..., None])
    top = np.clip((0.10 - ys) / 0.10, 0, 1)
    img *= (1 - 0.10 * top[..., None])
    streak = fbm(H, W, beta=3.0, seed=seed + 7)
    streak = np.convolve(np.zeros(1), np.zeros(1)) if False else streak
    sv = np.mean(fbm(8, W, beta=1.5, seed=seed + 8), axis=0)
    sv = (sv - sv.min()) / (sv.max() - sv.min() + 1e-9)
    m = (sv[None, :] > 0.62) * np.clip(ys * 1.2, 0, 1)
    img *= (1 - strength * 0.5 * m[..., None])
    return img

def px(m): return int(m * 192)

def window(img, al, h, x, y, w, hh, grille=True, frame=(245, 245, 240), glass=(60, 82, 104), sill=True):
    """x,y,w,hh en metros dentro del tile (y desde arriba)."""
    X0, Y0, X1, Y1 = px(x), px(y), px(x + w), px(y + hh)
    f = px(0.07)
    img[Y0:Y1, X0:X1] = col(*frame)
    h[Y0:Y1, X0:X1] = 0.7
    gx0, gy0, gx1, gy1 = X0 + f, Y0 + f, X1 - f, Y1 - f
    g = np.linspace(0, 1, gy1 - gy0)[:, None, None]
    gl = col(*glass) * (0.8 + 0.5 * (1 - g)) + col(150, 175, 195) * 0.15 * (1 - g)
    img[gy0:gy1, gx0:gx1] = gl
    al[gy0:gy1, gx0:gx1] = 1.0
    h[gy0:gy1, gx0:gx1] = 0.2
    # division central
    cx = (gx0 + gx1) // 2
    img[gy0:gy1, cx - 2:cx + 2] = col(*frame); al[gy0:gy1, cx - 2:cx + 2] = 0
    if grille:   # reja de hierro (barras verticales + 2 travesanos)
        bar = col(30, 30, 32) if frame[0] > 200 else col(235, 235, 232)
        n = max(4, int(w / 0.12))
        for i in range(1, n):
            xx = gx0 + int((gx1 - gx0) * i / n)
            img[gy0:gy1, xx - 1:xx + 2] = bar; al[gy0:gy1, xx - 1:xx + 2] = 0; h[gy0:gy1, xx - 1:xx + 2] = 0.95
        for yy in (gy0 + (gy1 - gy0) // 3, gy0 + 2 * (gy1 - gy0) // 3):
            img[yy - 1:yy + 2, gx0:gx1] = bar; al[yy - 1:yy + 2, gx0:gx1] = 0
    if sill:
        img[Y1:Y1 + px(0.07), X0 - px(0.05):X1 + px(0.05)] = col(170, 168, 160)
        h[Y1:Y1 + px(0.07), X0 - px(0.05):X1 + px(0.05)] = 0.8

def finish(name, img, al, h, rough_noise=0.0):
    a = np.dstack([np.clip(img, 0, 1), al])
    save(name, a)
    save_normal(name.replace(".png", "_n.png"), h + fbm(H, W, beta=1.2, seed=3) * 0.1, 3.0)

def brick_surface(seed=0, tone=1.0):
    img = np.zeros((H, W, 3)); h = np.zeros((H, W))
    bh, bw, m = 15, 46, 4         # ladrillo + junta (px)
    mortar = col(150, 146, 136)
    img[:] = mortar; h[:] = 0.2
    r = np.random.default_rng(seed)
    row = 0; y = 0
    while y < H:
        off = (bw + m) // 2 if row % 2 else 0
        x = -off
        while x < W:
            c = col(150, 66, 42) * (0.82 + 0.4 * r.random()) * tone
            if r.random() < 0.12: c = col(172, 96, 62) * (0.9 + 0.2 * r.random()) * tone
            if r.random() < 0.07: c = col(110, 52, 38) * tone
            x0, x1 = max(0, x), min(W, x + bw); y0, y1 = y, min(H, y + bh)
            if x1 > x0:
                img[y0:y1, x0:x1] = c; h[y0:y1, x0:x1] = 0.75 + 0.1 * r.random()
            x += bw + m
        y += bh + m; row += 1
    n = fbm(H, W, beta=2.0, seed=seed + 1)
    img *= (0.85 + 0.3 * n[..., None])
    # eflorescencia / salitre y mugre
    ys = np.linspace(0, 1, H)[:, None]
    salt = np.clip((fbm(H, W, beta=2.5, seed=seed + 2) - 0.62) * 4, 0, 1) * np.clip(1 - ys * 1.1, 0, 1)
    img = img * (1 - 0.35 * salt[..., None]) + col(205, 200, 190) * 0.35 * salt[..., None]
    img *= (1 - 0.28 * np.clip((ys - 0.8) / 0.2, 0, 1)[..., None])
    return img, h

def tex_brick_win():
    img, h = brick_surface(1)
    al = np.zeros((H, W))
    window(img, al, h, 1.2, 0.8, 1.6, 1.3, grille=True, frame=(40, 40, 44), glass=(55, 75, 95))
    finish("brick_win.png", img, al, h)

def tex_brick_blank():
    img, h = brick_surface(2)
    finish("brick_blank.png", img, np.zeros((H, W)), h)

def tex_brick_win_small():
    img, h = brick_surface(3)
    al = np.zeros((H, W))
    window(img, al, h, 0.5, 1.0, 0.9, 0.9, grille=True, frame=(235, 235, 230))
    window(img, al, h, 2.6, 0.8, 1.2, 1.2, grille=True, frame=(235, 235, 230))
    finish("brick_win2.png", img, al, h)

def plaster(seed, win=None, balcony=False):
    img, al, h = new_tile(col(236, 234, 228), 0.04, seed)
    img = stains(img, h, 0.3, seed)
    # repello descascarado: parches grises
    p = np.clip((fbm(H, W, beta=2.8, seed=seed + 9) - 0.70) * 5, 0, 1)
    img = img * (1 - 0.5 * p[..., None]) + col(160, 158, 150) * 0.5 * p[..., None]
    h = h - p * 0.15
    img[:px(0.12), :] *= 0.93
    return img, al, h

def tex_plaster_win():
    img, al, h = plaster(41)
    window(img, al, h, 0.9, 0.7, 1.0, 1.4, True, (250, 250, 248))
    window(img, al, h, 2.3, 0.7, 1.0, 1.4, True, (250, 250, 248))
    finish("plaster_win.png", img, al, h)

def tex_plaster_bigwin():
    img, al, h = plaster(42)
    window(img, al, h, 0.5, 0.55, 3.0, 1.6, True, (250, 250, 248), glass=(70, 92, 112))
    finish("plaster_bigwin.png", img, al, h)

def tex_plaster_blank():
    img, al, h = plaster(43)
    finish("plaster_blank.png", img, al, h)

def tex_plaster_balcony():
    img, al, h = plaster(44)
    window(img, al, h, 1.1, 0.35, 1.8, 2.1, False, (250, 250, 248), glass=(60, 84, 104), sill=False)
    # baranda de hierro
    bar = col(32, 32, 36)
    y0, y1 = px(1.85), px(2.95)
    x0, x1 = px(0.5), px(3.5)
    img[y0:y0 + 6, x0:x1] = bar; img[y1 - 6:y1, x0:x1] = bar
    for i in range(0, x1 - x0, 14):
        img[y0:y1, x0 + i:x0 + i + 3] = bar
    h[y0:y1, x0:x1] = 0.9
    finish("plaster_balcony.png", img, al, h)

def tex_block():
    # bloque de cemento sin repello
    img = np.zeros((H, W, 3)); h = np.zeros((H, W)); img[:] = col(120, 118, 112)
    bh, bw, m = 36, 76, 4
    y = 0; row = 0
    while y < H:
        x = -(bw // 2 if row % 2 else 0)
        while x < W:
            c = col(158, 156, 148) * (0.85 + 0.25 * rng.random())
            x0, x1 = max(0, x), min(W, x + bw - m)
            if x1 > x0:
                img[y:y + bh - m, x0:x1] = c; h[y:y + bh - m, x0:x1] = 0.7
            x += bw
        y += bh; row += 1
    img *= (0.88 + 0.25 * fbm(H, W, beta=2.2, seed=61)[..., None])
    img = stains(img, h, 0.3, 61)
    finish("block_blank.png", img, np.zeros((H, W)), h)

# ---- planta baja
def ground_base(seed):
    img, al, h = plaster(seed)
    return img, al, h

def tex_g_garage():
    img, al, h = ground_base(51)
    x0, y0, x1, y1 = px(0.5), px(0.35), px(3.5), H - px(0.02)
    img[y0:y1, x0:x1] = col(90, 125, 98)          # persiana verde
    for yy in range(y0, y1, 5):
        img[yy:yy + 2, x0:x1] *= 0.72
    img[y0:y0 + px(0.1), x0:x1] = col(60, 60, 62)
    img[y0:y1, x0:x0 + px(0.07)] = col(230, 228, 220); img[y0:y1, x1 - px(0.07):x1] = col(230, 228, 220)
    img[(y0 + y1) // 2 + 20:(y0 + y1) // 2 + 30, (x0 + x1) // 2 - 12:(x0 + x1) // 2 + 12] = col(40, 40, 40)
    h[y0:y1, x0:x1] = 0.45
    finish("g_garage.png", img, al, h)

def tex_g_garage_wood():
    img, al, h = ground_base(52)
    x0, y0, x1, y1 = px(0.6), px(0.45), px(3.4), H - px(0.02)
    for i, xx in enumerate(range(x0, x1, 10)):
        img[y0:y1, xx:xx + 10] = col(130, 92, 50) * (0.8 + 0.3 * rng.random())
    img[y0:y1, (x0 + x1) // 2 - 2:(x0 + x1) // 2 + 2] = col(30, 22, 12)
    img[y0:y0 + 8, x0:x1] = col(70, 50, 30)
    h[y0:y1, x0:x1] = 0.5
    finish("g_garage_wood.png", img, al, h)

def tex_g_door():
    img, al, h = ground_base(53)
    x0, y0, x1, y1 = px(0.6), px(0.5), px(1.6), H - px(0.02)
    img[y0:y1, x0:x1] = col(80, 84, 90)           # puerta metalica
    for i in range(x0 + 12, x1, 24): img[y0:y1, i:i + 3] *= 0.7
    img[(y0 + y1) // 2:(y0 + y1) // 2 + 14, x1 - 24:x1 - 12] = col(210, 190, 80)
    img[y0:y1, x0 - 6:x0] = col(235, 232, 225); img[y0:y1, x1:x1 + 6] = col(235, 232, 225)
    window(img, al, h, 2.2, 1.0, 1.3, 1.1, True, (250, 250, 248))
    finish("g_door.png", img, al, h)

def tex_g_shop():
    img, al, h = ground_base(54)
    # local con vitrina y persiana enrollable arriba de la puerta; la franja superior es el letrero (tintada)
    img[:px(0.55), :] = col(255, 255, 255)
    img[px(0.55):px(0.62), :] = col(40, 40, 40)
    x0, y0, x1, y1 = px(0.3), px(0.75), px(3.7), H - px(0.02)
    img[y0:y1, x0:x1] = col(55, 70, 85); al[y0:y1, x0:x1] = 0.0
    gx0, gx1 = px(0.4), px(2.5)
    g = np.linspace(0, 1, y1 - y0)[:, None, None]
    img[y0 + 10:y1 - 40, gx0:gx1] = col(70, 92, 110) * (0.8 + 0.4 * (1 - g[10:-40]))
    al[y0 + 10:y1 - 40, gx0:gx1] = 1.0
    img[y0:y1, px(2.6):x1] = col(95, 98, 102)     # persiana gris cerrada
    for yy in range(y0, y1, 5): img[yy:yy + 2, px(2.6):x1] *= 0.7
    finish("g_shop.png", img, al, h)

def tex_g_shop_open():
    img, al, h = ground_base(55)
    img[:px(0.55), :] = col(255, 255, 255)
    img[px(0.55):px(0.62), :] = col(40, 40, 40)
    x0, y0, x1, y1 = px(0.25), px(0.75), px(3.75), H - px(0.02)
    img[y0:y1, x0:x1] = col(35, 33, 32)           # local abierto, oscuro
    # mercancia
    for i in range(6):
        xx = x0 + 10 + int(rng.random() * (x1 - x0 - 50)); yy = y0 + 30 + int(rng.random() * (y1 - y0 - 90))
        img[yy:yy + 28, xx:xx + 36] = col(*(rng.integers(70, 150, 3)))
    finish("g_shop_open.png", img, al, h)

def tex_corrugated():
    # pared de lamina ondulada (se tiñe: azul, blanca...)
    img = np.ones((H, W, 3)) * col(235, 235, 235)
    xs = np.arange(W)[None, :]
    wave = 0.5 + 0.5 * np.sin(xs / 192.0 * 4 * np.pi * 2)
    h = np.repeat(wave, H, axis=0)
    img *= (0.82 + 0.25 * wave[..., None])
    img *= (0.9 + 0.2 * fbm(H, W, beta=2.2, seed=71)[..., None])
    rust = np.clip((fbm(H, W, beta=2.6, seed=72) - 0.68) * 4, 0, 1)
    img = img * (1 - 0.4 * rust[..., None]) + col(150, 90, 50) * 0.4 * rust[..., None]
    finish("corrugated.png", img, np.zeros((H, W)), h)

def tex_wall_white_blue():
    # muro largo blanco con zocalo azul (Cra 28A)
    img, al, h = plaster(81)
    img[px(2.35):, :] = col(215, 225, 245) * np.array([0.35, 0.55, 1.0])    # zocalo azul
    img[px(2.3):px(2.35), :] *= 0.8
    finish("wall_whiteblue.png", img, al, h)

# ============================================================ techos
def roof_zinc(n=512):
    xs = np.arange(n)[None, :]
    wave = 0.5 + 0.5 * np.sin(xs / n * 2 * np.pi * 8)
    base = np.repeat(wave, n, axis=0)
    img = col(150, 152, 150)[None, None, :] * (0.78 + 0.3 * base[..., None])
    img *= (0.88 + 0.25 * fbm(n, beta=2.4, seed=91)[..., None])
    rust = np.clip((fbm(n, beta=2.6, seed=92) - 0.66) * 4, 0, 1)
    img = img * (1 - 0.5 * rust[..., None]) + col(140, 82, 46) * 0.5 * rust[..., None]
    save("roof_zinc.png", img); save_normal("roof_zinc_n.png", base * 0.8 + fbm(n, beta=1.2, seed=93) * 0.1, 4.0)

def roof_slab(n=512):
    base = fbm(n, beta=2.4, seed=95)
    img = col(128, 126, 120) + (col(165, 162, 154) - col(128, 126, 120)) * base[..., None]
    tar = np.clip((fbm(n, beta=2.0, seed=96) - 0.6) * 3, 0, 1)
    img = img * (1 - 0.5 * tar[..., None]) + col(50, 48, 46) * 0.5 * tar[..., None]
    save("roof_slab.png", img); save_normal("roof_slab_n.png", base * 0.4, 2.0)

if __name__ == "__main__":
    for f in (road_concrete, sidewalk_conc, curb, grass2, dirt2, roof_zinc, roof_slab,
              tex_brick_win, tex_brick_blank, tex_brick_win_small, tex_plaster_win, tex_plaster_bigwin,
              tex_plaster_blank, tex_plaster_balcony, tex_block, tex_g_garage, tex_g_garage_wood, tex_g_door,
              tex_g_shop, tex_g_shop_open, tex_corrugated, tex_wall_white_blue):
        f(); print("ok", f.__name__)
