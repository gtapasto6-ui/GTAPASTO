# GTA PASTO — Guía de Identidad y Branding (`johan-kenneth productions`)

## 1. Filosofía Visual

La identidad visual de **GTA PASTO** (Fase 13) combina **minimalismo editorial de producto comercial (estética Apple Dark)** con un acento propio de San Juan de Pasto: **Naranja Pastuso (`#E85D2C`)**, inspirado en los tejados andinos, la luz de atardecer sobre el Volcán Galeras y la cerámica tradicional nariñense.

- **Estudio / Productora:** `johan-kenneth productions`
- **Escena principal de arranque (`project.godot`):** `res://scenes/startup_splash.tscn` → `res://scenes/main_menu.tscn` → `res://main.tscn`
- **Compatibilidad automatizada:** el paso `--shot=` o `--direct-world` salta la pantalla de arranque directamente a `res://main.tscn` para pruebas y CI sin alterar la experiencia del jugador.

## 2. Paleta de Color Oficial (`scripts/ui_theme.gd`)

| Token (`UITheme`) | Hex | RGBA | Uso principal |
|---|---|---|---|
| `COL_BG` | `#0A0A0B` | `(0.039, 0.039, 0.043, 1.0)` | Fondos profundos, arranque negro puro |
| `COL_PANEL` | `#181A1E` @ 88% | `(0.095, 0.102, 0.118, 0.88)` | Paneles de pausa, mapa, ajustes, HUD |
| `COL_CARD` | `#22252A` @ 92% | `(0.135, 0.145, 0.165, 0.92)` | Tarjetas secundarias e inventario |
| `COL_TEXT` | `#FAFAFA` | `(0.98, 0.98, 0.98, 1.0)` | Tipografía principal |
| `COL_TEXT_SEC` | `#949BA8` | `(0.58, 0.61, 0.66, 1.0)` | Subtítulos, metadatos, pistas |
| `COL_ACCENT` | `#E85D2C` | `(0.91, 0.365, 0.173, 1.0)` | **Naranja Pastuso**: CTAs, barra de carga, ruta GPS activa, acento de marca |
| `COL_SUCCESS` | `#38A169` | `(0.22, 0.631, 0.412, 1.0)` | Salud, efectivo, guardado exitoso |
| `COL_DANGER` | `#E53E3E` | `(0.898, 0.243, 0.243, 1.0)` | Alertas, vida crítica, estrellas activas |
| `COL_GOLD` | `#FACC42` | `(0.98, 0.80, 0.26, 1.0)` | Misiones activas, marcadores propios (`⚑`), avisos |

## 3. Tipografía (`assets/fonts/`)

| Archivo | Licencia | Uso |
|---|---|---|
| `assets/fonts/NotoSans-Regular.ttf` | SIL OFL | Cuerpo de texto, descripciones, tooltips, subtítulos |
| `assets/fonts/NotoSans-Bold.ttf` | SIL OFL | Títulos editoriales, encabezados de menús, botones CTA |
| `assets/fonts/DejaVuSansMono-Bold.ttf` | Bitstream Vera / Public Domain | Numerales tabulares: reloj, dinero, velocidad (`km/h`), porcentajes y coordenadas |

## 4. Activos Gráficos y Sonoros de Marca

Generados de forma determinista y offline por `tools/generate_branding_assets.py`:

- `assets/branding/jk_logo.svg` — Logotipo vectorial maestro (monograma circular **JK** con punto en Naranja Pastuso + wordmark `johan-kenneth` + tracking amplio `PRODUCTIONS`).
- `assets/branding/jk_logo.png` — Raster 4K (`3840×2160`) con fondo transparente.
- `assets/branding/jk_logo_dark.png` — Variante 4K sobre negro puro (`#000000`).
- `assets/branding/jk_logo_light.png` — Variante 4K sobre blanco hueso (`#FAFAFA`).
- `assets/branding/jk_monogram.svg` y `assets/branding/jk_monogram.png` (`512×512`) — Sello compacto para esquinas y marcas de agua.
- `assets/audio/branding/startup_chime.ogg` — Acorde armónico original en Do mayor (`C4–E4–G4–C5` con decaimiento suave) sintetizado offline y codificado con `ffmpeg`.

## 5. Presencia en el Juego

1. **Pantalla de Arranque (`scenes/startup_splash.tscn` / `scripts/startup_splash.gd`):**
   - `3,8 s` en escritorio (`2,1 s` en Android): fondo `#000000`, fade-in + escala `0.94 → 1.00`, pulso sutil, chime armónico y salto inmediato al pulsar cualquier tecla/clic/toque.
   - Evidencia: `docs/evidence/phase13_p1/p1_01..04.png` y `docs/evidence/phase13_p1/startup_splash.mp4`.
2. **Menú Principal (`scenes/main_menu.tscn` / `scripts/main_menu.gd`):**
   - Fotografía real de Plaza de Nariño al atardecer con efecto Ken Burns + parallax del ratón, navegación editorial izquierda y sello discreto `johan-kenneth PRODUCTIONS (JK)` en la esquina inferior derecha.
   - Evidencia: `docs/evidence/phase13_p1/p1_05_main_menu.png`, `p1_06_main_menu_credits.png`.
3. **Pantallas de Carga (`scripts/loading_screen.gd`) y Pausa (`scripts/pause_menu.gd`):**
   - Sello `jk_monogram.png` + `johan-kenneth PRODUCTIONS` en esquina discreta sin competir con el contenido principal.
