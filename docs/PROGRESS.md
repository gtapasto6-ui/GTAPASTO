# GTA PASTO — Seguimiento de Progreso

Estados oficiales:
- **No iniciado**
- **En desarrollo**
- **Implementado** (código completo e integrado, pendiente de ejecución en motor Godot)
- **Probado** (verificado mediante pruebas automatizadas / validador / scripts)
- **Validado** (verificado en ejecución real de Godot 4 en hardware objetivo)

> **Nota de transparencia técnica:** En el entorno actual no está instalado el binario de `godot` ni `blender`. Toda verificación ejecutada corresponde a validación estática, integridad de datos geográficos/recursos y comprobaciones en Python (`tools/validate_project.py`). Ningún sistema se marca como **Validado** hasta ejecutarse en Godot 4 real.

| # | Criterio / Sistema | Estado | Archivos Principales | Notas |
|---|---|---|---|---|
| 1 | Delimitación geográfica exclusiva de Pasto (SRTM + Galeras) | **Probado** | `data/map.json`, `data/terrain.bin`, `data/horizon.bin`, `tools/validate_project.py` | 6,96 km² actuales (38 barrios reales de Pasto) verificados; arquitectura lista para expansión a 48 km² de Pasto. |
| 2 | Mapa extenso y streaming de sectores | **Implementado** | `scripts/sector_manager.gd`, `scripts/city_builder.gd` | Partición espacial 250 m × 250 m con anillos de activación, índice de POIs y descubrimiento de barrios. |
| 3 | Ciudad con arquitectura local pastusa | **Implementado** | `scripts/city_builder.gd`, `scripts/city_roads.gd`, `scripts/landmarks.gd`, `scripts/props_builder.gd` | 6.817 edificaciones, fachadas de ladrillo/repello, cables, tanques, Hospital Civil, Cementerio Central. |
| 4 | Sistema escalable de interiores funcionales | **Implementado** | `scripts/interior_manager.gd` | 6 tipos de interiores 3D instanciados bajo demanda (tienda, restaurante, droguería, hospital, corresponsal bancario, taller). |
| 5 | Personaje jugable (movimiento, combate, vida) | **Implementado** | `scripts/player.gd`, `scripts/player_stats.gd`, `scripts/fight_anims.gd` | Gilberto con combate, guardia, regeneración, estadísticas e inventario consumible pastuso. |
| 6 | Conducción y vehículos colombianos + daños | **Implementado** | `scripts/car.gd`, `scripts/car_damage.gd`, `scripts/vehicle_models.gd`, `scripts/plane.gd` | Taxi Spark, Picanto, Demio, Sportage, Prius, Onix, moto, buses y avioneta. |
| 7 | Tráfico autónomo con conductores | **Implementado** | `scripts/traffic.gd`, `scripts/rider.gd`, `scripts/ai_director.gd` | Conducción en vías reales, frenado ante peatones, adaptación a lluvia y neblina. |
| 8 | Peatones inteligentes y rutinas urbanas | **Implementado** | `scripts/pedestrian.gd`, `scripts/ai_director.gd`, `scripts/npc_dialogue.gd` | Combate, huida, testigos, rutinas horarias/climáticas y diálogo pastuso contextual offline. |
| 9 | Policía funcional y sistema de búsqueda | **Implementado** | `scripts/wanted.gd`, `scripts/police_car.gd`, `scripts/gunfire.gd`, `scripts/wanted_hud.gd` | 1 a 5 estrellas, A*, patrullas, disparos, arresto, multa y registro de reputación. |
| 10 | Grupos sociales, reputación y pandillas | **Implementado** | `scripts/gang_manager.gd`, `scripts/gang.gd`, `scripts/gang_member.gd`, `scripts/reputation.gd` | 95 pandillas en 38 barrios + reputación por barrio con descuentos y propinas. |
| 11 | Misiones narrativas y trabajos | **Implementado** | `scripts/missions.gd`, `scripts/story_missions.gd` | Trabajos (J: taxi, domicilio, encargo) + 5 misiones narrativas originales de Pasto (N). |
| 12 | Economía, billetera, tiendas e inventario | **Implementado** | `scripts/wallet.gd`, `scripts/player_stats.gd`, `scripts/interior_manager.gd` | Efectivo, banco, corresponsal bancario, compras, curación y kits de reparación. |
| 13 | Ciclo día y noche | **Implementado** | `scripts/daynight.gd`, `scripts/street_lamps.gd` | Sol, luna, estrellas, nubes, farolas dinámicas. |
| 14 | Clima dinámico (nublado, lluvia, niebla) | **Implementado** | `scripts/weather.gd`, `shaders/wet_surface.gdshader` | 5 estados, charcos, humedad global, partículas de lluvia. |
| 15 | Gráficos PBR y perfiles BAJO/MEDIO/ALTO/ULTRA | **Implementado** | `scripts/graphics_profiles.gd`, `shaders/*.gdshader` | GL Compatibility, sombras, LOD, vegetación y farolas escalables. |
| 16 | Sonido ambiental, lluvia y radio | **Implementado** | `scripts/ambience.gd`, `scripts/radio.gd` | Rumor urbano, pájaros, grillos, lluvia/viento/truenos procedurales, atenuación en interiores y radio pastusa. |
| 17 | Interfaz profesional y controles Android | **Implementado** | `scripts/hud.gd`, `scripts/pause_menu.gd`, `scripts/touch_controls.gd`, `scripts/map_view.gd` | HUD, minimapa, mapa grande, menú de pausa/ajustes/inventario (ESC) y controles táctiles Android. |
| 18 | Guardado y persistencia | **Implementado** | `scripts/save_system.gd` | Guardado JSON en `user://pasto_save.json` (`F5`/`F6` y menú de pausa). |
| 19 | Rendimiento y multiplataforma | **Implementado** | `scripts/graphics_profiles.gd`, `scripts/sector_manager.gd`, `docs/BUILD_AND_EXPORT.md` | Optimizado para GL Compatibility; pendiente medición FPS en GPU real con `tools/bench.gd`. |
| 20 | Exportación Windows / Linux / Android | **En desarrollo** | `docs/BUILD_AND_EXPORT.md` | Procedimientos reproducibles documentados; requiere Godot Export Templates en equipo de compilación. |
| 21 | Pruebas automatizadas y CI | **Probado** | `tools/validate_project.py`, `.github/workflows/ci.yml`, `tools/verify.gd`, `tools/play_test.gd` | Validador estático + geográfico + CI pasando con 0 errores; pruebas de motor listas para Godot 4. |
| 22 | Documentación completa | **Probado** | `README.md`, `docs/*.md`, `LEEME.txt` | Arquitectura, hoja de ruta, progreso, licencias y guía de compilación/exportación. |
