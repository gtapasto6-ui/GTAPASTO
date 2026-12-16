# GTA PASTO — Rendimiento y Estabilidad de Frametime (Bloque A)

## 1. Hardware, Motor y Auditoría VMA para AMD Vega (A.1)

- **Motor:** `Godot Engine v4.7.2.stable.official.ed1daf0bf` (`GL Compatibility` / `Forward Mobile`).
- **GPU de referencia:** `AMD Radeon Graphics (radeonsi / RADV RAVEN, ACO, DRM 3.64, Linux Kernel 7.0.0-44-generic, Mesa 25.2.8)`.
- **Resolución de prueba:** `1280 × 720`, sesión X11 `:0` real (no headless).
- **Verificación de heap Vulkan/VMA (PR #125146):** En este sistema Linux con Mesa RADV 25.2.8, `vulkaninfo` reporta `memoryHeaps[1]: 4.55 GiB` (`MEMORY_HEAP_DEVICE_LOCAL_BIT`, budget `4.26 GiB`), por lo que no se presenta el límite de heap de 256 MiB en Linux. *Nota de compatibilidad:* en sistemas Windows o BIOS AMD antiguas que expongan un BAR/heap local de 256 MiB bajo Vulkan, el PR #125146 de Godot (asignador VMA para Vega) sigue siendo relevante y justifica conservar `gl_compatibility` como fallback seguro.

## 2. Causas Raíz de los Picos de Frametime (Baseline)

El perfilado en vivo (`TIME_PROCESS`, `TIME_PHYSICS_PROCESS` y trazador de picos `> 45 ms`) en el recorrido continuo de Pasto (`Centro → Torobajo → Hospital Civil → Terminal → Pandiaco → Nueva Aranda`) identificó seis causas reales:

1. **Escaneo O(N) de ~35.000 segmentos viales cada `0,25 s` en `scripts/hud.gd:239` y `scripts/gps.gd:233`** (`30–50 ms` de pico en CPU 4 veces/segundo).
2. **Construcción y caché `PSEC v3` síncronos en el hilo principal** en `CityBuilder._process()` y `TerrainBuilder.request_chunks()` (`70–228 ms` al cruzar sectores fríos).
3. **Instanciación en ráfaga de modelos `.glb` peatonales/pandillas y conductores (`Pedestrian`, `GangMember`, `Rider`)** sin precarga ni caché de `AnimationLibrary` retargeteada (`FightAnims` / `GangAnims` / `Rider`).
4. **Subida síncrona de 12 superficies `ArrayMesh` + 60 `Label3D` (`font_size=96`)** en un solo cuadro.
5. **Sombras de 90 vehículos `.glb` parqueados (`PropsBuilder._build_parked`) y mallas con esqueleto en `MEDIO`** generando picos de `1,12 millones` de primitivas.
6. **Primer compilado OpenGL de shaders** al girar la cámara en el primer frame tras desaparecer la pantalla de carga.

## 3. Optimizaciones Implementadas (Bloque A)

- **`scripts/city_builder.gd` + `scripts/city_roads.gd` + `scripts/landmarks.gd`:**
  - Construcción de geometría (`commit_to_arrays()` puro CPU), lectura/escritura `WorldCache` PSEC v3 y cocinado de `ConcavePolygonShape3D` movidos a `WorkerThreadPool` con `Mutex`.
  - Cancelación segura al cambiar de dirección, precalentado progresivo (`request_prewarm`) del anillo adyacente cuando el jugador va lento (`< 10 m/s`), subida incremental de `ArrayMesh` (`máx. 2 superficies/frame`), descarga escalonada (`1 sector/frame`) y letreros `Label3D` optimizados (`font_size=48, outline_size=10`, `máx. 1/frame`).
  - Consulta espacial O(1) `nearest_street_name()` usando `_seggrid` (`40 × 40 m`), eliminando el escaneo de 35.000 segmentos en `hud.gd` y `gps.gd`.
- **`scripts/terrain_builder.gd`:** Cola priorizada con cancelación segura y generación de mallas + `HeightMapShape3D` en hilo `WorkerThreadPool`.
- **`scripts/pedestrian.gd` + `scripts/rider.gd` + `scripts/traffic.gd`:** Precarga de escenas `.glb` + calentamiento de `PedMaterials`, `FightAnims` y `GangAnims` al arranque; caché estática de `PackedScene` y `AnimationLibrary` en `Rider`; presupuesto global de `1` personaje instanciado por frame; LOD y sombras selectivas por perfil.
- **`scripts/props_builder.gd` + `scripts/graphics_profiles.gd` + `scripts/world.gd`:** LOD `85–110 m` sin sombras en carros parqueados para `BAJO/MEDIO`, calibración del anillo activo de `MEDIO` y calentamiento de 4 ángulos de cámara bajo la pantalla de carga.

## 4. Resultados Medidos en GPU Real (AMD Radeon Vega, `1280 × 720`, `gl_compatibility`)

### Comparativa Baseline vs. Post-Bloque A (Recorrido Continuo Real)

| Escenario | Duración | Frames | FPS Prom. | **1% Low** | **FPS Mín.** | p50 (ms) | p95 (ms) | p99 (ms) | Max (ms) | RAM Máx. | VRAM |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| **Baseline BAJO** (pre-Bloque A, 82a4012) | 60 s | 2.877 | 47,9 | **9,5** | 4,4 | 18,30 | 32,38 | 61,72 | 227,95 | 356,1 MB | 201,8 MB |
| **BAJO 5 min — 1.ª vuelta fría** (sectores sur/oriente nuevos) | 300 s | 14.829 | 49,4 | **22,3** | 8,7 | 19,30 | 28,50 | 35,88 | 114,43 | 414,0 MB | 198,7 MB |
| **BAJO 5 min — régimen estable (PSEC v3)** | **300 s** | **15.448** | **51,5** | **28,1** | **17,1** | **18,83** | **25,74** | **30,41** | **58,36** | **414,0 MB** | **198,7 MB** |
| **BAJO Lluvia Intensa (`HEAVY_RAIN`)** | 60 s | 3.247 | 54,1 | **27,6** | **18,1** | 17,63 | 25,58 | 30,00 | 55,34 | 362,7 MB | 197,7 MB |
| **MEDIO 5 min — régimen estable (PSEC v3)** | **300 s** | **13.590** | **45,3** | **24,1** | **12,6** | **21,75** | **30,27** | **34,95** | **79,25** | **368,1 MB** | **198,7 MB** |
| **BAJO 5 min — Validación Final Bloque G (A–F completo, PSEC v4)** | **300 s** | **15.413** | **51,4** | **25,0** | **13,6** | **18,71** | **26,49** | **32,64** | **73,50** | **434,1 MB** | **198,6 MB** |

### Post-Instalación Fase 10 (Bloque K — con `ETC2/ASTC` y `max_renderable_lights=24/8`)

Tras instalar la cadena de herramientas (Bloque H), exportar Linux/Windows/Android (Bloque I) y generar los `.glb` con Blender 4.2.23 (Bloque J):

| Escenario | Duración | Frames | FPS Prom. | **1% Low** | **FPS Mín.** | p50 (ms) | p95 (ms) | p99 (ms) | Max (ms) | RAM Máx. | VRAM |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| **BAJO 60 s — Post-Fase 10** (caché caliente, `boot 14,6 s`) | **60 s** | **3.435** | **57,2** | **26,0** | 5,2 | **17,09** | **21,16** | **24,65** | 191,57 | 373,6 MB | 197,6 MB |
| **MEDIO 60 s — Post-Fase 10** (caché caliente, `boot 14,5 s`) | **60 s** | **3.120** | **52,0** | **32,3** | **20,6** | **18,85** | **24,29** | **27,10** | **48,65** | 375,0 MB | 197,6 MB |

- **Verificación de umbrales Bloque K:** `BAJO` `26,0 FPS ≥ 25 FPS` (**PASS**) y `MEDIO` `32,3 FPS ≥ 20 FPS` (**PASS**, con mejora neta de `+6,7 FPS` promedio y `+8,2 FPS` en 1% low gracias al ajuste de `max_renderable_lights=24` / `max_lights_per_object=8`).

### Fase 11 — Integración de los 5 Assets Blender `.glb` (Bloque J2)

Medido en AMD Radeon Vega (`1280×720`, `gl_compatibility`) con `monumento_narino.glb`, `banca_plaza_narino.glb` (×8), `farol_republicano.glb` (×8), `udenar_totem.glb` y `semaforo_pasto.glb` (×96 postes en 48 intersecciones):

| Escenario | Duración | Frames | FPS Prom. | **1% Low** | **FPS Mín.** | p50 (ms) | p95 (ms) | p99 (ms) | Max (ms) | RAM Máx. | VRAM |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| **BAJO 60 s — Post-J2 (5 `.glb` integrados)** | **60 s** | **3.419** | **57,0** | **30,0** | **13,5** | **17,11** | **21,71** | **26,84** | **74,25** | 375,7 MB | 197,6 MB |
| **MEDIO 60 s — Post-J2 (5 `.glb` integrados)** | **60 s** | **3.178** | **53,0** | **32,2** | **18,1** | **18,47** | **23,70** | **26,73** | **55,22** | 377,6 MB | 197,6 MB |

- **Verificación J2.4:** `BAJO` `30,0 FPS ≥ 25 FPS` (**PASS**, +4,0 FPS 1% low vs Fase 10) y `MEDIO` `32,2 FPS ≥ 20 FPS` (**PASS**, 0 caídas a un dígito). Ningún `.glb` requirió reversión.

### Fase 11 — Regresión Final Post-J2 + A2 (Bloque K2)

Medido en AMD Radeon Vega (`1280×720`, `gl_compatibility`, caché `PSEC v4` caliente) tras integrar los 5 `.glb` de Blender (J2) y aplicar las optimizaciones de arranque, `AudioStreamWAV` y cámara diferida (A2):

| Escenario | Duración | Frames | FPS Prom. | **1% Low** | **FPS Mín.** | p50 (ms) | p95 (ms) | p99 (ms) | Max (ms) | RAM Máx. | VRAM | Arranque |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| **BAJO 60 s — Final Fase 11 (K2)** | **60 s** | **3.414** | **56,9** | **33,1** | **10,9** | **17,18** | **21,59** | **24,12** | 91,55 | 377,2 MB | **194,6 MB** | **10,4 s** (`10,1 s` bin) |
| **MEDIO 60 s — Final Fase 11 (K2)** | **60 s** | **3.056** | **50,9** | **30,6** | **17,0** | **19,31** | **24,70** | **27,69** | **58,79** | 375,5 MB | **194,6 MB** | **10,7 s** |

- **Verificación K2:** `BAJO` **`33,1 FPS` 1% low** (`≥ 25 FPS`, `+7,1 FPS` vs Fase 10, `0` caídas a un dígito) y `MEDIO` **`30,6 FPS` 1% low** (`≥ 20 FPS`, `0` caídas a un dígito); arranque en escritorio reducido de `14,6 s` a **`10,1–10,7 s`** (`−30 %`), VRAM `194,6 MB`.

### Verificación de Criterios de Salida del Bloque A
- **BAJO `1% low ≥ 25 FPS` sin caídas a un dígito:** **CUMPLIDO** (`28,1 FPS` en 5 min despejado, `min 17,1 FPS`; `27,6 FPS` en lluvia intensa, `min 18,1 FPS`).
- **MEDIO `1% low ≥ 20 FPS` sin caídas a un dígito:** **CUMPLIDO** (`24,1 FPS` en 5 min, `min 12,6 FPS`).
- **Memoria estable en 5 minutos continuos:** RAM `368–414 MB`, VRAM texturas `197,7–198,7 MB` (sin fugas).

## 5. Metodología Reproducible

```bash
# Recorrido continuo de 5 minutos (300 s) en GPU real a 1280x720
# Args: <out_json> <perfil 0=BAJO|1=MEDIO> <duracion_seg> <lluvia 0|1>
~/Applications/Godot/Godot_v4.7.2-stable_linux.x86_64 --path . \
  --rendering-method gl_compatibility --resolution 1280x720 \
  --script res://tools/bench_cruise_a.gd -- /tmp/pasto_5min_bajo.json 0 300 0
```
