# GTA PASTO

Videojuego de mundo abierto ambientado **exclusivamente en San Juan de Pasto, Nariño, Colombia** (Valle de Atriz y Volcán Galeras), desarrollado en **Godot 4** (`GL Compatibility`) para Windows, Linux y Android.

## Características Principales

- **Mapa real de Pasto (48,001 km²):** Basado en OpenStreetMap, Geoportal Oficial de Pasto y relieve real SRTM (`N01W078`), con **31.260 edificios reales**, **5.371 vías** (`97,91 %` conectadas), **451 registros de barrios** (`432` oficiales del Geoportal + `19` sectores/conjuntos OSM), **958 POIs** y **663 sectores de 250×250 m** (Centro Histórico / Plaza de Nariño, Pandiaco, Torobajo / Universidad de Nariño, Terminal de Transportes, Nueva Aranda y horizonte del Volcán Galeras).
- **Estabilidad de frametime y calidad gráfica (Fase 9 — Bloques A–C):** Streaming asíncrono en `WorkerThreadPool` con caché `PSEC v4`, consulta de calles `O(1)` (`nearest_street_name`), decisión de renderizador con evidencia (`gl_compatibility` supera a `mobile` Vulkan en ~2,8× FPS y −94 MB VRAM en AMD Vega), tonemapping **ACES + LUT andino** en `MEDIO`, sombras de contacto bajo vehículos, variación arquitectónica por manzana (`75×75 m`), camineras conformes al relieve en Plaza de Nariño y neblina fría andina matutina/nocturna.
- **Ciudad viva conectada (Fase 9 — Bloque D):** 48 intersecciones semaforizadas sincronizadas con vehículos (`Traffic`), peatones (`Pedestrian`) y patrullas (`PoliceCar`, prioridad de emergencia en `chase`), **transporte público urbano simulado (`BusTransit` Ruta T1)** recorriendo vías reales (`Terminal ↔ Hospital Civil ↔ Plaza de Nariño ↔ Pandiaco ↔ Udenar Torobajo`) con paradas y abordaje visible, e `AIDirector` escalonado en 3 tiers (`near/mid/far`) con densidad dinámica por barrio y hora.
- **Rendimiento verificado en sesión continua de 5 min en GPU real (AMD Radeon Vega, Linux X11, OpenGL 4.6 Mesa 25.2.8, `1280×720`):**
  - **Post-Fase 9 completo (Bloques A–F, 300 s, 15.413 frames, `BAJO`):** **`51,4 FPS` promedio / `25,0 FPS` 1% low** (`min 13,6 FPS`, `p50=18,71 / p95=26,49 / p99=32,64 ms`, `RAM 434,1 MB`, `VRAM 198,6 MB`, **0 caídas a un dígito**).
  - **Bloque A–B (`MEDIO`, 300 s, 13.590 frames):** **`45,3 FPS` promedio / `24,1 FPS` 1% low** (`min 12,6 FPS`, `RAM 368,1 MB`, `VRAM 198,7 MB`); `MEDIO` con ACES/LUT en Plaza de Nariño **`53,8 FPS` prom / `33,4 FPS` 1% low**.
- **Arquitectura modular de mundo abierto:** Partición espacial por sectores (`SectorManager`), interiores 3D accesibles instanciados bajo demanda (`InteriorManager`), persistencia completa (`SaveSystem`) y estadísticas/inventario (`PlayerStats`).
- **Vehículos y transporte local:** Taxi Spark, Kia Picanto, Mazda Demio, Kia Sportage, Toyota Prius, Chevrolet Onix, motocicleta, buses y avioneta jugable en la Avenida Aranda, con sistema de daños y deformación real (`CarDamage`).
- **Inteligencia Artificial urbana:** Peatones con rutinas horarias y reacción climática (`AIDirector`), 95 pandillas territoriales distribuidas en los 38 barrios (`GangManager`), reputación comunitaria (`ReputationSystem`), diálogo pastuso contextual offline (`NPCDialogue`), policía con búsqueda de 1 a 5 estrellas y patrullas A* (`Wanted`).
- **Misiones y economía:** Trabajos dinámicos (taxi, domicilios en moto, encargos), misiones narrativas originales de Pasto (`StoryMissions`), billetera (efectivo/banco), corresponsal bancario, tiendas, restaurantes, droguería y taller.
- **Atmósfera y gráficos escalables:** Ciclo día/noche, clima pastuso dinámico (nublado, lluvia ligera/intensa, niebla, charcos), audio ambiental procedural con lluvia/viento/truenos, perfiles gráficos `BAJO / MEDIO / ALTO / ULTRA` (`F9`), menú de pausa (`ESC`) y controles táctiles para Android.

## Requisitos y Ejecución

1. Instala **Godot 4.7.2** (Standard Edition).
2. Abre Godot → **Importar** → selecciona `project.godot`.
3. Espera la primera importación de recursos y presiona **F5** para jugar.

## Descargas / Binarios Empaquetados (Fase 10)

Los ejecutables generados se almacenan fuera del repositorio (`~/exports/`) para no inflar el historial Git. Se reproducen con [tools/export_presets.template.cfg](tools/export_presets.template.cfg) siguiendo [docs/BUILD_AND_EXPORT.md](docs/BUILD_AND_EXPORT.md):

- **Linux (`x86_64`):** `~/exports/gta_pasto_linux/gta_pasto.x86_64` (`70,1 MB`) + `gta_pasto.pck` (`175,7 MB`) — **Exportado y probado en GPU real** (evidencia en `docs/evidence/exports/linux/`).
- **Windows (`x86_64`):** `~/exports/gta_pasto_windows/gta_pasto.exe` (`104,1 MB`) + `gta_pasto.pck` (`175,7 MB`) — **Exportado y verificado PE32+** (prueba nativa Windows pendiente).
- **Android (`arm64-v8a` + `x86_64`):** `~/exports/gta_pasto_android/gta_pasto.apk` (`223,4 MB`, `com.pasto.gta`) — **Exportado, instalado y arrancado en emulador Android 34** (evidencia en `docs/evidence/exports/android/`; prueba interactiva en dispositivo físico pendiente).
- **Assets 3D Blender (`4.2.23 LTS`):** 5 modelos `.glb` con colisiones `-colonly` generados en `assets/blender/` y validados (`5/5 PASS`) en Godot 4.7.2.

## Controles Principales (PC)

| Tecla | Acción |
|---|---|
| `W A S D` / Flechas | Moverse / Conducir |
| `Shift` | Correr / Potencia avioneta |
| `Espacio` | Saltar / Freno de mano |
| `E` | Subir/bajar de vehículo / Entrar o salir de interiores / Interactuar |
| `Clic Izq / Clic Der / F` | Golpear / Guardia / Burlarse |
| `J` | Iniciar o cancelar trabajo (Taxi / Domicilio / Encargo) |
| `N` | Iniciar / avanzar misión de historia de Pasto |
| `M` / `X` / `G` | Mapa completo / Quitar destino GPS / Guía 3D |
| `V` / `R` / `H` | Cambiar vehículo / Reparar-reubicar / Pito |
| `P` / `I` | Ir a la avioneta / Invertir cabeceo |
| `Q` / `Z` | Radio pastusa / Siguiente tema |
| `T` / `C` / `F9` | Cambiar hora / Cambiar clima / Cambiar perfil gráfico |
| `F5` / `F6` | Guardado rápido / Carga rápida |
| `ESC` | Menú de pausa, configuración, inventario y estadísticas |
| `F1` | Mostrar/ocultar ayuda en pantalla |

## Validación y Pruebas

```bash
# Validación estática, cartográfica, red vial y barrios (48 km²)
python3 tools/audit_cartography_71.py
python3 tools/audit_roads_barrios_72.py
python3 tools/validate_cartography.py
python3 tools/validate_project.py

# Pruebas en Godot 4.7.2-stable (GL Compatibility)
godot --headless --path . --rendering-method gl_compatibility --script res://tools/test_phase71.gd
godot --headless --path . --rendering-method gl_compatibility --script res://tools/test_pasto_48km2.gd
godot --headless --path . --rendering-method gl_compatibility --script res://tools/test_streaming.gd
godot --headless --path . --rendering-method gl_compatibility --script res://tools/test_phase6.gd
godot --headless --path . --rendering-method gl_compatibility --script res://tools/verify.gd -- /tmp/verify
godot --headless --path . --rendering-method gl_compatibility --script res://tools/play_test.gd -- car /tmp/car
godot --headless --path . --rendering-method gl_compatibility --script res://tools/bench.gd -- /tmp/bench 11 3 0 0
godot --headless --path . --rendering-method gl_compatibility --script res://tools/profile_load.gd

# Benchmark gráfico real y QA visual (sesión X11/Wayland con GPU real, 1280x720)
~/Applications/Godot/Godot_v4.7.2-stable_linux.x86_64 --path . --rendering-method gl_compatibility --resolution 1280x720 --script res://tools/gpu_bench_visual.gd -- /tmp/pasto_gpu_qa 0 45

# Ejecución gráfica interactiva (requiere sesión X11/Wayland activa con GPU)
~/Applications/Godot/Godot_v4.7.2-stable_linux.x86_64 --path . --rendering-method gl_compatibility
```

## Documentación

- [Rendimiento y Estabilidad de Frametime (Bloque A/G)](docs/PERFORMANCE.md)
- [Decisión de Renderizador con Evidencia (Bloque B)](docs/RENDERER_DECISION.md)
- [QA Visual y Fidelidad Pastusa (Bloque C)](docs/VISUAL_QA.md)
- [Ciudad Viva Conectada y Video 2 min (Bloque D)](docs/LIVING_CITY.md)
- [Auditoría Económica y Contenido (Bloque F)](docs/ECONOMY_AUDIT.md)
- [Hoja de Ruta Técnica](docs/ROADMAP.md)
- [Seguimiento de Progreso](docs/PROGRESS.md)
- [Arquitectura Técnica](docs/ARCHITECTURE.md)
- [Compilación y Exportación Multiplataforma](docs/BUILD_AND_EXPORT.md)
- [Licencias y Créditos](docs/LICENSES.md)
- [Historial de Versiones](LEEME.txt)
