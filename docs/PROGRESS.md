# GTA PASTO — Seguimiento de Progreso (Fase 10 — Empaquetado y Distribución)

Estados oficiales:
- **Diseñado / Implementado / Integrado**: arquitectura y código operativos en el repositorio.
- **Validado estáticamente**: verificado por `tools/validate_project.py`, `tools/validate_cartography.py` y `tools/audit_roads_barrios_72.py` (0 errores).
- **Probado en Godot**: ejecutado con `EXIT=0` y 0 errores en **Godot 4.7.2-stable** (`gl_compatibility`).
- **Probado visualmente**: inspeccionado mediante capturas PNG o video real en sesión X11 con GPU real AMD Radeon Vega.
- **Sesión larga**: verificado en recorrido continuo de 5 minutos (`300 s`, `>15.000` frames) en GPU real a `1280×720`.
- **Exportado**: binario/APK compilado y ejecutado en plataforma destino (**actualmente Bloqueado por ausencia de Export Templates 4.7.2, OpenJDK 17 y Android SDK, no instalados sin autorización**).

> **Entorno final verificado (Fase 9 — Bloques A–G):** **Godot 4.7.2.stable.official.ed1daf0bf** (`gl_compatibility`), GPU real **AMD Radeon Graphics (radeonsi / RADV RAVEN, OpenGL 4.6 Mesa 25.2.8)** a `1280×720` (X11 `:0`), **13/13 suites Godot en verde**, **3/3 validadores Python (64 scripts, 61 `class_name`, 8 shaders, 0 errores)**, video real de **2 min (`120 s`, `2.880` frames)** de ciudad viva y sesión continua final de **5 min (`300 s`, `15.413` frames)** a **`51,4 FPS` prom / `25,0 FPS` 1% low** (`min 13,6 FPS`, 0 caídas a un dígito, `RAM 434,1 MB`, `VRAM 198,6 MB`).

| # | Departamento / Sistema | Estado Real Honesto | Evidencia Principal |
|---|---|---|---|
| 1 | Cartografía real de Pasto (48,001 km², SRTM, Galeras) | **Sesión larga / Probado visualmente** | `48,001 km²` (EPSG:3115), `31.260` edificios (`0` flotantes/enterrados), `5.371` vías (`97,91 %` conectadas), `451` barrios, `958` POIs; `test_pasto_48km2` + `test_phase71` (`17/17 PASS`). |
| 2 | Streaming asíncrono (`WorkerThreadPool`) y caché `PSEC v4` | **Sesión larga** | `test_streaming` (`15/15 PASS`, `nodos 99→99`, frío `81,2 ms → caliente 11,8 ms`); `5 min` continuo sin caídas a un dígito (`docs/PERFORMANCE.md`). |
| 3 | Renderizador, iluminación ACES/LUT y sombras de contacto | **Probado visualmente / Sesión larga** | Benchmark real `gl_compatibility` (`53,8 FPS` / `33,4` 1% low) vs `mobile` Vulkan (`18,4 FPS` / `11,1` 1% low) en `docs/RENDERER_DECISION.md`. |
| 4 | Fidelidad pastusa, 5 Vertical Slices y variación por manzana | **Probado visualmente** | Variación `75×75 m`, Plaza de Nariño con camineras sobre relieve y halos, tótem Udenar corregido, neblina andina; 8 capturas inspeccionadas en `docs/VISUAL_QA.md`. |
| 5 | Ciudad viva conectada (Semáforos + Tráfico + Peatones + Patrullas + Bus Ruta T1) | **Probado visualmente / Video 2 min** | `test_living_city` (`17/17 PASS`), video real `120 s` (`1280×720`, `298` paradas en rojo, `7` paradas de bus, `21` abordajes) en `docs/LIVING_CITY.md`. |
| 6 | IA escalonada (`AIDirector` near/mid/far) y diálogo offline | **Probado en Godot / Sesión larga** | Densidad dinámica (`Centro 12:00 = 36` vs `Periferia 03:30 = 10`), `451` pandillas / `1.907` integrantes, diálogo pastuso offline. |
| 7 | Interiores 3D accesibles (6 tipologías) | **Probado visualmente / Probado en Godot** | 6/6 tipologías (`tienda`, `restaurant`, `pharmacy`, `hospital`, `bank`, `workshop`) verificadas en `test_phase9_content` + `test_phase6` + captura GPU. |
| 8 | Misiones, Historia de Pasto y pinning de streaming | **Probado en Godot** | `play_test mission`, `test_phase9_content` (pinning de sector destino + guardia anti-duplicación de recompensas). |
| 9 | Economía (`Wallet` + `PlayerStats`) | **Probado en Godot** | Fuente única de verdad, clamp no negativo, conservación bancaria, compras/consumo auditados en `docs/ECONOMY_AUDIT.md`. |
| 10 | Guardado atómico, migración legacy y recuperación `.bak` | **Probado en Godot** | `test_phase9_content` + `test_phase6`: guardado heredado `v1` mínimo y recuperación automática ante JSON corrupto. |
| 11 | Policía, búsqueda (1–5 ★) y vehículos/daños | **Probado en Godot** | `play_test car`, `play_test police`, patrulla respeta rojo fuera de `chase` (`test_living_city`). |
| 12 | HUD, PauseMenu, Audio procedural y Controles táctiles Android | **Probado visualmente / Probado en Godot** | Solapamiento HUD F1 corregido; ciclo de vida Android (`NOTIFICATION_APPLICATION_PAUSED`, `NOTIFICATION_WM_GO_BACK_REQUEST`) y escalado `canvas_items/expand` en `test_export_android` (`12/12 PASS`). |
| 13 | Exportación Linux (`gta_pasto.x86_64`) | **Exportado y probado en ejecución** | `70,1 MB` + `175,7 MB .pck`; arrancado en AMD Radeon Vega (`OpenGL 4.6`, `1280×720`), 4 capturas reales (`docs/evidence/exports/linux/`). |
| 14 | Exportación Windows (`gta_pasto.exe`) | **Exportado (ejecución Windows nativa pendiente)** | `104,1 MB` + `175,7 MB .pck`; PE32+ x86-64 verificado (`docs/evidence/exports/windows/verify_artifact.log`); Wine no instalado. |
| 15 | Exportación Android (`gta_pasto.apk`, `com.pasto.gta`) | **Exportado y arrancado en emulador (dispositivo físico pendiente)** | `223,4 MB` (`arm64-v8a` + `x86_64`, offline); `adb install -> Success`, arrancado en Android 34 (`OpenGL ES 3.1` GPU host, 0 errores shader, capturas 46% y 92% + `logcat` + `dumpsys`). |
| 16 | Pipeline Blender `4.2.23 LTS` → `.glb` | **Probado en Godot (`5/5 PASS`)** | 5 `.glb` reales en `assets/blender/` con colisiones `-colonly` validados por `tools/test_blender_glb.gd`. |
| 17 | Regresión post-instalación (Bloque K) | **Sesión larga / Probado en Godot** | **14/14 suites Godot**, **3/3 validadores Python**, `BAJO 57,2 FPS / 26,0` 1% low, `MEDIO 52,0 FPS / 32,3` 1% low (`docs/PERFORMANCE.md`). |
