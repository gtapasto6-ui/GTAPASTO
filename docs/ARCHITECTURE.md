# Arquitectura Técnica — GTA PASTO

## Visión General

GTA PASTO es un videojuego de mundo abierto construido en **Godot 4** (`GL Compatibility`) con arquitectura modular basada en nodos instanciados desde `main.tscn` (`scripts/world.gd`).

```
Main (scripts/world.gd)
├── TerrainBuilder (terrain_builder.gd + Ground + Horizon / Volcán Galeras)
├── CityBuilder (city_builder.gd + city_roads.gd + landmarks.gd + world_cache.gd)
├── PropsBuilder (props_builder.gd)
├── VerticalSliceManager (vertical_slice_manager.gd + centro_historico_slice.gd)
├── TrafficLights (traffic_lights.gd)          # 48 cruces sincronizados con vehiculos, peatones y patrullas
├── BusTransit (bus_transit.gd)                # Ruta T1 simulada sobre grafo vial real (Terminal <-> Udenar)
├── SectorManager (sector_manager.gd)          # Partición 250×250 m, histéresis, pinning y precalentado
├── InteriorManager (interior_manager.gd)    # Interiores 3D instanciados bajo demanda
├── PlayerChar (player.gd) + PlayerStats (player_stats.gd)
├── PlayerCar (car.gd + car_damage.gd + rider.gd)
├── PlayerPlane (plane.gd)
├── ChaseCam (chase_camera.gd)
├── Traffic[] (traffic.gd) & Pedestrian[] (pedestrian.gd)
├── GangManager (gang_manager.gd + gang.gd + gang_member.gd)
├── Wanted (wanted.gd + police_car.gd + gunfire.gd)
├── AIDirector (ai_director.gd)              # Rutinas horarias y respuesta al clima
├── ReputationSystem (reputation.gd)         # Reputación por barrio y facciones
├── NPCDialogue (npc_dialogue.gd)            # Diálogo contextual offline + hook IA opcional
├── Missions (missions.gd) + StoryMissions (story_missions.gd)
├── SaveSystem (save_system.gd)              # Persistencia JSON (user://pasto_save.json)
├── GPS (gps.gd + gps_overlay.gd + map_baker.gd + map_view.gd)
├── DayNight (daynight.gd + street_lamps.gd)
├── WeatherSystem (weather.gd)
├── Ambience (ambience.gd) + Radio (radio.gd)
└── UI
    ├── Hud (hud.gd + money_hud.gd + wanted_hud.gd)
    ├── PauseMenu (pause_menu.gd)            # Pausa, ajustes, inventario, estadísticas
    └── TouchControls (touch_controls.gd)    # Controles táctiles adaptativos Android
```

## Sistema de Coordenadas Geográficas

- **Origen local `(0, 0)`:** Plaza de Nariño, Pasto (`1.21361° N, -77.28111° W`).
- **Ejes:** `+X` = Este, `-Z` = Norte, `+Y` = Elevación relativa al centro del mapa (Pasto real ~2.530 m s. n. m.).
- **Terreno:** Cuadrícula SRTM `data/terrain.bin` (`cell = 3.0 m`) generada desde `tools/N01W078.hgt.gz` mediante `tools/build_terrain.py`.
- **Horizonte:** Volcán Galeras (`1.22111° N, -77.35917° W`, 4.276 m s. n. m.) y cerros circundantes del Valle de Atriz en `data/horizon.bin` + `shaders/horizon.gdshader`.

## Renderizado y Multiplataforma

- **Renderizador principal:** `gl_compatibility` (decisión verificada con benchmark real en Vega frente a `mobile` Vulkan: ~2,8× FPS y −94 MB VRAM; ver [docs/RENDERER_DECISION.md](RENDERER_DECISION.md)). En `MEDIO+` incorpora tonemapping **ACES**, LUT andino (`GradientTexture1D`), neblina fría matutina/nocturna y sombras de contacto vehiculares (`CarModel.add_contact_shadow`).
- **Restricciones respetadas:** Sin SSAO, SSR, SDFGI ni Glow dependientes de Forward+; la oclusión ambiental se calcula en shaders y sombras direccionales, y la humedad usa los parámetros globales `wetness` y `rain_amount`.
- **Perfiles gráficos (`GraphicsProfiles`):** `BAJO`, `MEDIO`, `ALTO`, `ULTRA` ajustan atlas de sombras, cascadas, MSAA, anisotrópico, LOD de mallas, `near_dist` (`220/300/420/500 m`) y `far_dist` (`750/1100/1500/2000 m`) de `CityBuilder`, distancias de culling de props (`160/220/280/360 m`) y árboles (`240/340/450/600 m`) en `PropsBuilder`, sombras de árboles, densidad de vegetación, farolas activas y partículas de lluvia.
- **Partición espacial de mobiliario urbano (`PropsBuilder`, Fase 7.2):** Postes, luminarias, catenarias, árboles, motos parqueadas y puestos callejeros se agrupan en celdas espaciales de `500 × 500 m` con `visibility_range_end` controlado por perfil, reduciendo en un 85–92 % las primitivas sometidas a la GPU sobre los 48 km².
- **Arquitectura modular, Vertical Slices y Semáforos (`PastoArchitecture` + `VerticalSliceManager` + `CentroHistoricoSlice` + `TrafficLights`, Fases 8–8.1):** Clasificación determinista en 10 familias arquitectónicas según zona real de Pasto, biblioteca PBR compartida compatible con `GL Compatibility`, faldones de contención en aceras de ladera (`CityRoads`, `WorldCache` PSEC v3), 5 Vertical Slices cargadas/descargadas por proximidad (`480/620 m`) sincronizadas con `DayNight`, y 48 intersecciones con semáforos funcionales sincronizados (N-S / E-O). Pipeline Blender → Godot preparado en `tools/blender/generate_pasto_assets.py`.

## World Streaming y Caché Persistente (Fase 6.3)

- **Cuadrícula unificada:** `250 m × 250 m` (`CityBuilder.CHUNK == SectorManager.SECTOR_SIZE == 250.0`).
- **Dataset actual auditado (Fase 7.1 — verificación independiente EPSG:3115):** Polígono continuo de **`48,001 km²`** (`EPSG:3115`, delta `0,0009 km²` vs. proyección local; `7.660,5 m E-O × 7.771,2 m N-S`, envolvente `59,531 km²`), **663 sectores urbanizados** (`~41,44 km²`) y `~6,56 km²` de zonas naturales/periferia, **31.260 edificios únicos** (`674` con altura OSM real, `30.586` estimada), **5.371 vías** (`97,9 %` en la red principal conectada), **451 registros/nombres distintos de barrios** (`38` base v31 + `413` Geoportal Pasto), **958 POIs** y terreno SRTM `1000×1013` (`CELL=8,0 m` interpolado desde SRTM ~30 m). Volcán Galeras ubicado a `8,73 km` al oeste (fuera del polígono jugable, horizonte visual distante).
- **Streaming Total 250 × 250 m:**
  - **Edificios + Vías + Landmarks (`CityBuilder` + `CityRoads` + `Landmarks` + `WorldCache` PSEC v2):** Red vial lógica global (`RoadNet`/`GPS`) + geometría 3D vial, edificaciones, landmarks y letreros construidos, cacheados y descargados por sector.
  - **Terreno (`TerrainBuilder`):** Chunks de `250 × 250 m` con borde compartido exacto (`floori`), malla + `HeightMapShape3D` por chunk, sincronizados con `SectorManager` (`active_ring + 1` / `unload_ring + 1`).
- **Mapa diagnóstico:** [docs/diagnostics/pasto_48km2_overview.svg](diagnostics/pasto_48km2_overview.svg).
- **Streaming asíncrono (`WorkerThreadPool`, Fase 9):** Arranque inicial carga el anillo `3×3` (`9` sectores); el resto se construye en segundo plano con `Mutex`, subida incremental de `ArrayMesh` (`2 sup/frame`), descarga escalonada (`1 sector/frame`), cancelación segura y precalentado progresivo (`request_prewarm`). Caché persistente `WorldCache` **PSEC v4** (`GENERATOR_VERSION = 4`) con huella SHA-256, escritura atómica y recuperación ante corrupción.
- **Suites automatizadas:** 13 suites en Godot 4.7.2 (`test_phase9_content.gd`, `test_export_android.gd`, `test_living_city.gd`, `test_phase81.gd`, `test_phase71.gd`, `test_pasto_48km2.gd`, `test_streaming.gd`, `test_phase6.gd`, `verify.gd`, `play_test.gd` x3, `bench.gd`) + `bench_cruise_a.gd` (estrés continuo 5 min en GPU real).

## Pipeline de Datos y Validación

- `tools/convert_osm.py`: Convierte extractos OpenStreetMap de Pasto a `data/map_raw.json`.
- `tools/build_terrain.py`: Aplica elevación SRTM y genera `data/terrain.bin`, `data/splat.png` y `data/map.json`.
- `tools/validate_project.py`: Valida sintaxis GDScript, referencias `res://`, integración cruzada de los 15 sistemas, acciones táctiles, los 6 interiores, contrato defensivo de `SaveSystem`, coherencia geográfica de Pasto, configuración de `project.godot` y shaders.
- `tools/test_streaming.gd`, `tools/test_phase6.gd`, `tools/verify.gd`, `tools/play_test.gd`, `tools/bench.gd`, `tools/profile_load.gd`: Suites automatizadas ejecutables en Godot 4.7.2.
