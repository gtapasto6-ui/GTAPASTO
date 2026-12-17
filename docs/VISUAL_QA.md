# GTA PASTO — Auditoría Visual y Veredicto Honesto de Reconocibilidad (Bloque C)

Todas las capturas fueron generadas e inspeccionadas visualmente en **GPU real AMD Radeon Vega (`1280 × 720`, `gl_compatibility`, Godot 4.7.2)** bajo `/tmp/pasto_visual_qa_c/` (día `10:30`, atardecer `18:15`, noche `21:00` y lluvia intensa `HEAVY_RAIN`).

## 1. Mejoras de Fidelidad Pastusa Implementadas (Bloque C)

- **Variación determinista por manzana (`~75 × 75 m`) en `scripts/pasto_architecture.gd` (`WorldCache` PSEC v4):** cada manzana recibe su estilo tonal/material propio (ladrillo expuesto, mixto, revoque pintado) evitando repetición uniforme entre cuadras vecinas.
- **Plaza de Nariño y Templo emblemático (`scripts/centro_historico_slice.gd`):** senderos radiales en cruz adaptados al relieve SRTM (corregido el levante lateral detectado en QA), halos cálidos nocturnos bajo los 8 faroles republicanos, vitral/rosetón iluminado y reloj del frontón.
- **Tótem Universidad de Nariño — Torobajo (`scripts/vertical_slice_manager.gd`):** desplazado `2,6 m` al oeste con ajuste tipográfico (`pixel_size=0.0070`); verificado visualmente en `medio_03_udenar.png` con **cero roce** contra el edificio vecino.
- **Atmósfera andina (`scripts/daynight.gd`):** niebla fría persistente en madrugada y noche (`hour < 7.5 || hour > 19.5`), tonemap ACES + LUT andina en `MEDIO+` y lluvia con pavimento mojado.

## 2. Veredicto Honesto de Reconocibilidad por Zona (8 Capturas Inspeccionadas)

| # | Zona / Captura Real | FPS (`MEDIO` / `BAJO`) | Veredicto Honesto | Qué se reconoce bien | Qué sigue siendo aproximación / pendiente |
|---|---|---|---|---|---|
| 1 | **Plaza de Nariño — Día** (`medio_01_plaza_narino.png`) | `56,8` / `56,0 FPS` | **Reconocible (aproximación arquitectónica)** | Explanada adoquinada, Monumento a Antonio Nariño, reja, faroles republicanos, templo de torres gemelas y cerros andinos del Valle de Atriz. | La silueta del templo es una aproximación neoclásica procedural; faltan molduras y arcos esculpidos en Blender para similitud fotográfica exacta de la Catedral/San Juan. |
| 2 | **Plaza de Nariño — Atardecer `18:15`** (`bajo_12_atardecer_plaza.png`) | `56,0 FPS` | **Atmósfera andina lograda** | Cielo cálido crepuscular, ventanales del templo y faroles republicanos encendidos, sombras frías en adoquines. | Sin bloom HDR por limitación de `gl_compatibility`. |
| 3 | **Plaza de Nariño — Lluvia intensa** (`bajo_08_lluvia.png`) | `54,1 FPS` | **Atmósfera andina lograda** | Cielo encapotado, niebla sobre los cerros, lluvia visible y oscurecimiento húmedo. | Falta reflejo especular tipo espejo (requeriría SSR/Forward+). |
| 4 | **Teatro Imperial — Noche `21:00`** (`bajo_13_noche_teatro.png`) | `51,3` / `62,2 FPS` | **Reconocible por señalética y paleta** | Fachada marfil-burdeos, marquesina iluminada `"TEATRO IMPERIAL"`, carteleras y ventanas encendidas vecinas. | Relieve ornamental neoclásico simplificado hasta contar con activo `.glb` de Blender. |
| 5 | **Universidad de Nariño — Torobajo** (`medio_03_udenar.png`) | `56,7` / `64,1 FPS` | **Reconocible (roce corregido)** | Plazoleta estudiantil adoquinada, tótem `"UNIVERSIDAD DE NARIÑO — CAMPUS TOROBAJO"` limpio sin solapamientos y bloques académicos reales OSM (`Facultad de Medicina`, `Bloque 2`). | Faltan detalles exteriores de pasillos cubiertos largos y graderías deportivas del campus. |
| 6 | **Hospital Civil de Pasto — Carrera 24** (`medio_04_hospital_civil.png`) | `40,6` / `48,8 FPS` | **Reconocible y funcional** | Marquesina institucional `"HOSPITAL CIVIL DE PASTO / URGENCIAS 24 HORAS"`, cruz roja, bolardos sobre Carrera 24, Capilla contigua y portal hospitalario activo. | Faltan ambulancias estacionadas dedicadas y rotulación lateral. |
| 7 | **Terminal de Transportes de Pasto** (`medio_05_terminal.png`) | `44,0` / `50,5 FPS` | **Reconocible (aproximación funcional)** | Edificio principal acristalado, cubierta azul `"PLATAFORMAS 1 - 6 | SALIDAS REGIONALES"` y 6 bahías de abordaje. | Explanada sur aún con zonas de césped periférico hasta pavimentar todo el patio de maniobras. |
| 8 | **Barrio Popular — Nueva Aranda / San Albano** (`medio_07_nueva_aranda.png`) | `26,6` / `34,5 FPS` | **Auténtico y variado por manzana** | Mezcla pastusa de ladrillo, revoque pintado, cubiertas de teja/losa, cables aéreos, avioneta en Av. Aranda y relieve andino de fondo. | Lotes sin huella OSM aún muestran terreno abierto entre manzanas periféricas. |

> **Conclusión honesta:** Las 5 zonas emblemáticas y la atmósfera andina son **reconocibles visualmente como Pasto** (topografía del Valle de Atriz, nombres reales de calles/barrios, arquitectura vernácula variada por manzana y hitos identificados).

---

## 5. Fase 11 (Bloque J2) — Integración de los 5 Assets `.glb` de Blender `4.2.23 LTS`

Todos los modelos `.glb` generados por `tools/blender/generate_pasto_assets.py` quedaron integrados en sus ubicaciones reales del mundo con caché estática de `PackedScene`, materiales PBR/emisivos compartidos, colisiones `-colonly` (sin colisionadores procedurales duplicados) y culling `visibility_range_end` por instancia:

| Asset `.glb` | Ubicación Real | Script Integrado | Captura Antes | Captura Después | Observación Visual Real |
|---|---|---|---|---|---|
| `monumento_narino.glb` | Plaza de Nariño `(0, 0)` | `scripts/centro_historico_slice.gd` | [before_01_plaza_day.png](evidence/phase11_j2/before_01_plaza_day.png) | [after_01_plaza_day.png](evidence/phase11_j2/after_01_plaza_day.png) | Piedra andina y bronce compartidos, colisión `-colonly` única dentro de la reja perimetral. |
| `banca_plaza_narino.glb` | Plaza de Nariño (8 bancas) | `scripts/centro_historico_slice.gd` | [before_01_plaza_day.png](evidence/phase11_j2/before_01_plaza_day.png) | [after_01_plaza_day.png](evidence/phase11_j2/after_01_plaza_day.png) | 8 bancas alineadas hacia el monumento con colisión `-colonly` y materiales compartidos. |
| `farol_republicano.glb` | Plaza de Nariño (8 faroles) | `scripts/centro_historico_slice.gd` | [before_02_plaza_night.png](evidence/phase11_j2/before_02_plaza_night.png) | [after_02_plaza_night.png](evidence/phase11_j2/after_02_plaza_night.png) | Globos emisivos sincronizados con `DayNight.set_night_factor()` + halos cálidos en piso. |
| `udenar_totem.glb` | Udenar — Torobajo `(-1268.6, -2085.5)` | `scripts/vertical_slice_manager.gd` | [before_03_udenar_day.png](evidence/phase11_j2/before_03_udenar_day.png) | [after_03_udenar_day.png](evidence/phase11_j2/after_03_udenar_day.png) | Base/remate `AndeanStone`, cuerpo `UdenarBlue`, rótulo legible y cero roce con edificios. |
| `semaforo_pasto.glb` | 48 intersecciones (96 postes) | `scripts/traffic_lights.gd` | [before_04_semaforo_day.png](evidence/phase11_j2/before_04_semaforo_day.png) | [after_04_semaforo_day.png](evidence/phase11_j2/after_04_semaforo_day.png) | **Mejora crítica:** corrige bug de culling global AABB (`180 m` medido ahora por poste individual) + lentes doble cara visibles en rojo/amarillo/verde desde ambos sentidos. |

- **Benchmark GPU post-integración (60 s, Vega `1280×720`):** `BAJO` **`57,0 FPS` / `30,0 FPS` 1% low** (`min 13,5 FPS`); `MEDIO` **`53,0 FPS` / `32,2 FPS` 1% low** (`min 18,1 FPS`) — **0 regresiones, 0 caídas a un dígito**.

---

## Fase 12 — Mejora Gráfica Notoria (Bloques N1, N2 y N3)

Comparativa directa con exactamente la misma cámara, hora y clima (`tools/capture_phase12_qa.gd`, GPU real AMD Radeon Vega, `1280×720`, `gl_compatibility`, perfil `MEDIO`) mostrando el salto visual desde Fase 11 (`before`) → Postprocesado + Cielo/Atmósfera (`n1`) → Fake GI + PBR ORM + Triplanar + Texturas 2× VRAM-compressed + ReflectionProbes + Sombras de contacto (`n2`):

| Zona / Hora | Antes (Fase 11) | Bloque N1 (Postprocesado + Cielo + Atmósfera) | Bloque N2 (Fake GI + PBR + Triplanar + Probes) | Mejora Visual Observada |
|---|---|---|---|---|
| **Plaza de Nariño (Día 10:30)** | [before_plaza_day.png](evidence/phase12_before/before_plaza_day.png) | [n1_plaza_day.png](evidence/phase12_n1/n1_plaza_day.png) | [n2_plaza_day.png](evidence/phase12_n2/n2_plaza_day.png) | Cielo azul andino con cúmulos 3D, copas multilobuladas con viento, relieve normal en adoquín/monumento y sombras de contacto bajo bancas y faroles. |
| **Plaza de Nariño (Atardecer 17:24)** | [before_plaza_sunset.png](evidence/phase12_before/before_plaza_sunset.png) | [n1_plaza_sunset.png](evidence/phase12_n1/n1_plaza_sunset.png) | [n2_plaza_sunset.png](evidence/phase12_n2/n2_plaza_sunset.png) | Cielo durazno/violeta con dispersión Mie, bloom cálido en globos y rebote Fake GI dorado sobre el pedestal del Monumento a Antonio Nariño. |
| **Plaza de Nariño (Noche 21:00)** | [before_plaza_night.png](evidence/phase12_before/before_plaza_night.png) | [n1_plaza_night.png](evidence/phase12_n1/n1_plaza_night.png) | [n2_plaza_night.png](evidence/phase12_n2/n2_plaza_night.png) | Halos de bloom cinematográfico en faroles y ventanas, neblina nocturna sobre cerros y piscina cálida Fake GI en el centro de la plaza. |
| **Plaza de Nariño (Lluvia 14:30)** | [before_plaza_rain.png](evidence/phase12_before/before_plaza_rain.png) | [n1_plaza_rain.png](evidence/phase12_n1/n1_plaza_rain.png) | [n2_plaza_rain.png](evidence/phase12_n2/n2_plaza_rain.png) | Atmósfera húmeda coherente, nubosidad baja estratificada y mayor contraste especular en pavimento mojado. |
| **Terminal de Transportes (11:12)** | [before_terminal_pasto.png](evidence/phase12_before/before_terminal_pasto.png) | [n1_terminal_pasto.png](evidence/phase12_n1/n1_terminal_pasto.png) | [n2_terminal_pasto.png](evidence/phase12_n2/n2_terminal_pasto.png) | Cielo procedural vivo, mayor nitidez en texturas 1024 comprimidas y rebote bajo las bahías de abordaje. |
| **Udenar Torobajo (10:12)** | [before_udenar_torobajo.png](evidence/phase12_before/before_udenar_torobajo.png) | [n1_udenar_torobajo.png](evidence/phase12_n1/n1_udenar_torobajo.png) | [n2_udenar_torobajo.png](evidence/phase12_n2/n2_udenar_torobajo.png) | Relieve normal en ladrillo/concreto 2×, cielo andino y neblina de ladera hacia el Galeras. |
| **Hospital Civil (16:36)** | [before_hospital_civil.png](evidence/phase12_before/before_hospital_civil.png) | [n1_hospital_civil.png](evidence/phase12_n1/n1_hospital_civil.png) | [n2_hospital_civil.png](evidence/phase12_n2/n2_hospital_civil.png) | Split-toning cálido/frío de tarde, rebote Fake GI en marquesina de Urgencias y ReflectionProbe comercial. |
| **Pandiaco / Volcán Galeras (06:48)** | [before_pandiaco_galeras.png](evidence/phase12_before/before_pandiaco_galeras.png) | [n1_pandiaco_galeras.png](evidence/phase12_n1/n1_pandiaco_galeras.png) | [n2_pandiaco_galeras.png](evidence/phase12_n2/n2_pandiaco_galeras.png) | Amanecer andino con neblina de ladera sobre el Galeras, terreno triplanar sin estiramiento de UVs y fachadas con relieve y vidrios reflectivos. |
| **Prueba Forward+ `ULTRA` (Bloque N3)** | — | — | [ultra_forward_plus_plaza.png](evidence/phase12_n3/ultra_forward_plus_plaza.png) | Arranque Vulkan 1.4 sin crashes (`SDFGI+SSAO+SSIL+SSR+VolumetricFog+Glow`); solo para GPUs dedicadas (`0,3 FPS` en Vega integrada). |

---

## Fase 13 — Branding `johan-kenneth productions`, Carga GTA V, UI Comercial y Mapa Rockstar (Bloques P1–P4)

Capturas antes/después reales en GPU AMD Radeon Vega (`1280×720`, `gl_compatibility`, `DISPLAY=:0`):

| Elemento / Vista | Antes (Fase 12) | Después (Fase 13) | Evidencia de Video / Nota |
|---|---|---|---|
| **Pantalla de arranque (`johan-kenneth productions`)** | — (entraba directo a pantalla gris) | [p1_03_splash_full.png](evidence/phase13_p1/p1_03_splash_full.png) | Estética Apple minimalista (`#000000`, monograma JK + chime armónico); [startup_splash.mp4](evidence/phase13_p1/startup_splash.mp4). |
| **Menú Principal + Créditos** | — (sin menú principal dedicado) | [p1_05_main_menu.png](evidence/phase13_p1/p1_05_main_menu.png) · [p1_06_main_menu_credits.png](evidence/phase13_p1/p1_06_main_menu_credits.png) | Plaza de Nariño al atardecer con Ken Burns + parallax, CTA Naranja Pastuso y sello `johan-kenneth PRODUCTIONS`. |
| **Pantallas de carga (estilo GTA V)** | [before_01_loading.png](evidence/phase13_before/before_01_loading.png) | [p2_01_loading_plaza_day.png](evidence/phase13_p2/p2_01_loading_plaza_day.png) · [p2_02_loading_udenar_torobajo.png](evidence/phase13_p2/p2_02_loading_udenar_torobajo.png) · [p2_03_loading_galeras_dusk.png](evidence/phase13_p2/p2_03_loading_galeras_dusk.png) | 12 fotos reales de Pasto, tips rotativos, progreso real y fade suave al mundo; [loading_transition.mp4](evidence/phase13_p2/loading_transition.mp4). |
| **HUD día / noche / notificaciones** | [before_02_hud_day.png](evidence/phase13_before/before_02_hud_day.png) · [before_03_hud_night_toast.png](evidence/phase13_before/before_03_hud_night_toast.png) | [p3_02_hud_day.png](evidence/phase13_p3/p3_02_hud_day.png) · [p3_03_hud_night_toast.png](evidence/phase13_p3/p3_03_hud_night_toast.png) | Reloj con icono solar/lunar/lluvia, numerales tabulares, notificaciones apiladas (máx. 3) con barra de duración, `< 10 %` huella. |
| **HUD vehículo + misión + GPS** | [before_04_mission_gps.png](evidence/phase13_before/before_04_mission_gps.png) · [before_05_vehicle_hud.png](evidence/phase13_before/before_05_vehicle_hud.png) | [p3_04_mission_gps.png](evidence/phase13_p3/p3_04_mission_gps.png) · [p3_05_vehicle_hud.png](evidence/phase13_p3/p3_05_vehicle_hud.png) | Tarjeta de misión sin solapamiento con GPS, velocímetro tabular con nombre de vehículo, cápsula `[E]` y barra de integridad. |
| **Menú de pausa y Ajustes completos** | [before_06_pause_menu.png](evidence/phase13_before/before_06_pause_menu.png) · [before_07_settings.png](evidence/phase13_before/before_07_settings.png) | [p3_06_pause_menu.png](evidence/phase13_p3/p3_06_pause_menu.png) · [p3_07_settings.png](evidence/phase13_p3/p3_07_settings.png) | `UITheme` unificado, 5 secciones + 4 pestañas de `SettingsMenu` persistente (`user://settings.cfg`) + marca `johan-kenneth`. |
| **Minimapa circular + Mapa Rockstar completo** | [before_08_full_map.png](evidence/phase13_before/before_08_full_map.png) | [p4_01_minimap_day_route.png](evidence/phase13_p4/p4_01_minimap_day_route.png) · [p4_04_fullmap_mid_routes.png](evidence/phase13_p4/p4_04_fullmap_mid_routes.png) · [p4_05_fullmap_zoom_streets.png](evidence/phase13_p4/p4_05_fullmap_zoom_streets.png) · [p4_06_fullmap_search_filter.png](evidence/phase13_p4/p4_06_fullmap_search_filter.png) | Minimapa circular 48-vértices (`N/E/S/O`), 3 rutas A* alternativas, 583 POIs vectoriales, 2.125 calles, búsqueda, filtros, marcadores (`⚑`) y preview fotográfico de hitos; [map_navigation.mp4](evidence/phase13_p4/map_navigation.mp4). |
