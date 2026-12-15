# GTA PASTO — Seguimiento de Progreso

Estados oficiales:
- **No iniciado**
- **En desarrollo**
- **Implementado** (código completo e integrado, pendiente de ejecución en motor Godot)
- **Probado** (verificado mediante pruebas automatizadas / validador / scripts)
- **Validado** (verificado en ejecución real de Godot 4 en hardware objetivo)

> **Nota de transparencia técnica:** En el entorno actual de desarrollo autónomo no está instalado el binario de `godot` ni `blender`. Toda verificación ejecutada corresponde a validación estática, integridad de datos geográficos/recursos y pruebas unitarias en Python (`tools/validate_project.py`). Ningún sistema se marca como **Validado** hasta ejecutarse en Godot 4 real.

| # | Criterio / Sistema | Estado | Archivos Principales | Notas |
|---|---|---|---|---|
| 1 | Delimitación geográfica exclusiva de Pasto (SRTM + Galeras) | **Probado** | `data/map.json`, `data/terrain.bin`, `data/horizon.bin`, `tools/validate_project.py` | 6,96 km² actuales (38 barrios de Pasto) validados geográficamente; arquitectura lista para 48 km² de Pasto. |
| 2 | Mapa extenso y streaming de sectores | **En desarrollo** | `scripts/sector_manager.gd`, `scripts/city_builder.gd` | SectorManager modular para cuadrícula de sectores y descubrimiento de barrios. |
| 3 | Ciudad con arquitectura local pastusa | **Implementado** | `scripts/city_builder.gd`, `scripts/city_roads.gd`, `scripts/landmarks.gd`, `scripts/props_builder.gd` | 6.817 edificaciones, fachadas de ladrillo/repello, cables, tanques, Hospital Civil, Cementerio Central. |
| 4 | Sistema escalable de interiores funcionales | **En desarrollo** | `scripts/interior_manager.gd` | Tienda, restaurante, droguería, banco, taller y recepción de hospital instanciados bajo demanda. |
| 5 | Personaje jugable (movimiento, combate, vida) | **Implementado** | `scripts/player.gd`, `scripts/player_stats.gd`, `scripts/fight_anims.gd` | Gilberto con combate, guardia, regeneración, estadísticas e inventario. |
| 6 | Conducción y vehículos colombianos + daños | **Implementado** | `scripts/car.gd`, `scripts/car_damage.gd`, `scripts/vehicle_models.gd`, `scripts/plane.gd` | Taxi Spark, Picanto, Demio, Sportage, Prius, Onix, moto, avioneta. |
| 7 | Tráfico autónomo con conductores | **Implementado** | `scripts/traffic.gd`, `scripts/rider.gd`, `scripts/ai_director.gd` | Conducción en vías reales, frenado ante peatones, adaptación climática. |
| 8 | Peatones inteligentes y rutinas urbanas | **En desarrollo** | `scripts/pedestrian.gd`, `scripts/ai_director.gd`, `scripts/npc_dialogue.gd` | Combate, huida, testigos, rutinas horarias/climáticas y diálogo pastuso contextual. |
| 9 | Policía funcional y sistema de búsqueda | **Implementado** | `scripts/wanted.gd`, `scripts/police_car.gd`, `scripts/gunfire.gd`, `scripts/wanted_hud.gd` | 1 a 5 estrellas, A*, patrullas, disparos, arresto y fianza. |
| 10 | Grupos sociales, reputación y pandillas | **En desarrollo** | `scripts/gang_manager.gd`, `scripts/gang.gd`, `scripts/gang_member.gd`, `scripts/reputation.gd` | 95 pandillas en 38 barrios + reputación comunitaria y territorial. |
| 11 | Misiones narrativas y trabajos | **En desarrollo** | `scripts/missions.gd`, `scripts/story_missions.gd` | Taxi, domicilio, encargo + cadena narrativa original de Pasto. |
| 12 | Economía, billetera, tiendas e inventario | **En desarrollo** | `scripts/wallet.gd`, `scripts/player_stats.gd`, `scripts/interior_manager.gd` | Efectivo, banco, corresponsal bancario, compras e ítems consumibles. |
| 13 | Ciclo día y noche | **Implementado** | `scripts/daynight.gd`, `scripts/street_lamps.gd` | Sol, luna, estrellas, nubes, farolas dinámicas. |
| 14 | Clima dinámico (nublado, lluvia, niebla) | **Implementado** | `scripts/weather.gd`, `shaders/wet_surface.gdshader` | 5 estados, charcos, humedad global, partículas de lluvia. |
| 15 | Gráficos PBR y perfiles BAJO/MEDIO/ALTO/ULTRA | **Implementado** | `scripts/graphics_profiles.gd`, `shaders/*.gdshader` | GL Compatibility, sombras, LOD, vegetación y farolas escalables. |
| 16 | Sonido ambiental, lluvia y radio | **En desarrollo** | `scripts/ambience.gd`, `scripts/radio.gd` | Rumor urbano, pájaros, grillos, lluvia/viento/truenos procedurales, atenuación interior y radio local. |
| 17 | Interfaz profesional y controles Android | **En desarrollo** | `scripts/hud.gd`, `scripts/pause_menu.gd`, `scripts/touch_controls.gd`, `scripts/map_view.gd` | HUD, minimapa, mapa grande, menú de pausa/ajustes y controles táctiles. |
| 18 | Guardado y persistencia | **En desarrollo** | `scripts/save_system.gd` | Guardado JSON en `user://pasto_save.json` (`F5`/`F6` y menú de pausa). |
| 19 | Rendimiento y multiplataforma | **Implementado** | `scripts/graphics_profiles.gd`, `scripts/sector_manager.gd`, `docs/BUILD_AND_EXPORT.md` | Optimizado para GL Compatibility; falta medición FPS en GPU real. |
| 20 | Exportación Windows / Linux / Android | **En desarrollo** | `docs/BUILD_AND_EXPORT.md` | Procedimientos reproducibles documentados; requiere Godot Export Templates en build host. |
| 21 | Pruebas automatizadas y CI | **Probado** | `tools/validate_project.py`, `.github/workflows/ci.yml`, `tools/verify.gd`, `tools/play_test.gd` | Validador estático + geográfico + CI listos; pruebas de motor en CI/local con Godot 4. |
| 22 | Documentación completa | **Probado** | `README.md`, `docs/*.md`, `LEEME.txt` | Arquitectura, hoja de ruta, progreso, licencias y guía de compilación. |
