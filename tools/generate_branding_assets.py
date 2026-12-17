#!/usr/bin/env python3
"""
GTA PASTO — Fase 13 (Bloque P1):
Genera el branding oficial minimalista estilo Apple de "johan-kenneth productions":
  - assets/branding/jk_logo.svg (vectorial maestro)
  - assets/branding/jk_logo.png (4K transparente para fondo oscuro)
  - assets/branding/jk_logo_dark.png (4K fondo negro #000000)
  - assets/branding/jk_logo_light.png (4K fondo blanco hueso #FAFAFA)
  - assets/branding/jk_monogram.png (512x512 transparente para marca de agua / icono)
  - assets/audio/branding/startup_chime.ogg (sonido armonico original libre de derechos)
  - Copia fuentes libres NotoSans + DejaVuSansMono a assets/fonts/
"""
import math, os, shutil, struct, subprocess, wave

ROOT = "/home/johanxinho/GTAPASTO"
BDIR = f"{ROOT}/assets/branding"
ADIR = f"{ROOT}/assets/audio/branding"
FDIR = f"{ROOT}/assets/fonts"
os.makedirs(BDIR, exist_ok=True)
os.makedirs(ADIR, exist_ok=True)
os.makedirs(FDIR, exist_ok=True)

# 1) Copiar fuentes libres del sistema (Noto Sans OFL + DejaVu Sans Mono)
FONTS = {
    "/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf": f"{FDIR}/NotoSans-Regular.ttf",
    "/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf": f"{FDIR}/NotoSans-Bold.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf": f"{FDIR}/DejaVuSansMono-Bold.ttf",
}
for src, dst in FONTS.items():
    if os.path.exists(src) and not os.path.exists(dst):
        shutil.copy2(src, dst)
        print(f"[font] Copied {os.path.basename(dst)}")

# 2) SVG maestro minimalista estilo Apple (monograma geometrico JK + punto acento naranja pastuso #E85D2C)
def make_logo_svg(bg_fill: str, fg: str, sub_fg: str, include_bg: bool) -> str:
    bg_rect = f'<rect width="1920" height="1080" fill="{bg_fill}"/>' if include_bg else ""
    return f'''<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1920 1080" width="1920" height="1080">
  {bg_rect}
  <g transform="translate(960, 390)">
    <!-- Aro exterior fino minimalista -->
    <circle cx="0" cy="0" r="136" fill="none" stroke="{fg}" stroke-width="5.5" opacity="0.92"/>
    <!-- Arco interior sutil -->
    <path d="M -86 -86 A 122 122 0 0 1 86 -86" fill="none" stroke="{fg}" stroke-width="2" opacity="0.32"/>
    <!-- Monograma geometrico J + K -->
    <!-- Letra J estilizada -->
    <path d="M -18 -64 L -18 22 C -18 54 -40 68 -68 62" fill="none" stroke="{fg}" stroke-width="11" stroke-linecap="round" stroke-linejoin="round"/>
    <!-- Linea vertical de K -->
    <line x1="16" y1="-64" x2="16" y2="62" stroke="{fg}" stroke-width="11" stroke-linecap="round"/>
    <!-- Diagonales precisas de K -->
    <path d="M 74 -62 L 20 0 L 76 62" fill="none" stroke="{fg}" stroke-width="11" stroke-linecap="round" stroke-linejoin="round"/>
    <!-- Punto de acento Naranja Pastuso (#E85D2C) -->
    <circle cx="-18" cy="-84" r="7.5" fill="#E85D2C"/>
  </g>
  <!-- Tipografia limpia estilo Apple -->
  <text x="960" y="645" text-anchor="middle" font-family="Noto Sans, DejaVu Sans, sans-serif" font-weight="600" font-size="88" letter-spacing="3" fill="{fg}">johan-kenneth</text>
  <text x="960" y="718" text-anchor="middle" font-family="Noto Sans, DejaVu Sans, sans-serif" font-weight="400" font-size="30" letter-spacing="18" fill="{sub_fg}">PRODUCTIONS</text>
  <line x1="870" y1="752" x2="1050" y2="752" stroke="#E85D2C" stroke-width="2.5" opacity="0.85"/>
</svg>
'''

MONOGRAM_SVG = '''<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512" width="512" height="512">
  <g transform="translate(256, 256)">
    <circle cx="0" cy="0" r="218" fill="none" stroke="#FAFAFA" stroke-width="10" opacity="0.94"/>
    <path d="M -28 -104 L -28 36 C -28 88 -64 110 -110 100" fill="none" stroke="#FAFAFA" stroke-width="19" stroke-linecap="round" stroke-linejoin="round"/>
    <line x1="26" y1="-104" x2="26" y2="100" stroke="#FAFAFA" stroke-width="19" stroke-linecap="round"/>
    <path d="M 118 -100 L 32 0 L 122 100" fill="none" stroke="#FAFAFA" stroke-width="19" stroke-linecap="round" stroke-linejoin="round"/>
    <circle cx="-28" cy="-136" r="13" fill="#E85D2C"/>
  </g>
</svg>
'''

svg_master = f"{BDIR}/jk_logo.svg"
svg_dark = "/tmp/jk_logo_dark.svg"
svg_light = "/tmp/jk_logo_light.svg"
svg_mono = f"{BDIR}/jk_monogram.svg"

with open(svg_master, "w", encoding="utf-8") as f:
    f.write(make_logo_svg("#000000", "#FAFAFA", "#A0A4AC", False))
with open(svg_dark, "w", encoding="utf-8") as f:
    f.write(make_logo_svg("#000000", "#FAFAFA", "#A0A4AC", True))
with open(svg_light, "w", encoding="utf-8") as f:
    f.write(make_logo_svg("#FAFAFA", "#0A0A0A", "#5A5E66", True))
with open(svg_mono, "w", encoding="utf-8") as f:
    f.write(MONOGRAM_SVG)

# Rasterizar a 4K (3840x2160) con rsvg-convert y optimizar PNG
renders = [
    (svg_master, f"{BDIR}/jk_logo.png", 3840, 2160),
    (svg_dark, f"{BDIR}/jk_logo_dark.png", 3840, 2160),
    (svg_light, f"{BDIR}/jk_logo_light.png", 3840, 2160),
    (svg_mono, f"{BDIR}/jk_monogram.png", 512, 512),
]
for src, dst, w, h in renders:
    subprocess.run(["rsvg-convert", "-w", str(w), "-h", str(h), src, "-o", dst], check=True)
    print(f"[brand] Generated {os.path.basename(dst)} ({w}x{h}, {os.path.getsize(dst)//1024} KB)")

# 3) Sintetizar startup_chime.ogg original estilo Apple (acorde limpio Do mayor con shimmer suave)
sr = 44100
dur = 1.9
n = int(sr * dur)
wav_tmp = "/tmp/jk_startup_chime.wav"
ogg_out = f"{ADIR}/startup_chime.ogg"

# Notas armonicas: C4 (261.63), G4 (392.00), C5 (523.25), E5 (659.25) con entrada escalonada sutil
notes = [
    (261.63, 0.00, 0.28, 1.85),
    (392.00, 0.03, 0.22, 1.75),
    (523.25, 0.06, 0.24, 1.65),
    (659.25, 0.14, 0.16, 1.50),
    (1046.5, 0.16, 0.07, 1.15),
]
samples = []
for i in range(n):
    t = i / sr
    vl = 0.0
    vr = 0.0
    for idx, (freq, t0, amp, decay) in enumerate(notes):
        if t < t0:
            continue
        dt = t - t0
        atk = min(dt / 0.025, 1.0)
        env = atk * math.exp(-dt * (2.6 / decay))
        # Pequeno detune estereo para sensacion calida de sala
        s_l = math.sin(2.0 * math.pi * freq * dt) + 0.14 * math.sin(2.0 * math.pi * freq * 2.0 * dt) * math.exp(-dt * 5.0)
        s_r = math.sin(2.0 * math.pi * (freq * (1.0 + 0.0007 * (1 if idx % 2 == 0 else -1))) * dt) + 0.14 * math.sin(2.0 * math.pi * freq * 2.0 * dt) * math.exp(-dt * 5.0)
        vl += s_l * amp * env
        vr += s_r * amp * env
    # Fade-out suave en los ultimos 180 ms
    if t > dur - 0.18:
        f = max(0.0, (dur - t) / 0.18)
        vl *= f
        vr *= f
    samples.append((max(-0.95, min(0.95, vl)), max(-0.95, min(0.95, vr))))

with wave.open(wav_tmp, "w") as wf:
    wf.setnchannels(2)
    wf.setsampwidth(2)
    wf.setframerate(sr)
    raw = bytearray()
    for l, r in samples:
        raw += struct.pack("<hh", int(l * 30000), int(r * 30000))
    wf.writeframes(raw)

subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav_tmp, "-c:a", "libvorbis", "-q:a", "5", ogg_out], check=True)
print(f"[audio] Generated {os.path.basename(ogg_out)} ({os.path.getsize(ogg_out)//1024} KB)")
