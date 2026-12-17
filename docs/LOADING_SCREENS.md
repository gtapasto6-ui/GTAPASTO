# GTA PASTO — Pantallas de Carga Cinematográficas (Estilo GTA V)

## 1. Arquitectura (`scripts/loading_screen.gd`, `scenes/loading_screen.tscn`)

El sistema reemplaza la antigua pantalla plana de carga de `scripts/world.gd` por una experiencia cinematográfica estilo **GTA V**, conectada en tiempo real a cada etapa real de `_ready()` (`5 %` → `100 %`):

- **Fotografía real del juego (`assets/loading/loading_01..12.jpg`):** 12 tomas reales capturadas dentro del mundo de 48 km² de Pasto con `tools/capture_loading_pool.gd` (perfil `MEDIO` con iluminación Fase 12) y optimizadas en JPEG progresivo calidad 85 (`87–229 KB` c/u).
- **Efecto Ken Burns y Crossfade:**
  - En escritorio (`Linux`/`Windows`): zoom suave (`1.01× → 1.09×`) con desplazamiento direccional alternado y crossfade de `1,1 s` cada `7,5 s` si la carga se prolonga.
  - En **Android (`OS.has_feature("android")`)**: fotografía estática aleatoria + barra de progreso sin sobrecarga de animaciones ni crossfades pesados.
- **Rotación editorial de datos y consejos (`TIPS`):** 12 tarjetas rotativas cada `4,2 s` con etiqueta de categoría (`DATO DE PASTO`, `MAPA REAL`, `CONSEJO DE JUEGO`, `CULTURA PASTUSA`, `CIUDAD VIVA`, `PATRIMONIO`, `CLIMA ANDINO`, `NAVEGACIÓN`).
- **Progreso real sincronizado:** `world._aviso(texto)` actualiza `LoadingScreen.set_status_from_text(texto)` extrayendo el porcentaje real de la etapa en ejecución (terreno, calles, edificios, props, tráfico, pandillas, GPS).
- **Transición de entrada al mundo:** al completarse `[world] listo`, `LoadingScreen.finish_and_fade()` realiza un fundido suave de `0,72 s` hacia San Juan de Pasto en vivo (inmediato en modo `headless` para no afectar tiempos de CI).
- **Marca del estudio:** sello discreto `johan-kenneth PRODUCTIONS` + `jk_monogram.png` en la esquina inferior derecha.

## 2. Catálogo de 12 Fotografías Reales (`assets/loading/`)

| # | Archivo | Ubicación en Pasto |
|---|---|---|
| 01 | `loading_01_plaza_day.jpg` | Plaza de Nariño · Centro Histórico (día) |
| 02 | `loading_02_plaza_sunset.jpg` | Atardecer en el Centro · Iglesia San Juan Bautista |
| 03 | `loading_03_plaza_night.jpg` | Noche pastusa · Faroles republicanos |
| 04 | `loading_04_plaza_rain.jpg` | Lluvia andina · Plaza de Nariño |
| 05 | `loading_05_terminal_pasto.jpg` | Terminal de Transportes de Pasto |
| 06 | `loading_06_udenar_torobajo.jpg` | Universidad de Nariño · Campus Torobajo |
| 07 | `loading_07_hospital_civil.jpg` | Hospital Civil de Pasto · Zona Hospitalaria |
| 08 | `loading_08_pandiaco_galeras.jpg` | Pandiaco · Vista hacia el Volcán Galeras |
| 09 | `loading_09_centro_calle.jpg` | Calles reales · Centro Histórico |
| 10 | `loading_10_galeras_dusk.jpg` | Volcán Galeras · 4.276 m s. n. m. (ocaso) |
| 11 | `loading_11_nueva_aranda.jpg` | Nueva Aranda · Periferia Oriental |
| 12 | `loading_12_valle_atriz_night.jpg` | Valle de Atriz · San Juan de Pasto (noche) |

## 3. Evidencia Visual

- `docs/evidence/phase13_p2/p2_01_loading_plaza_day.png` — Plaza de Nariño (`18 %`)
- `docs/evidence/phase13_p2/p2_02_loading_udenar_torobajo.png` — Udenar Torobajo (`54 %`)
- `docs/evidence/phase13_p2/p2_03_loading_galeras_dusk.png` — Volcán Galeras al atardecer (`88 %`)
- `docs/evidence/phase13_p2/p2_04_loading_to_world.png` — Transición completada al mundo vivo
- `docs/evidence/phase13_p2/loading_transition.mp4` — Grabación en vivo (`13 s`, `1280×720`) de carga y entrada a Pasto
