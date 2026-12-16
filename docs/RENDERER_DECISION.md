# GTA PASTO — Decisión de Renderer con Evidencia (Bloque B)

## 1. Benchmark Comparativo Real (AMD Radeon Vega Integrada, `1280 × 720`, Perfil `MEDIO`)

Misma escena (`Plaza de Nariño / Centro Histórico`), misma hora (`10:30` día y `17:51` atardecer), mismo perfil gráfico (`MEDIO`), ejecutado con `tools/bench_renderer_b.gd` en Godot `4.7.2.stable.official.ed1daf0bf` (Linux Mint X11 `:0`):

| Renderer | Arranque | FPS Prom. | **1% Low** | **Frametime p95** | Draw Calls | Primitivas | VRAM Texturas | RAM Estática | Cierre limpio |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|
| **`gl_compatibility` (antes)** | `18,1 s` | `51,3 FPS` | `28,8 FPS` | `25,05 ms` | 518 | 433.602 | `197,6 MB` | `352,1 MB` | Sí (`EXIT=0`) |
| **`mobile` (Vulkan 1.4 RADV)** | `58,3 s` | `18,4 FPS` | `11,1 FPS` | `73,37 ms` | 345 | 433.790 | `291,3 MB` | `375,0 MB` | Timeout (`EXIT=124`) |
| **`gl_compatibility` (post-Bloque B)** | `20,8 s` | **`53,8 FPS`** | **`33,4 FPS`** | **`23,08 ms`** | 544 | 433.914 | **`197,6 MB`** | `352,4 MB` | Sí (`EXIT=0`) |

### Análisis de la Comparativa
- **`mobile` (Vulkan 1.4 RADV RAVEN)** entrega iluminación lineal ligeramente más suave en atardecer, pero en esta GPU integrada Vega es **2,8× más lento en FPS promedio (`18,4` vs `51,3`)**, **2,6× peor en 1% low (`11,1` vs `28,8`)**, **3,2× más lento en arranque (`58,3 s` por compilación SPIR-V)** y consume **+93,7 MB (+47 %) más VRAM** porque el hardware convierte texturas `RGB8 → RGBA8`.
- **`gl_compatibility`** es decisivamente superior en estabilidad, fluidez, memoria y compatibilidad multiplataforma (Windows, Linux y Android de gama media/baja).

## 2. Decisión Arquitectónica Final

1. **Renderer principal confirmado:** **`gl_compatibility`** para Desktop (Windows/Linux) y Android.
2. **Estrategia visual honesta (sin "Forward+ encubierto"):** En lugar de forzar efectos incompatibles, se elevó la calidad percibida de `MEDIO+` con técnicas nativas de bajo coste en `gl_compatibility`:
   - **Tonemapping ACES (`TONE_MAPPER_ACES`)** y **LUT de gradación andina (`GradientTexture1D` en `scripts/daynight.gd`)**: sombras frías andinas, medios naturales y altas luces cálidas, con hora azul/atardecer claramente más rico (verificado en capturas antes/después `/tmp/pasto_renderer_b/compat_before_*.png` vs `compat_after_*.png`).
   - **Mayor contraste luz solar vs. ambiente** y bruma atmosférica en atardecer.
   - **Sombras de contacto radiales (`CarModel.add_contact_shadow`)** bajo los vehículos para anclarlos visualmente al asfalto incluso en días nublados o perfil `BAJO/MEDIO`.

## 3. Limitaciones Reconocidas de `gl_compatibility` (Transparencia Técnica)

Para no prometer capacidades imposibles en este renderizador:
- No dispone de `SSAO`, `SSR`, `SDFGI`, `FXAA` nativo ni `Glow/Bloom` HDR lineal de `Forward+`.
- La iluminación dinámica por objeto tiene límite estricto de luces simultáneas (por eso `StreetLamps` rota dinámicamente `2–8` `SpotLight3D` alrededor del jugador).
- La sensación de profundidad se sostiene con sombras direccionales, sombras de contacto, normal maps PBR, humedad en shaders (`wet_surface.gdshader`) y color grading ACES.
