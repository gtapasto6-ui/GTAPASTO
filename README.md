# GTA PASTO

Videojuego de mundo abierto ambientado **exclusivamente en San Juan de Pasto, Nariño, Colombia** (Valle de Atriz y Volcán Galeras), desarrollado en **Godot 4** (`GL Compatibility`) para Windows, Linux y Android.

## Características Principales

- **Mapa real de Pasto (48,001 km²):** Basado en OpenStreetMap, Geoportal Oficial de Pasto y relieve real SRTM (`N01W078`), con **31.260 edificios reales**, **5.371 vías** (`97,91 %` conectadas), **451 registros de barrios** (`432` oficiales del Geoportal + `19` sectores/conjuntos OSM), **958 POIs** y **663 sectores de 250×250 m** (Centro Histórico / Plaza de Nariño, Pandiaco, Torobajo / Universidad de Nariño, Terminal de Transportes, Nueva Aranda y horizonte del Volcán Galeras).
- **Estabilidad de frametime y calidad gráfica (Fase 9 — Bloques A–C):** Streaming asíncrono en `WorkerThreadPool` con caché `PSEC v4`, consulta de calles `O(1)` (`nearest_street_name`), decisión de renderizador con evidencia (`gl_compatibility` supera a `mobile` Vulkan en ~2,8× FPS y −94 MB VRAM en AMD Vega), tonemapping **ACES + LUT andino** en `MEDIO`, sombras de contacto bajo vehículos, variación arquitectónica por manzana (`75×75 m`), camineras conformes al relieve en Plaza de Nariño y neblina fría andina matutina/nocturna.
- **Ciudad viva conectada (Fase 9 — Bloque D):** 48 intersecciones semaforizadas sincronizadas con vehículos (`Traffic`), peatones (`Pedestrian`) y patrullas (`PoliceCar`, prioridad de emergencia en `chase`), **transporte público urbano simulado (`BusTransit` Ruta T1)** recorriendo vías reales (`Terminal ↔ Hospital Civil ↔ Plaza de Nariño ↔ Pandiaco ↔ Udenar Torobajo`) con paradas y abordaje visible, e `AIDirector` escalonado en 3 tiers (`near/mid/far`) con densidad dinámica por barrio y hora.
- **Identidad visual comercial y Mapa Rockstar (Fase 13 — Bloques P1–L13):** Pantalla de arranque cinematográfica estilo Apple para **`johan-kenneth productions`** (`scenes/startup_splash.tscn`, logo vectorial/4K, chime armónico original), menú principal interactivo con Plaza de Nariño al atardecer (`scenes/main_menu.tscn`), **pantallas de carga animadas tipo GTA V** con 12 fotografías reales de Pasto y consejos locales (`scripts/loading_screen.gd`), sistema de UI unificado (`UITheme` Apple Dark + Naranja Pastuso `#E85D2C`, HUD minimalista `< 10 %`, notificaciones apiladas, menú de pausa y `SettingsMenu` persistente de 4 pestañas en `user://settings.cfg`), y **Mapa estilo Rockstar** con minimapa circular optimizado (`N/E/S/O`), 3 rutas A* alternativas (`Rápida / Alternativa / Tranquila`), 583 POIs vectoriales categorizados, 2.125 nombres de calles, búsqueda en vivo, filtros, marcadores propios (`⚑`) y preview fotográfico de hitos de Pasto. Ver [docs/BRANDING.md](docs/BRANDING.md) y [docs/LOADING_SCREENS.md](docs/LOADING_SCREENS.md).
- **Salto gráfico cinematográfico (Fase 12 — Bloques N1–N3):** Postprocesado fullscreen ligero (`shaders/postprocess_pasto.gdshader` + `PostProcessManager`: bloom controlado, sharpen adaptativo, split-toning cálido/frío, viñeta y grano temporal), **cielo procedural andino de 3 capas Perlin/Worley** (`shaders/sky_pasto.gdshader`), niebla de ladera sobre el Galeras (`shaders/hillside_fog.gdshader`), 24 decals urbanos y partículas ambientales (`AmbientDetails`), **Fake GI con luces de rebote** (`LightBudget`) y **3 `ReflectionProbe` estáticos**, mapas **ORM/normal maps**, **terreno triplanar** sin estiramiento en laderas, 22 texturas clave a resolución **2× con compresión VRAM (`S3TC/ETC2`)**, sombras de contacto en Plaza de Nariño y **perfil opcional `ULTRA` en `Forward+` (Vulkan: SDFGI, SSAO+SSIL, SSR, Volumetric Fog)** seleccionable desde `Ajustes` para GPUs dedicadas.
- **Rendimiento verificado en GPU real (AMD Radeon Vega, Linux X11, OpenGL 4.6 Mesa 25.2.8, `1280×720`):**
  - **Final Fase 12 (K12 — N1+N2+N3 completos, 60 s, `BAJO`):** **`47,2 FPS` promedio / `31,7 FPS` 1% low** (`min 19,8 FPS`, `p50=21,00 / p95=24,95 / p99=27,78 ms`, `RAM 378,5 MB`, **`VRAM 142,3 MB`**, arranque **`8,9–10,8 s`**, **0 caídas a un dígito**).
  - **Final Fase 12 (K12, 60 s, `MEDIO` con sombras `4096`, `ReflectionProbes`, Fake GI y bloom 17-tap):** **`38,4 FPS` promedio / `25,2 FPS` 1% low** (`min 18,0 FPS`, `RAM 373,8 MB`, **`VRAM 142,3 MB`**, arranque **`8,9 s`**, **0 caídas a un dígito**).
  - **Sesión continua de estrés 5 min (Fase 12 K12, 300 s, 13.401 frames, `BAJO`):** **`44,7 FPS` promedio / `25,1 FPS` 1% low** (`RAM 379,8 MB`, `VRAM 143,3 MB`).
- **Arquitectura modular de mundo abierto:** Partición espacial por sectores (`SectorManager`), interiores 3D accesibles instanciados bajo demanda (`InteriorManager`), persistencia completa (`SaveSystem`) y estadísticas/inventario (`PlayerStats`).
- **Vehículos y transporte local:** Taxi Spark, Kia Picanto, Mazda Demio, Kia Sportage, Toyota Prius, Chevrolet Onix, motocicleta, buses y avioneta jugable en la Avenida Aranda, con sistema de daños y deformación real (`CarDamage`).
- **Inteligencia Artificial urbana:** Peatones con rutinas horarias y reacción climática (`AIDirector`), 95 pandillas territoriales distribuidas en los 38 barrios (`GangManager`), reputación comunitaria (`ReputationSystem`), diálogo pastuso contextual offline (`NPCDialogue`), policía con búsqueda de 1 a 5 estrellas y patrullas A* (`Wanted`).
- **Misiones y economía:** Trabajos dinámicos (taxi, domicilios en moto, encargos), misiones narrativas originales de Pasto (`StoryMissions`), billetera (efectivo/banco), corresponsal bancario, tiendas, restaurantes, droguería y taller.
- **Atmósfera y gráficos escalables:** Ciclo día/noche, clima pastuso dinámico (nublado, lluvia ligera/intensa, niebla, charcos), audio ambiental procedural con lluvia/viento/truenos, perfiles gráficos `BAJO / MEDIO / ALTO / ULTRA` (`F9`), menú de pausa (`ESC`) y controles táctiles para Android.

## Requisitos y Ejecución

1. Instala **Godot 4.7.2** (Standard Edition).
2. Abre Godot → **Importar** → selecciona `project.godot`.
3. Espera la primera importación de recursos y presiona **F5** para jugar.

## Descargas / Binarios Empaquetados (Fase 13)

Los ejecutables generados se almacenan fuera del repositorio (`~/exports/`) para no inflar el historial Git. Se reproducen con [tools/export_presets.template.cfg](tools/export_presets.template.cfg) siguiendo [docs/BUILD_AND_EXPORT.md](docs/BUILD_AND_EXPORT.md):

- **Linux (`x86_64`):** `~/exports/gta_pasto_linux/gta_pasto.x86_64` (`70,11 MB`) + `gta_pasto.pck` (`194,00 MB`) — **Reexportado y probado en GPU real** (`10,42 s` de arranque, evidencia en `docs/evidence/exports/linux/`).
- **Windows (`x86_64`):** `~/exports/gta_pasto_windows/gta_pasto.exe` (`104,07 MB`) + `gta_pasto.pck` (`194,00 MB`) — **Reexportado y verificado PE32+ / `GDPC`** (prueba nativa en PC Windows pendiente).
- **Android (`arm64-v8a` + `x86_64`):** `~/exports/gta_pasto_android/gta_pasto.apk` (`241,70 MB`, `com.pasto.gta`, firmado v2+v3) — **Reexportado con Fase 13; `StartupSplash → MainMenu` verificado en emulador Android 34** (`docs/evidence/phase13_k13/`; prueba interactiva en teléfono físico pendiente).
- **Assets 3D Blender (`4.2.23 LTS`):** 5 modelos `.glb` con colisiones `-colonly` (`monumento_narino`, `udenar_totem`, `banca_plaza_narino`, `farol_republicano`, `semaforo_pasto`) **integrados en el mundo real** y validados visualmente antes/después en `docs/VISUAL_QA.md` (`5/5 PASS` en `test_blender_glb.gd`).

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
