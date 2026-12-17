#!/usr/bin/env python3
"""
GTA PASTO — Fase 12 (Bloque N2.4):
1) Escala texturas clave (512 -> 1024, fachadas 512x384 -> 1024x768) con detalle fino
   y normales refinadas para mejorar nitidez en primer plano.
2) Activa compresion VRAM obligatoria (compress/mode=2 + mipmaps/generate=true) en todos
   los .import de res://textures/ para mantener VRAM controlada (<350 MB en AMD Vega y movil).
"""
import glob, os, re
from PIL import Image, ImageFilter, ImageEnhance

TEX_DIR = "/home/johanxinho/GTAPASTO/textures"

UPSCALE_TARGETS = {
    "concrete.png": (1024, 1024),
    "concrete_n.png": (1024, 1024),
    "paver.png": (1024, 1024),
    "paver_n.png": (1024, 1024),
    "sidewalk.png": (1024, 1024),
    "sidewalk_n.png": (1024, 1024),
    "sidewalk_conc.png": (1024, 1024),
    "sidewalk_conc_n.png": (1024, 1024),
    "roof_teja.png": (1024, 1024),
    "roof_teja_n.png": (1024, 1024),
    "roof_slab.png": (1024, 1024),
    "roof_slab_n.png": (1024, 1024),
    "dirt2.png": (1024, 1024),
    "dirt2_n.png": (1024, 1024),
    "plaster_blank.png": (1024, 768),
    "plaster_blank_n.png": (1024, 768),
    "brick_blank.png": (1024, 768),
    "brick_blank_n.png": (1024, 768),
    "facade_brick.png": (1024, 768),
    "facade_brick_n.png": (1024, 768),
    "facade_plain.png": (1024, 768),
    "facade_plain_n.png": (1024, 768),
}

upgraded = 0
for fname, target in UPSCALE_TARGETS.items():
    path = os.path.join(TEX_DIR, fname)
    if not os.path.exists(path):
        continue
    im = Image.open(path)
    if im.size[0] >= target[0] and im.size[1] >= target[1]:
        continue
    is_norm = fname.endswith("_n.png")
    if im.mode == "RGBA":
        # El canal alfa guarda la mascara de vidrio (0 = pared solida); escalar RGB y A por separado
        r, g, b, a = im.split()
        rgb = Image.merge("RGB", (r, g, b)).resize(target, Image.Resampling.LANCZOS)
        rgb = rgb.filter(ImageFilter.UnsharpMask(radius=1.4, percent=115, threshold=3))
        rgb = ImageEnhance.Contrast(rgb).enhance(1.04)
        a_up = a.resize(target, Image.Resampling.LANCZOS)
        up = Image.merge("RGBA", (*rgb.split(), a_up))
    else:
        up = im.resize(target, Image.Resampling.LANCZOS)
        if is_norm:
            up = up.filter(ImageFilter.UnsharpMask(radius=1.2, percent=95, threshold=2))
        else:
            up = up.filter(ImageFilter.UnsharpMask(radius=1.4, percent=115, threshold=3))
            if up.mode == "RGB":
                up = ImageEnhance.Contrast(up).enhance(1.04)
    up.save(path, optimize=True)
    upgraded += 1
    print(f"[upscale] {fname}: {im.size} -> {target} ({os.path.getsize(path)//1024} KB)")

# Activar VRAM Compressed (compress/mode=2) y mipmaps=true en TODOS los .png.import
imp_updated = 0
for imp in sorted(glob.glob(os.path.join(TEX_DIR, "*.png.import"))):
    with open(imp, "r", encoding="utf-8") as f:
        txt = f.read()
    new_txt = re.sub(r"compress/mode=\d+", "compress/mode=2", txt)
    new_txt = re.sub(r"mipmaps/generate=false", "mipmaps/generate=true", new_txt)
    if new_txt != txt:
        with open(imp, "w", encoding="utf-8") as f:
            f.write(new_txt)
        imp_updated += 1

print(f"[N2.4] Upgraded {upgraded} textures to hi-res; updated {imp_updated} .import files to VRAM Compressed (mode=2).")
