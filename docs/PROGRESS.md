# GTA PASTO — Seguimiento de Progreso (Fase 6.1)

Estados oficiales:
- **Implementado**: código completo e integrado en la arquitectura.
- **Validado estáticamente**: verificado por `tools/validate_project.py`.
- **Validado en Godot**: compilado y ejecutado con `EXIT=0` y 0 errores en **Godot 4.7.2-stable** (`--headless --rendering-method gl_compatibility`).
- **Probado en ejecución**: verificado con interacción humana y ventana gráfica en tiempo real.
- **Medido en hardware**: FPS, RAM y draw calls medidos en GPU/dispositivo real.
- **Exportado**: binario/APK compilado y verificado en plataforma destino.
- **Pendiente**: bloqueado o pendiente de hardware/herramienta.

> **Entorno de validación Fase 6.1:** Ejecutado con **Godot Engine v4.7.2.stable.official.ed1daf0bf** (Linux x86_64, 2 vCPU, 9,6 GiB RAM, sin servidor gráfico `DISPLAY`). Todas las pruebas headless de compilación, lógica, física, interiores, IA, policía, vehículos, misiones y guardado pasaron con **0 errores**. Las pruebas visuales con ventana gráfica y FPS de GPU quedan pendientes de un equipo con pantalla/GPU.

| # | Criterio / Sistema | Estado | Archivos Principales | Evidencia / Pendiente |
|---|---|---|---|---|
| 1 | Delimitación geográfica exclusiva de Pasto (48,000 km² + SRTM + Galeras) | **Validado en Godot** | `data/map.json`, `data/terrain.bin`, `tools/expand_pasto_48km2.py`, `tools/validate_cartography.py`, `tools/test_pasto_48km2.gd` | **48,000 km² proyectados** (`7.660×7.771 m`), **31.260 edificios** en **663 sectores (250×250 m)**, **5.371 vías**, **451 barrios oficiales**, **958 POIs**, terreno SRTM `1000×1013` (`8,0 m`, 0 NaN). Recorrido Centro/Pandiaco/Torobajo/Terminal/Nueva Aranda: **10/10 PASS**. |
| 2 | World Streaming por sectores y caché persistente | **Validado en Godot** | `scripts/city_builder.gd`, `scripts/world_cache.gd`, `scripts/sector_manager.gd`, `tools/test_streaming.gd` | **15/15 PASS** sobre los 48 km² (31.260 edificios únicos, 0 duplicados, `71,7 ms` frío → `11,6 ms` caliente, 0 fugas tras 5 ciclos `3129→3129` nodos, `1166,4→1166,4 MB`). |
| 3 | Ciudad con arquitectura local pastusa | **Validado en Godot** | `scripts/city_builder.gd`, `scripts/city_roads.gd`, `scripts/landmarks.gd` | 6.817 edificios y 2.857 MeshInstances construidos sin errores en Godot 4.7.2. Pendiente revisión visual GPU. |
| 4 | Interiores 3D accesibles (6 establecimientos) | **Validado en Godot** | `scripts/interior_manager.gd`, `scripts/chase_camera.gd` | Los 6 interiores (`tienda`, `restaurant`, `pharmacy`, `hospital`, `bank`, `workshop`) verificados con 10 colisiones, luz, menú y salida en `test_phase6.gd`. |
| 5 | Personaje jugable, inventario y estadísticas | **Validado en Godot** | `scripts/player.gd`, `scripts/player_stats.gd` | Compra y consumo de ítems curativos validados en `test_phase6.gd`. |
| 6 | Conducción, vehículos locales y daños | **Validado en Godot** | `scripts/car.gd`, `scripts/car_damage.gd`, `scripts/plane.gd` | `play_test.gd car` (`taxi_spark`, choques, humo, fuego, explosión): `EXIT=0`. |
| 7 | Tráfico autónomo y adaptación climática | **Validado en Godot** | `scripts/traffic.gd`, `scripts/ai_director.gd` | Adaptación de velocidad en lluvia intensa verificada en `test_phase6.gd`. |
| 8 | Peatones, rutinas horarias y diálogo offline | **Validado en Godot** | `scripts/pedestrian.gd`, `scripts/ai_director.gd`, `scripts/npc_dialogue.gd` | Validados en `test_phase6.gd` y `verify.gd` con 0 errores. |
| 9 | Policía, búsqueda y reputación | **Validado en Godot** | `scripts/wanted.gd`, `scripts/police_car.gd`, `scripts/reputation.gd` | `play_test.gd police`: nivel 5, 2 policías activos, 2 patrullas, persecución y arresto (`EXIT=0`). |
| 10 | Pandillas territoriales (95 pandillas / 38 barrios) | **Validado en Godot** | `scripts/gang_manager.gd`, `scripts/gang.gd`, `scripts/gang_member.gd` | `verify.gd`: 95 pandillas / 421 integrantes en 38 barrios (`sin_pandilla=[]`, `EXIT=0`). |
| 11 | Misiones narrativas de Pasto y trabajos | **Validado en Godot** | `scripts/story_missions.gd`, `scripts/missions.gd` | `play_test.gd mission` (taxi completo con propina) y `test_phase6.gd`: `EXIT=0`. |
| 12 | Economía, billetera y corresponsal bancario | **Validado en Godot** | `scripts/wallet.gd`, `scripts/interior_manager.gd` | Compras, pagos de misiones y descuentos por reputación validados en Godot 4.7.2. |
| 13 | Ciclo día/noche y clima dinámico | **Validado en Godot** | `scripts/daynight.gd`, `scripts/weather.gd`, `shaders/*.gdshader` | Compilación y cambios de clima validados en Godot 4.7.2; revisión visual GPU pendiente. |
| 14 | Audio ambiental, lluvia procedural y radio | **Validado en Godot** | `scripts/ambience.gd`, `scripts/radio.gd` | Inicialización y mezcla procedural sin errores en Godot 4.7.2; escucha humana pendiente. |
| 15 | Interfaz, menú de pausa y controles Android | **Validado en Godot** | `scripts/hud.gd`, `scripts/pause_menu.gd`, `scripts/touch_controls.gd`, `scripts/gps.gd` | `PauseMenu`, `TouchControls` y `GPS` validados en `test_phase6.gd`; prueba visual/táctil real pendiente. |
| 16 | Guardado y persistencia defensiva | **Validado en Godot** | `scripts/save_system.gd`, `tools/test_phase6.gd` | Guardado, restauración y rechazo de JSON vacío/versión inválida/NaN verificados en Godot 4.7.2. |
| 17 | Rendimiento BAJO/MEDIO/ALTO/ULTRA (48 km²) | **Validado en Godot** | `scripts/graphics_profiles.gd`, `scripts/city_builder.gd`, `scripts/world_cache.gd`, `tools/bench.gd` | Fase 7 (`48 km²`, `BAJO` headless): carga `31.209 ms` (5.371 vías + 451 barrios + terreno 1000×1013), RAM **`1.107–1.178 MB`**, `3.112 MeshInstances`. **FPS con GPU real pendientes.** |
| 18 | Suite automatizada de pruebas y CI | **Validado en Godot** | `tools/validate_cartography.py`, `tools/validate_project.py`, `tools/test_pasto_48km2.gd`, `tools/test_streaming.gd`, `tools/test_phase6.gd`, `tools/verify.gd`, `tools/play_test.gd`, `tools/bench.gd` | **8/8 suites en Godot 4.7.2** (0 errores) + validadores Python cartográfico y estático (0 errores). |
| 19 | Exportación Windows / Linux / Android | **Pendiente** | `docs/BUILD_AND_EXPORT.md` | Sin `export_presets.cfg`, sin Export Templates ni Android SDK/JDK instalados. |
