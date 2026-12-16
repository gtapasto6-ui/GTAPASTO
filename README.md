# GTA PASTO

Videojuego de mundo abierto ambientado **exclusivamente en San Juan de Pasto, Nariño, Colombia** (Valle de Atriz y Volcán Galeras), desarrollado en **Godot 4** (`GL Compatibility`) para Windows, Linux y Android.

## Características Principales

- **Mapa real de Pasto (48,001 km²):** Basado en OpenStreetMap, Geoportal Oficial de Pasto y relieve real SRTM (`N01W078`), con **31.260 edificios reales**, **5.371 vías** (`97,91 %` conectadas), **451 registros de barrios** (`432` oficiales del Geoportal + `19` sectores/conjuntos OSM), **958 POIs** y **663 sectores de 250×250 m** (Centro Histórico / Plaza de Nariño, Pandiaco, Torobajo / Universidad de Nariño, Terminal de Transportes, Nueva Aranda y horizonte del Volcán Galeras).
- **Producción artística y Vertical Slices urbanas (Fases 8–8.1):** 10 familias arquitectónicas deterministas (`PastoArchitecture`), 5 Vertical Slices con streaming por proximidad (`VerticalSliceManager`: Plaza de Nariño, Teatro Imperial, Universidad de Nariño Torobajo, Hospital Civil y Terminal de Transportes), 48 intersecciones con semáforos sincronizados (`TrafficLights`), faldones de contención en aceras de ladera y 6 interiores 3D amoblados.
- **Rendimiento verificado en GPU real (AMD Radeon Vega, Linux X11, OpenGL 4.6 Mesa 25.2.8, `1280×720`):** Perfil **BAJO** a **`47,1 FPS` promedio** (`1% low 19,7 FPS`, `60,7 FPS` en Udenar, `51,3 FPS` en Plaza de Nariño, `200–201 MB` VRAM, `339–356 MB` RAM); perfil **MEDIO** a **`29,7 FPS` promedio** (`1% low 8,9 FPS`, `214–215 MB` VRAM, `351–375 MB` RAM).
- **Arquitectura modular de mundo abierto:** Partición espacial por sectores (`SectorManager`), interiores 3D accesibles instanciados bajo demanda (`InteriorManager`), persistencia completa (`SaveSystem`) y estadísticas/inventario (`PlayerStats`).
- **Vehículos y transporte local:** Taxi Spark, Kia Picanto, Mazda Demio, Kia Sportage, Toyota Prius, Chevrolet Onix, motocicleta, buses y avioneta jugable en la Avenida Aranda, con sistema de daños y deformación real (`CarDamage`).
- **Inteligencia Artificial urbana:** Peatones con rutinas horarias y reacción climática (`AIDirector`), 95 pandillas territoriales distribuidas en los 38 barrios (`GangManager`), reputación comunitaria (`ReputationSystem`), diálogo pastuso contextual offline (`NPCDialogue`), policía con búsqueda de 1 a 5 estrellas y patrullas A* (`Wanted`).
- **Misiones y economía:** Trabajos dinámicos (taxi, domicilios en moto, encargos), misiones narrativas originales de Pasto (`StoryMissions`), billetera (efectivo/banco), corresponsal bancario, tiendas, restaurantes, droguería y taller.
- **Atmósfera y gráficos escalables:** Ciclo día/noche, clima pastuso dinámico (nublado, lluvia ligera/intensa, niebla, charcos), audio ambiental procedural con lluvia/viento/truenos, perfiles gráficos `BAJO / MEDIO / ALTO / ULTRA` (`F9`), menú de pausa (`ESC`) y controles táctiles para Android.

## Requisitos y Ejecución

1. Instala **Godot 4.3+** (Standard Edition).
2. Abre Godot → **Importar** → selecciona `project.godot`.
3. Espera la primera importación de recursos y presiona **F5** para jugar.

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

- [Hoja de Ruta Técnica](docs/ROADMAP.md)
- [Seguimiento de Progreso](docs/PROGRESS.md)
- [Arquitectura Técnica](docs/ARCHITECTURE.md)
- [Compilación y Exportación Multiplataforma](docs/BUILD_AND_EXPORT.md)
- [Licencias y Créditos](docs/LICENSES.md)
- [Historial de Versiones](LEEME.txt)
