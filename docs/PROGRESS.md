# GTA PASTO — Seguimiento de Progreso (Fase 6)

Estados oficiales:
- **Implementado**: código completo e integrado en la arquitectura.
- **Validado estáticamente**: verificado por `tools/validate_project.py` (sintaxis, referencias `res://`, integración cruzada, GL Compatibility, contrato de guardado y geografía de Pasto).
- **Validado en Godot**: ejecutado sin errores mediante scripts de prueba en binario de Godot 4 (`tools/test_phase6.gd`, `tools/verify.gd`).
- **Probado en ejecución**: jugado y verificado manualmente en tiempo real con FPS medidos (`tools/bench.gd`).
- **Exportado**: binario/APK compilado y probado en plataforma destino.
- **Pendiente**: aún no iniciado o bloqueado por falta de herramienta en el entorno.

> **Transparencia del entorno (Fase 6):** No se encontró binario instalado ni portable de `godot` ni `blender` en este equipo Linux. Ningún sistema se marca como **Validado en Godot**, **Probado en ejecución** ni **Exportado** hasta ejecutarse en un entorno con Godot 4.3+.

| # | Criterio / Sistema | Estado | Archivos Principales | Notas / Bloqueos |
|---|---|---|---|---|
| 1 | Delimitación geográfica exclusiva de Pasto (SRTM + Galeras) | **Validado estáticamente** | `data/map.json`, `data/terrain.bin`, `data/horizon.bin` | 6,96 km² (38 barrios de Pasto) verificados; expansión a 48 km² pendiente de extractos OSM de Pasto. |
| 2 | Streaming de sectores y escalado de anillos | **Validado estáticamente** | `scripts/sector_manager.gd`, `scripts/graphics_profiles.gd` | Anillos 1/2/2/3 según perfil gráfico + indexación de portales por sector. |
| 3 | Ciudad con arquitectura local pastusa | **Validado estáticamente** | `scripts/city_builder.gd`, `scripts/city_roads.gd`, `scripts/landmarks.gd` | 6.817 edificaciones, Hospital Civil, Cementerio Central. Pendiente prueba visual en Godot. |
| 4 | Interiores 3D accesibles (6 establecimientos) | **Validado estáticamente** | `scripts/interior_manager.gd`, `scripts/chase_camera.gd` | Cámara con `snap_to_target()`, atendedor 3D, letrero, salida verde y 6 menús de servicio. |
| 5 | Personaje jugable, inventario y estadísticas | **Validado estáticamente** | `scripts/player.gd`, `scripts/player_stats.gd` | Sanitización defensiva de inventario y consumo real de curación/reparación. |
| 6 | Conducción, vehículos locales y daños | **Validado estáticamente** | `scripts/car.gd`, `scripts/car_damage.gd`, `scripts/plane.gd` | Pendiente prueba de física en Godot 4. |
| 7 | Tráfico autónomo y adaptación climática | **Validado estáticamente** | `scripts/traffic.gd`, `scripts/ai_director.gd` | Velocidad adaptada a lluvia/neblina y limpieza periódica de IDs liberados. |
| 8 | Peatones, rutinas horarias y diálogo offline | **Validado estáticamente** | `scripts/pedestrian.gd`, `scripts/ai_director.gd`, `scripts/npc_dialogue.gd` | 100 % offline; pendiente verificación visual de comportamiento en Godot. |
| 9 | Policía, búsqueda y reputación | **Validado estáticamente** | `scripts/wanted.gd`, `scripts/police_car.gd`, `scripts/reputation.gd` | Delitos presenciados impactan reputación del barrio actual. |
| 10 | Pandillas territoriales (95 pandillas / 38 barrios) | **Validado estáticamente** | `scripts/gang_manager.gd`, `scripts/gang.gd`, `scripts/gang_member.gd` | Pendiente prueba en ejecución en Godot. |
| 11 | Misiones narrativas de Pasto y trabajos | **Validado estáticamente** | `scripts/story_missions.gd`, `scripts/missions.gd` | 5 capítulos originales (`N`) + trabajos (`J`) con propina escalada por reputación. |
| 12 | Economía, billetera y corresponsal bancario | **Validado estáticamente** | `scripts/wallet.gd`, `scripts/interior_manager.gd` | Depósitos/retiros, compras con descuento/recargo por reputación. |
| 13 | Ciclo día/noche y clima dinámico | **Validado estáticamente** | `scripts/daynight.gd`, `scripts/weather.gd`, `shaders/*.gdshader` | 8 shaders compatibles con GL Compatibility verificados. |
| 14 | Audio ambiental, lluvia procedural y radio | **Validado estáticamente** | `scripts/ambience.gd`, `scripts/radio.gd` | Lluvia, viento, truenos lejanos y atenuación -12 dB en interiores. |
| 15 | Interfaz, menú de pausa y controles Android | **Validado estáticamente** | `scripts/hud.gd`, `scripts/pause_menu.gd`, `scripts/touch_controls.gd`, `scripts/gps.gd` | Conflicto `ESC`/pausa entre GPS y PauseMenu resuelto; soporte `InputEventScreenDrag` en cámara. |
| 16 | Guardado y persistencia defensiva | **Validado estáticamente** | `scripts/save_system.gd`, `tools/test_phase6.gd` | Escritura atómica, respaldo `.bak`, rechazo de JSON corrupto/NaN/versiones inválidas y clamp a límites de Pasto. |
| 17 | Rendimiento BAJO/MEDIO/ALTO/ULTRA | **Validado estáticamente** | `scripts/graphics_profiles.gd`, `tools/bench.gd` | Default `BAJO` en Android y `MEDIO` en PC. **Medición real de FPS pendiente** (requiere Godot 4 + GPU). |
| 18 | Suite automatizada de pruebas y CI | **Validado estáticamente** | `tools/validate_project.py`, `tools/test_phase6.gd`, `.github/workflows/ci.yml` | Validador Python pasa con 0 errores; `tools/test_phase6.gd` listo para correr en Godot 4. |
| 19 | Exportación Windows / Linux / Android | **Pendiente** | `docs/BUILD_AND_EXPORT.md` | Requiere Godot 4 + Export Templates + Android SDK/NDK en equipo de compilación. |
