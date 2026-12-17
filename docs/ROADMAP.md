# GTA PASTO — Hoja de Ruta Técnica

> **Identidad innegociable:** Todo el mundo jugable, geografía, arquitectura, cultura, economía, narrativa y expansión pertenecen **exclusivamente a San Juan de Pasto, Nariño, Colombia** (Valle de Atriz y vista del Volcán Galeras).

## Estado Base Auditado (v31)

- **Motor:** Godot 4 (`GL Compatibility`), `project.godot` con `config/features=["4.7", "GL Compatibility"]`.
- **Geografía actual:** `data/map.json` centrado en Plaza de Nariño (`1.21361° N, -77.28111° W`), cubriendo actualmente ~6,96 km² del norte de Pasto:
  - 6.817 edificios, 501 vías, 38 barrios reales, 93 puntos de interés (colegios, iglesias, parques, canchas, Hospital Civil, Cementerio Central, EPMSC, estaciones de policía), 103 áreas, 327 manzanas.
  - Terreno real SRTM (`data/terrain.bin` desde `tools/N01W078.hgt.gz`) y horizonte del Volcán Galeras y Cerro Morasurco (`data/horizon.bin`, `data/horizon.png`).
- **Sistemas operativos:** Construcción procedural de ciudad (`city_builder.gd`, `city_roads.gd`, `landmarks.gd`, `props_builder.gd`), vehículos con daño real (`car.gd`, `car_damage.gd`), tráfico con conductores (`traffic.gd`), avioneta (`plane.gd`), peatones con combate (`pedestrian.gd`), 95 pandillas (`gang_manager.gd`), policía y estrellas (`wanted.gd`, `police_car.gd`), trabajos cortos (`missions.gd`), GPS y mapa (`gps.gd`, `map_view.gd`), ciclo día/noche (`daynight.gd`), clima dinámico (`weather.gd`), perfiles gráficos BAJO/MEDIO/ALTO/ULTRA (`graphics_profiles.gd`), radio pastusa (`radio.gd`).

---

## Fases de Desarrollo

### Fase 1 — Infraestructura del Repositorio, Validación y Gobernanza
- [x] Rama protegida `agy/pasto-complete-development` (sin modificar `main`).
- [x] `.gitignore` profesional para Godot 4 y retiro seguro de `.godot/` del índice Git sin destruir archivos locales ni `.import`.
- [x] Documentación estructurada: `README.md`, `docs/ROADMAP.md`, `docs/PROGRESS.md`, `docs/ARCHITECTURE.md`, `docs/LICENSES.md`.
- [x] Validador automatizado (`tools/validate_project.py`) y pipeline CI (`.github/workflows/ci.yml`).

### Fase 2 — Persistencia, Streaming de Sectores (48 km²) y Estadísticas
- **SectorManager (`scripts/sector_manager.gd`)**: Partición espacial en cuadrícula de sectores sobre el territorio de Pasto (escalable hasta 48 km²), anillos de activación/precarga/descarga, telemetría de sectores activos y registro de barrios descubiertos.
- **SaveSystem (`scripts/save_system.gd`)**: Guardado y carga persistente en `user://pasto_save.json` (posición, salud, billetera, inventario, estadísticas, reputación, misiones, vehículo, hora, clima, barrios descubiertos). Atajos `F5`/`F6` e integración con menú de pausa.
- **PlayerStats (`scripts/player_stats.gd`)**: Estadísticas de progreso, economía, inventario consumible pastuso (Empanada Pastusa, Hervido, Café Nariñense, Botiquín, Kit de Reparación) y seguimiento de descubrimiento de barrios.

### Fase 3 — Sistema Escalable de Interiores Accesibles
- **InteriorManager (`scripts/interior_manager.gd`)**: Interiores 3D instanciados y reutilizables bajo demanda (sin sobrecargar memoria) con colisiones, iluminación interior, mobiliario, NPC de atención y transición suave con `[E]`:
  - Tienda de Barrio Pastusa.
  - Restaurante Típico (cuy, hornado, hervido).
  - Droguería / Farmacia.
  - Hospital Civil (recepción / atención rápida).
  - Corresponsal Bancario (depósitos y retiros entre efectivo y banco).
  - Taller Mecánico (reparación completa y mantenimiento).

### Fase 4 — Inteligencia Artificial Urbana, Reputación y Diálogo Contextual
- **AIDirector (`scripts/ai_director.gd`)**: Rutinas urbanas por hora del día (mañana laboral, mediodía comercial, tarde escolar/parques, noche tranquila) y reacción al clima (lluvia acelera peatones hacia refugios y reduce velocidad segura del tráfico).
- **ReputationSystem (`scripts/reputation.gd`)**: Reputación por barrio, relación con ciudadanos, policía y pandillas locales, con impacto en precios, propinas, saludos y hostilidad.
- **NPCDialogue (`scripts/npc_dialogue.gd`)**: Motor modular de conversaciones contextuales en español pastuso (100 % funcional sin conexión) con memoria reciente de eventos y adaptador opcional desactivado por defecto para IA generativa local.

### Fase 5 — Narrativa Original Pastusa, Audio de Lluvia y UX Multiplataforma
- **StoryMissions (`scripts/story_missions.gd`)**: Cadena de misiones narrativas originales ambientadas en Pasto (Nueva Aranda, Hospital Civil, Avenida Aranda, Valle de Atriz), complementando los trabajos repetibles (`missions.gd`).
- **Audio Ambiental Mejorado (`scripts/ambience.gd`)**: Síntesis procedural de lluvia (ligera a intensa), viento andino, truenos lejanos y atenuación acústica en interiores (resolviendo el pendiente de v31).
- **Menú de Pausa y Configuración (`scripts/pause_menu.gd`)**: Menú completo en `ESC` con reanudar, guardar/cargar, selector de perfiles gráficos, mezcla de audio, inventario consumible, estadísticas y misiones.
- **Controles Táctiles Android (`scripts/touch_controls.gd`)**: Interfaz táctil adaptativa para Android/pantallas táctiles (joystick virtual + botones contextuales a pie y conduciendo).

### Fase 6 — Integración, Corrección de Errores y Primera Versión Jugable (En curso)
- [x] Auditoría profunda de los 15 sistemas integrados y resolución de 7 errores críticos de integración:
  - Conflicto de pausa y tecla `ESC` entre `GPS` (`layer=20`) y `PauseMenu` (`layer=25`).
  - Salto de cámara subterráneo al entrar/salir de interiores (`ChaseCam.snap_to_target()`).
  - Foco de mundo (`focus_node`) anclado a la calle al estar en interiores + cierre limpio de interiores en teletransportes (`F2`/`F3`/`F4`/`P`).
  - Interiores 3D enriquecidos con atendedor, letrero, indicador de salida e indexación por sector.
  - `SaveSystem` blindado con escritura atómica, respaldo `.bak`, validación de versión/NaN y clamp geográfico a Pasto.
  - Limpieza periódica de IDs liberados en `AIDirector`.
  - Soporte táctil de cámara (`InputEventScreenDrag`) en `ChaseCam` y perfil inicial `BAJO` en Android.
- [x] Suite de integración para Godot 4 (`tools/test_phase6.gd`) y ampliación de `tools/validate_project.py`.
### Fase 6.1 — Configuración de Godot 4.7.2-stable y Validación Real (Completada en headless)
- [x] Instalación externa verificada (SHA-512) de **Godot 4.7.2-stable** en `~/Applications/Godot/`.
- [x] Corrección de 13 errores reales de inferencia estricta de tipos en GDScript 4.7 (`wanted.gd`, `missions.gd`, `player_stats.gd`, `npc_dialogue.gd`, `interior_manager.gd`, `story_missions.gd`, `pause_menu.gd`, `test_phase6.gd`).
- [x] Corrección de bloqueo real en modo `headless` en `gps.gd` (`await RenderingServer.frame_post_draw` en `_bake_map()`).
- [x] Corrección de error real de formato en tiempo de ejecución en `interior_manager.gd:401` (`100%% vida`).
- [x] Ejecución real en Godot 4.7.2 (`--headless --rendering-method gl_compatibility`) con **0 errores** de:
  - Importación completa del editor (`--editor --quit`)
  - `tools/test_phase6.gd` (27/27 PASS)
  - `tools/verify.gd` (95 pandillas / 421 integrantes / 38 barrios)
  - `tools/play_test.gd` (`car`, `police`, `mission`)
  - `tools/bench.gd` perfil `BAJO` (simulación CPU ~6,83 ms/frame, RAM estática ~944 MB, carga 30,2 s)
### Fase 6.2 — Optimización de Rendimiento y Diagnóstico Gráfico (Completada en headless)
- [x] Diagnóstico de entorno gráfico: GPU detectada (`amdgpu`, PCI `1002:15D8`), pero sin sesión gráfica activa (`DISPLAY=` y `WAYLAND_DISPLAY=` vacíos). No se simularon pruebas visuales.
- [x] Perfilado real de arranque (`tools/profile_load.gd`): identificó que el **87,3 %** del tiempo de carga (`22.529 ms` de `25.795 ms`) estaba en `CityBuilder`.
- [x] Optimizaciones implementadas sin pérdida visual ni funcional:
  - `scripts/city_builder.gd` y `scripts/landmarks.gd`: desenrollado de `_tri`/`_quad3`/`_obox` (eliminando millones de arrays temporales), índice espacial O(1) `_major_grid` para `_near_major`, eliminación de Copy-On-Write en `PackedVector3Array` de `faces` y caché de `_signed_area`.
  - `scripts/pedestrian.gd` y `scripts/traffic.gd`: actualización escalonada a 4 Hz para peatones y tráfico lejanos/invisibles (entidades cercanas mantienen 100 % de frecuencia).
- [x] Resultados medidos en Godot 4.7.2 (`bench.gd` perfil `BAJO` headless):
  - **Tiempo de carga:** `30.156 ms` → **`15.508 ms` (-48,6 %)**.
  - **Frametime CPU:** `6.68–6.94 ms` → **`6.61–6.63 ms`** (`~151 FPS` simulación headless).
  - **RAM estática:** `942.9–944.9 MB` → **`939.6–943.5 MB`** (`935.9 MB` en `profile_load.gd`).
- [x] Regresión completa aprobada (0 errores): `test_phase6.gd`, `verify.gd`, `play_test.gd` (`car`, `police`, `mission`), `bench.gd` y `validate_project.py`.
- [ ] Validación visual interactiva y medición de FPS con GPU real (requiere sesión gráfica X11/Wayland activa).

### Fase 6.3 — World Streaming, Chunk Builder y Caché Persistente (Completada en headless)
- [x] Auditoría real del dataset: envolvente `1.441,8 m × 2.174,0 m` = **`3,135 km²`** (53 sectores 250×250 m con edificios; 6.817 edificios únicos).
- [x] `scripts/world_cache.gd`: caché persistente en `user://pasto_world_cache/` con cabecera mágica `PSEC`, `GENERATOR_VERSION`, huella SHA-256 del dataset, escritura atómica y recuperación ante corrupción.
- [x] `scripts/city_builder.gd`: construcción progresiva por sectores 250×250 m con cola de prioridades, presupuesto por frame, descarga limpia (`0,02 ms`) e integración de histéresis y pinning con `SectorManager`, `SaveSystem` y `GraphicsProfiles`.
- [x] `tools/test_streaming.gd`: **15/15 PASS** (sector vacío/urbano, vecinos, cruces de calles, 0 duplicados, frío `287,7 ms` → caliente `38,5 ms`, invalidación, corrupción, movimiento rápido, pinning de misiones, tráfico/peatones, guardado, idempotencia y 0 fugas tras 5 ciclos `854→854` nodos).
- [x] Métricas reales en Godot 4.7.2: arranque **`30,2 s` → `11,24 s` frío / `7,96 s` caliente** (`8,20 s` en `bench.gd`), RAM estática **`944 MB` → `678,3 MB`** en spawn (`709–799 MB` en recorrido multi-sector).
- [x] Regresión completa **7/7 suites en Godot 4.7.2** con **0 errores**.

### Fase 7 — Expansión Geográfica Real a 48,000 km² de Pasto (Completada en headless)
- [x] Polígono continuo de **48,000 km²** (`7.660,4 m E-O × 7.771,1 m N-S`, envolvente `59,530 km²`) centrado en Plaza de Nariño (`1.21361° N, -77.28111° W`).
- [x] Integración reproducible (`tools/expand_pasto_48km2.py`, 100 % Python stdlib) de:
  - Geoportal Oficial de Pasto (MapServer Layer 1): **451 barrios oficiales** (38 base + 413 nuevos).
  - OpenStreetMap (`overpass.osm.lat`): **5.371 vías**, **31.260 edificios reales** en **663 sectores (250×250 m)**, **958 POIs**, **511 áreas/parques/canchas** y **26 ríos/líneas**.
  - SRTM GL1 30 m (`tools/N01W078.hgt.gz`): terreno `1000×1013` (`CELL=8,0 m`, cabecera `TERR`, 0 NaN).
- [x] Validación cartográfica (`tools/validate_cartography.py`) + recorrido real (`tools/test_pasto_48km2.gd`: Plaza de Nariño/Centro, Pandiaco, Torobajo/Udenar, Terminal de Transportes, Nueva Aranda — **10/10 PASS**, 76 sectores descargados) + regresión completa **8/8 suites en Godot 4.7.2** con **0 errores**.
### Fase 7.1 — Consolidación Cartográfica, Streaming Total y Optimización (Completada en headless)
- [x] Auditoría cartográfica independiente (`tools/audit_cartography_71.py`): verificación en **EPSG:3115 (`48,001 km²`)**, auditoría de capa oficial Geoportal (`444` registros / `435` nombres únicos / `14` comunas → `451` nombres distintos en `map.json`), conectividad vial (`97,9 %` en componente principal), precisión real del DEM SRTM (~30 m fuente vs. rejilla interpolada `8,0 m`), verificación de posición del Galeras (`8,73 km` oeste, fuera del polígono jugable) y mapa diagnóstico `docs/diagnostics/pasto_48km2_overview.svg`.
- [x] **Streaming Total 250 × 250 m:**
  - Terreno SRTM por chunks (`TerrainBuilder`) con bordes compartidos exactos (`0,005 m`) y `HeightMapShape3D` por chunk (`3.226 ms` → `628 ms`).
  - Geometría vial por sector (`CityRoads.build_sector_surfaces`) + `places`/`lines` de `Landmarks` por sector + caché `WorldCache` PSEC v2 (`18.098 ms` → `1.794 ms` caliente).
  - Índice espacial O(1) en `InteriorManager` y `_seggrid` en `Landmarks._river()`.
- [x] **Resultados medidos sobre los 48,000 km² (Godot 4.7.2, perfil `BAJO` headless):**
  - Arranque: **`31.209 ms` → `12.547 ms` (-59,8 %)** en `bench.gd` (`34.690 ms` → `16.699 ms` frío / `12.989 ms` caliente en `profile_load.gd`).
  - RAM estática: **`1.143–1.178 MB` → `626–699 MB` (-45 %)** (`590,5 MB` en arranque).
- [x] Suite de 17 pruebas (`tools/test_phase71.gd`) + regresión completa **9/9 suites en Godot 4.7.2** con **0 errores**.

### Fase 7.2 — Validación Visual Real, GPU y Calidad del Mundo (Completada)
- [x] **Ejecución gráfica real con GPU AMD Radeon Vega** (`X11 :0`, `radeonsi/amdgpu`, OpenGL 4.6 Mesa 25.2.8, `1280×720`, `gl_compatibility`) mediante `tools/gpu_bench_visual.gd`.
- [x] **Inspección visual real de capturas PNG** en las 7 zonas de Pasto (Plaza de Nariño, Centro Histórico, Pandiaco, Torobajo, Universidad de Nariño, Terminal de Transportes, Nueva Aranda) + lluvia intensa, niebla, interior (`Tienda Don Hernando`) y menú de pausa.
- [x] **Optimizaciones GPU aplicadas sin eliminar elementos urbanos:**
  - `scripts/props_builder.gd`: partición espacial en celdas de `500×500 m` para postes, luminarias, catenarias, árboles, motos parqueadas y puestos callejeros + `visibility_range_end` por perfil + simplificación de esferas de copa (`9×6` → `7×4`) + sombras selectivas.
  - `scripts/city_builder.gd` + `scripts/graphics_profiles.gd`: `near_dist` dinámico por perfil (`BAJO: 220 m`, `MEDIO: 300 m`, `ALTO: 420 m`, `ULTRA: 500 m`) y `set_lod_distances` para props/árboles.
  - `scripts/hud.gd`: título inicial actualizado de `"PASTO / Barrios del norte"` a `"PASTO / San Juan de Pasto"`.
- [x] **Resultados medidos en GPU real (AMD Radeon Vega, `1280×720`):**
  - **BAJO:** **`24,0` → `45,2 FPS` promedio (+88,3 %)**, primitivas **`3,92M–4,15M` → `212k–385k` (−92 %)**, VRAM `197 MB`, RAM `341–351 MB` (objetivo de 30 FPS superado).
  - **MEDIO:** **`13,8` → `28,3 FPS` promedio (+105 %)**, primitivas **`6,92M–7,67M` → `400k–1,31M` (−85 a −94 %)**, VRAM `211 MB`, RAM `359–372 MB`.
- [x] **Auditoría vial, reconciliación de barrios y geometría 3D (`tools/audit_roads_barrios_72.py`):**
  - Red vial: `97,91 %` en red principal (`20.807` nodos); las 36 componentes secundarias (`445` nodos) son legítimas (`21` senderos peatonales, `11` cortes del polígono de 48 km², `4` accesos privados).
  - Barrios: fuente Geoportal cruda `444` polígonos (`435` nombres únicos, `1` sin nombre, `8` nombres repetidos); `map.json` integra `451` registros (`432` oficiales + `19` conjuntos/barrios OSM).
  - Edificios vs. terreno: `0` flotantes, `0` enterrados sobre `31.260` edificios (máx. `|y0 - min_terreno| = 0,005 m`).

### Fase 8 — Producción Artística 3D, Arquitectura y Realismo Visual (Completada — Primera Vertical Slice)
- [x] **Faldones de contención en aceras y senderos (`scripts/city_roads.gd`):** Resuelve definitivamente los bordes flotantes en laderas pronunciadas (verificado visualmente en Pandiaco / Hospital San Pedro). Caché `WorldCache` actualizada a `GENERATOR_VERSION = 3`.
- [x] **Sistema arquitectónico modular determinista (`scripts/pasto_architecture.gd` + `scripts/city_builder.gd`):** 10 familias arquitectónicas (`Vivienda Tradicional`, `Vivienda Urbana Moderna`, `Multifamiliar`, `Local Comercial`, `Uso Mixto`, `Institucional`, `Educativo`, `Salud`, `Equipamiento Urbano`, `Emblemático`) zonificadas por sector real de Pasto (Centro Histórico, Ejes Comerciales, Udenar/Torobajo, Residencial, Laderas/Periferia) + biblioteca PBR compartida `GL Compatibility`.
- [x] **Primera Vertical Slice — Plaza de Nariño y Centro Histórico (`scripts/centro_historico_slice.gd`):** Explanada adoquinada, Monumento a Antonio Nariño (aproximación arquitectónica), jardineras, 8 bancas y 8 faroles republicanos de doble globo sincronizados con `DayNight`, y fachada emblemática aproximada en el borde norte.
- [x] **Interiores 3D enriquecidos (`scripts/interior_manager.gd`):** Mobiliario y señalética temática específica para los 6 interiores (`tienda`, `restaurant`, `pharmacy`, `hospital`, `bank`, `workshop`) manteniendo 10 colisiones y 100 % de funcionalidad.
- [x] **Pipeline Blender → Godot preparado (`tools/blender/generate_pasto_assets.py` + `assets/README.md`):** Blender no está instalado en este equipo; script Python listo para generar GLB con colisiones `-colonly` cuando se instale Blender 4.x.
- [x] **QA visual real y rendimiento en GPU AMD Radeon Vega (`1280×720`, `gl_compatibility`, PSEC v3):**
  - **BAJO:** **`48,3 FPS` promedio** (`61,1 FPS` en Plaza de Nariño, `61,2 FPS` en Pandiaco, `200 MB` VRAM, `344–354 MB` RAM).
  - **MEDIO (caché caliente):** **`35,8 FPS` promedio** (`213 MB` VRAM, `359–372 MB` RAM).
- [x] **Regresión completa aprobada:** **9/9 suites en Godot 4.7.2** + 3 validadores Python (61 scripts, 0 errores).

### Fase 8.1 — Edificios Emblemáticos y Vertical Slices Urbanas (Completada)
- [x] **`VerticalSliceManager` (`scripts/vertical_slice_manager.gd`):** Streaming por proximidad e histéresis (`LOAD_DIST=480 m`, `UNLOAD_DIST=620 m`, nunca carga las 5 slices simultáneamente) + sincronización nocturna con `DayNight`.
- [x] **4 nuevas Vertical Slices urbanas con coordenadas verificadas en `data/map.json` (aproximaciones arquitectónicas):**
  - **A. Universidad de Nariño — Campus Torobajo `(-1272.7, -2094.2)`:** plazoleta estudiantil adoquinada, tótem institucional, pérgola cubierta, bancas, jardineras y luminarias conectando `Sinapsis`, `Facultad de Medicina`, `Bloque 2` y `Bloque 3`.
  - **B. Hospital Civil de Pasto `(1268.2, -601.2)` (frente Carrera 24):** plataforma peatonal, marquesina de `URGENCIAS 24 HORAS`, cruz roja emisiva, iluminación nocturna y bolardos conservando los portales del sistema hospitalario.
  - **C. Terminal de Transportes de Pasto `(1318.1, 1682.0)`:** edificio principal, vestíbulo acristalado, cubierta institucional y 6 plataformas/bahías de abordaje numeradas con luminarias.
  - **D. Teatro Imperial `(-100.3, 57.2)` (Centro Histórico):** fachada neoclásica marfil-burdeos, marquesina luminosa `"TEATRO IMPERIAL"`, 3 portones de madera y carteleras iluminadas de noche.
- [x] **Semáforos funcionales (`scripts/traffic_lights.gd`):** 48 intersecciones principales de Pasto sincronizadas con ciclo `Verde (14 s) → Amarillo (3 s) → Rojo (17 s)` y fases ortogonales N-S / E-O.
- [x] **QA visual real y 1% lows en GPU AMD Radeon Vega (`1280×720`, 60 frames/zona):**
  - **BAJO:** **`47,1 FPS` promedio / `19,7 FPS` 1% low** (`VRAM 200–201 MB`, `RAM 339–356 MB`).
  - **MEDIO:** **`29,7 FPS` promedio / `8,9 FPS` 1% low** (`VRAM 214–215 MB`, `RAM 351–375 MB`).
- [x] **Regresión completa:** **10/10 suites en Godot 4.7.2** (`test_phase81.gd` 12/12 PASS) + validadores Python (0 errores).

### Fase 9 — Estabilidad, Renderizador, Fidelidad Pastusa, Ciudad Viva y Cierre Técnico (Bloques A–G)
- [x] **Bloque A (Estabilidad de frametime):** `WorkerThreadPool` asíncrono en `CityBuilder` y `TerrainBuilder`, subida incremental (`2 sup/frame`), descarga escalonada (`1/frame`), consulta de calles `O(1)` (`nearest_street_name`), caché de animaciones (`Pedestrian`/`Rider`/`GangAnims`) y calentamiento de shaders bajo pantalla de carga. En 5 min continuos (`1280×720`, Vega): `BAJO` **`51,5 FPS` / `28,1 FPS` 1% low** (`min 17,1`), `MEDIO` **`45,3 FPS` / `24,1 FPS` 1% low** (`min 12,6`), `0` caídas a un dígito (`docs/PERFORMANCE.md`).
- [x] **Bloque B (Decisión de renderizador con evidencia):** Comparativa real en GPU Vega (`gl_compatibility` vs `mobile` Vulkan): `gl_compatibility` gana por ~2,8× FPS (`51,3` vs `18,4`) y −94 MB VRAM (`197,6` vs `291,3 MB`). Se conserva `gl_compatibility` y se eleva `MEDIO` con **ACES + LUT andino** y sombras de contacto vehiculares (`53,8 FPS` prom / `33,4 FPS` 1% low; `docs/RENDERER_DECISION.md`).
- [x] **Bloque C (Fidelidad visual a Pasto):** Variación arquitectónica determinista por manzana `75×75 m` (`PSEC v4`), camineras conformes al relieve y halos nocturnos en Plaza de Nariño, corrección del tótem de Udenar y neblina fría andina matutina/nocturna. 8 capturas reales inspeccionadas (`docs/VISUAL_QA.md`).
- [x] **Bloque D (Ciudad viva conectada):** Semáforos enlazados a tráfico, peatones y patrullas (prioridad de emergencia en `chase`), **transporte público urbano simulado `BusTransit` Ruta T1** (`Terminal ↔ Hospital Civil ↔ Plaza de Nariño ↔ Pandiaco ↔ Udenar`) con paradas y abordaje visible, `AIDirector` en 3 tiers con densidad dinámica por barrio/hora y corrección de solapamiento HUD F1. Verificado en `test_living_city` (`17/17 PASS`) y **video real de 2 min (`1280×720`, `2.880` frames)** (`docs/LIVING_CITY.md`).
- [x] **Bloque E (Preparación Android y Presets de Exportación):** `canvas_items/expand` en `project.godot`, manejo de ciclo de vida móvil (`NOTIFICATION_APPLICATION_PAUSED`, `NOTIFICATION_WM_GO_BACK_REQUEST`), `tools/export_presets.template.cfg` (Linux/X11, Windows Desktop, Android arm64-v8a offline) y `test_export_android` (`12/12 PASS`). **Bloqueo documentado:** sin Export Templates 4.7.2, OpenJDK 17 ni Android SDK instalados (`docs/BUILD_AND_EXPORT.md`).
- [x] **Bloque F (Cierre de contenido GTA):** Auditoría económica (`docs/ECONOMY_AUDIT.md`), clamp no negativo en `Wallet`, sincronización inmediata de pinning en `Missions`/`StoryMissions`, guardia anti-duplicación de recompensas, recarga de sector exterior en `InteriorManager.exit_interior()`, migración de guardado heredado `v1` y recuperación `.bak` (`test_phase9_content` `9/9 PASS`).
- [x] **Bloque G (Regresión global y estrés final 5 min):** Corrección de lectura segura de objetos liberados en colas diferidas de `CityBuilder`, **13/13 suites Godot en verde**, **3/3 validadores Python (0 errores)** y recorrido final continuo de **5 min (`300 s`, `15.413` frames, `BAJO`)** a **`51,4 FPS` prom / `25,0 FPS` 1% low** (`min 13,6 FPS`, `VRAM 198,6 MB`, `0` caídas a un dígito).
### Fase 10 — Instalación Autorizada, Exportación Verificada y Assets Blender (Bloques H–L)
- [x] **Bloque H (Instalación de toolchain en espacio de usuario):** Godot `4.7.2.stable` Export Templates (SHA-512 verificado), Temurin OpenJDK `17.0.21.1`, Android SDK (`platform-tools`, `android-34`, `build-tools 34.0.0`, `emulator`, imagen `x86_64`) y Blender `4.2.23 LTS` instalados y configurados en `editor_settings-4.7.tres`.
- [x] **Bloque I (Exportación multiplataforma):**
  - `gta_pasto.x86_64` (`70,1 MB` + `175,7 MB .pck`): **exportado y probado en GPU real** con 4 capturas de framebuffer (`docs/evidence/exports/linux/`).
  - `gta_pasto.exe` (`104,1 MB` + `175,7 MB .pck`): **exportado y verificado PE32+** (prueba interactiva Windows nativa pendiente por ausencia de Wine).
  - `gta_pasto.apk` (`223,4 MB`, `com.pasto.gta`, `arm64-v8a` + `x86_64`): **exportado, instalado (`adb install`) y arrancado en emulador Android 34** (`OpenGL ES 3.1`, 0 errores de shaders tras fijar `ETC2/ASTC` y `max_renderable_lights=24/16`, `max_lights_per_object=8/4`, carga perezosa en Android).
- [x] **Bloque J (Blender 4.2.23 LTS → `.glb`):** 5 modelos `.glb` con colisiones `-colonly` generados en `assets/blender/` y validados en Godot 4.7.2 (`tools/test_blender_glb.gd` **5/5 PASS**).
- [x] **Bloque K (Regresión post-instalación):** **14/14 suites Godot**, **3/3 validadores Python**, `BAJO 57,2 FPS / 26,0` 1% low y `MEDIO 52,0 FPS / 32,3` 1% low (`docs/PERFORMANCE.md`).
### Fase 11 — Integración de Assets Blender, Optimización Android y Cierre Local (Bloques J2–L2)
- [x] **Bloque J2 (Integración de los 5 `.glb` de Blender en el mundo):** Instanciación con caché `PackedScene`, materiales PBR compartidos, colisiones `-colonly` (sin duplicación) y `visibility_range_end` de `monumento_narino.glb`, `banca_plaza_narino.glb` (×8) y `farol_republicano.glb` (×8, globos nocturnos sincronizados con `DayNight`) en `centro_historico_slice.gd`; `udenar_totem.glb` en `vertical_slice_manager.gd`; y `semaforo_pasto.glb` (×96 postes con lentes bifaciales en 48 cruces, corrigiendo el culling global anterior) en `traffic_lights.gd`. 8 capturas antes/después en `docs/evidence/phase11_j2/` y no-regresión GPU verificada (`BAJO 57,0 / 30,0` 1% low, `MEDIO 53,0 / 32,2` 1% low).
- [x] **Bloque A2 (Optimización Android y 100 % `[world] listo`):** Carga diferida de vehículos `.glb` (`0` precargados / `33` lazy a `< 135 m`, `1/frame`) en `traffic.gd`, carros parqueados procedurales en Android (`props_builder.gd`), corrección del crash nativo `SIGSEGV (SEGV_ACCERR)` en `AudioTrack` de Android 14 (`AudioStreamWAV` padding + `loop_end` seguro en `ambience.gd`, `car.gd`, `plane.gd`, `police_car.gd`), cámara diferida tras `GraphicsProfiles.apply()` (`world.gd`) y optimización espacial + tope de 64 barrios iniciales en Android en `gang_manager.gd`/`gang_member.gd` (`07_gangs` `174,37 s → 1,14 s`). APK alcanzó **`[world] listo total_ms=70884`** y `android_live_frame=1` en emulador Android 34 con **0 crashes** (`docs/evidence/phase11_a2/`).
- [x] **Bloque K2 (Regresión total y 3 reexportaciones):** **14/14 suites Godot**, **3/3 validadores Python**, `BAJO 56,9 FPS / 33,1 FPS` 1% low (`min 10,9`), `MEDIO 50,9 FPS / 30,6 FPS` 1% low (`min 17,0`), arranque escritorio `10,1–10,7 s`, y reexportación verificada con SHA-256 de Linux (`10,1 s` arranque real + 4 capturas), Windows PE32+ y Android APK (`apksigner` v2+v3 OK).
### Fase 12 — Salto Visual Completo, Perfil ULTRA Opcional y Publicación en GitHub (Bloques N1–L12)
- [x] **Bloque N1 (Postprocesado cinematográfico y atmósfera):** `shaders/postprocess_pasto.gdshader` + `scripts/postprocess_manager.gd` (bloom 9/17-tap, sharpen, split-toning, viñeta, grano temporal, auto-off en Android), cielo procedural 3 capas Perlin/Worley (`shaders/sky_pasto.gdshader`), niebla de ladera sobre el Galeras (`shaders/hillside_fog.gdshader`), decals urbanos + partículas (`scripts/ambient_details.gd`) y copas orgánicas con viento en Plaza de Nariño (`shaders/foliage.gdshader`). 8+8 capturas antes/después en `docs/evidence/phase12_before/` y `phase12_n1/`.
- [x] **Bloque N2 (Fake GI, PBR ORM, triplanar, texturas 2× VRAM-compressed y ReflectionProbes):** `scripts/light_budget.gd` (luces de rebote sincronizadas con `DayNight` + 3 `ReflectionProbe` estáticos en `MEDIO+`), mapas ORM empaquetados y lectura directa VRAM-compressed en `scripts/tex.gd`, mapeo triplanar en `shaders/terrain.gdshader`, 22 texturas clave 2× + 76 `.import` en `compress/mode=2`, sombras `2048`/`4096` y sombras de contacto en Plaza de Nariño. VRAM bajó de `194,6 MB` a **`142,3 MB`**; 8 capturas en `docs/evidence/phase12_n2/`.
- [x] **Bloque N3 (Perfil opcional `ULTRA` con `Forward+` / Vulkan):** SDFGI, SSAO+SSIL, SSR, Volumetric Fog, sombras 4-splits PCSS y HDR Glow configurados en `scripts/graphics_profiles.gd` con botón de reinicio y aviso claro en `scripts/pause_menu.gd`. Verificado arranque Vulkan sin crashes en Vega (`tools/test_ultra_forward.gd`, `EXIT=0`, `docs/RENDERER_DECISION.md`).
- [x] **Bloque K12 (Regresión final, 5 min continuo y 3 reexportaciones):** **14/14 suites Godot**, **3/3 validadores Python**, `BAJO 47,2 / 31,7` 1% low, `MEDIO 38,4 / 25,2` 1% low, `BAJO 5 min 44,7 / 25,1` 1% low, **`VRAM 142,3 MB`**, Linux arrancado en `8,94 s`, Windows PE32+ y Android APK alcanzando `[world] listo` en `86,5 s` sin crashes.
### Fase 13 — Identidad Visual (`johan-kenneth productions`), Carga GTA V, UI Comercial y Mapa Rockstar (Bloques P1–L13)
- [x] **Bloque P1 (Branding + Splash estilo Apple + Menú Principal):** Logo vectorial/4K de `johan-kenneth productions` (`assets/branding/`), chime armónico original (`assets/audio/branding/startup_chime.ogg`), fuentes libres (`assets/fonts/`), `scenes/startup_splash.tscn` (`3,8 s` desktop / `2,1 s` Android, salto por tecla/clic y bypass `--shot=`) y `scenes/main_menu.tscn` con Plaza de Nariño al atardecer, Ken Burns y parallax. Evidencia: `docs/evidence/phase13_before/` (8 capturas), `docs/evidence/phase13_p1/` (6 capturas + `startup_splash.mp4`).
- [x] **Bloque P2 (Pantallas de carga animadas tipo GTA V):** `scripts/loading_screen.gd` + `scenes/loading_screen.tscn` con 12 fotografías reales de Pasto (`assets/loading/loading_01..12.jpg`), Ken Burns + crossfade (estático ligero en Android), 12 tips y datos de Pasto rotativos, progreso real sincronizado con `world.gd` y marca `johan-kenneth productions`. Evidencia: `docs/evidence/phase13_p2/` (4 capturas + `loading_transition.mp4`).
- [x] **Bloque P3 (UI comercial unificada):** `scripts/ui_theme.gd` (Apple Dark + Naranja Pastuso `#E85D2C`), rediseño de `hud.gd`, `money_hud.gd`, `wanted_hud.gd` (barras finas, reloj con icono clima/día-noche, notificaciones apiladas max 3, cápsula contextual, velocímetro tabular), `pause_menu.gd` y `settings_menu.gd` persistente (`user://settings.cfg` con 4 pestañas). Evidencia: `docs/evidence/phase13_p3/` (8 capturas) y benchmark P3 (`BAJO 47,7 / 33,0` 1% low, `MEDIO 38,6 / 24,9` 1% low).
- [x] **Bloque P4 (Mapa estilo Rockstar + Minimapa circular optimizado):** Minimapa circular con polígono de 48 vértices sin `CLIP_CHILDREN`, brújula `N/E/S/O`, POIs pre-filtrados y ruta Naranja Pastuso con flechas direccionales; mapa completo con 3 niveles de zoom suave, 2.125 etiquetas de calles, 583 POIs categorizados con iconos vectoriales, búsqueda en vivo, filtros, leyenda, marcadores propios (`⚑`), preview fotográfico de hitos de Pasto y hasta 3 rutas A* alternativas (`Rápida` / `Alternativa` / `Tranquila`). Evidencia: `docs/evidence/phase13_p4/` (6 capturas + `map_navigation.mp4`).
- [x] **Bloque K13 y L13 (Regresión final, 3 reexportaciones y documentación):** **3/3 validadores Python**, **14/14 suites Godot**, 60 s `BAJO`/`MEDIO` + 5 min `BAJO`, reexportación verificada con SHA-256 de Linux (`10,42 s` + 4 capturas), Windows PE32+ y Android APK (`241,70 MB`, v2+v3 OK, `MainMenu` verificado en emulador Android 34), `docs/BRANDING.md`, `docs/LOADING_SCREENS.md`, push a GitHub y actualización de PR `#1`.
- [ ] **Únicos pendientes externos al equipo Linux:** Prueba interactiva en PC Windows nativo (`~/exports/gta_pasto_windows/gta_pasto.exe`), prueba táctil en teléfono físico Android `arm64-v8a` (`~/exports/gta_pasto_android/gta_pasto.apk`), validación de rendimiento de perfil `ULTRA (Forward+)` en GPU dedicada RTX/RX 6000+, y firma release AAB con keystore de producción.
