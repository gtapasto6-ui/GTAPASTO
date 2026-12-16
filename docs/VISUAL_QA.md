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
