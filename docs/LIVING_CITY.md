# GTA PASTO — Bloque D: Ciudad Viva Conectada

**Fecha:** 2026-12-16  
**Rama:** `agy/pasto-complete-development`  
**Motor:** Godot `4.7.2.stable.official.ed1daf0bf` (`gl_compatibility`)  

## 1. Arquitectura de Conectividad Urbana

En lugar de sistemas desconectados, Bloque D enlaza los subsistemas de movilidad, seguridad y población de San Juan de Pasto:

| Vínculo | Archivos | Comportamiento implementado |
|---|---|---|
| **Semáforos → Tráfico** | `scripts/traffic_lights.gd`, `scripts/traffic.gd` | `TrafficLights.instance.should_stop_vehicle(pos, dir)` evalúa la zona de línea de pare (`7..19 m`) y fase ortogonal (`N-S` vs `E-O`, ciclo 34 s: 14 s Verde / 3 s Amarillo / 17 s Rojo). Los vehículos ya dentro del cruce (`< 7 m`) despejan sin bloqueo. Incluye protección anti-deadlock (`20 s`). |
| **Semáforos → Peatones** | `scripts/traffic_lights.gd`, `scripts/pedestrian.gd` | Peatones cercanos (`< 65 m`, modo caminata normal) consultan `should_stop_pedestrian(pos, dir)` en la zona peatonal (`6..13 m`), pausan la animación de paso en rojo y retoman al cambiar a verde. |
| **Semáforos → Patrullas** | `scripts/police_car.gd` | Patrullas fuera de persecución (`mode != "chase"`) respetan los semáforos en rojo; durante persecución activa (`mode == "chase"`) mantienen prioridad de emergencia. |
| **Transporte Público Urbano (Ruta T1)** | `scripts/bus_transit.gd`, `scripts/world.gd` | 3 buses urbanos azules/blancos (`CarModel.build_bus` + sombra de contacto + ruedas giratorias + letrero `Label3D`) recorren un corredor de ida y vuelta sobre el grafo vial real (`AStar2D` de OpenStreetMap): **Terminal de Transportes ↔ Hospital Civil (Cra 24) ↔ Plaza de Nariño (Centro) ↔ Pandiaco ↔ Universidad de Nariño (Torobajo)**. Realizan paradas de 6 s con figura visible de abordaje/descenso, conteo de pasajeros y cumplimiento de semáforos. |
| **IA Escalonada por Proximidad + Densidad Dinámica** | `scripts/ai_director.gd`, `scripts/pedestrian.gd` | Clasificación en 3 tiers: `near` (`< 65 m`, percepción completa), `mid` (`65..140 m`, rutina de caminata), `far` (`> 140 m`, abstracción a 4 Hz). `compute_density_cap(barrio, hour)` ajusta `Pedestrian.dynamic_max_active` entre `36` (Centro al mediodía) y `10` (periferia en madrugada). |
| **Corrección visual HUD** | `scripts/hud.gd` | Detectada en la inspección de video real: `lbl_help` (ayuda F1) se solapaba con `lbl_job` en la franja superior. Ahora inicia oculto (se activa con `F1`) y desplazado a `y=74` sin colisionar con el banner de misiones. |

> **Nota de fidelidad:** Las vías, intersecciones y ubicaciones de paraderos provienen del mapa real de San Juan de Pasto (OpenStreetMap). El código «Ruta T1», frecuencia, horarios y ocupación de pasajeros son **simulación del juego** y no replican un itinerario oficial vigente del SETP Pasto.

## 2. Validación Automatizada (`tools/test_living_city.gd`)

Ejecutada en Godot 4.7.2 (`gl_compatibility`):
- **Resultado:** **17 PASS / 0 FAIL**
- Verificaciones confirmadas:
  - 48 intersecciones semaforizadas activas y sincronizadas.
  - Detención en rojo (`N-S`) y paso libre en verde (`E-O`); vehículos `< 7 m` despejan el cruce.
  - Detención peatonal en cruce con luz roja.
  - Tráfico vehicular real obedeciendo semáforos (`+14` eventos en prueba corta).
  - `BusTransit` con 3 buses sobre **464 nodos reales** y 9 marcadores de paradero; parada real completada con abordaje (`stops=1, boarded=4`).
  - `PoliceCar` respeta rojo en patrulla/retorno y mantiene prioridad en `chase`.
  - `AIDirector` audita tiers `near/mid/far` y densidad dinámica (`Centro 12:00 = 36` vs `Nueva Aranda 03:30 = 10`).

## 3. Evidencia en Video Real (GPU AMD Radeon Vega, 1280×720)

Capturado en sesión X11 real (`DISPLAY=:0`, `AMD Radeon Graphics (radeonsi, raven, ACO)`, `gl_compatibility`, perfil `BAJO`) mediante `tools/demo_living_city_video.gd` + `ffmpeg x11grab`:

- **Archivo local (no versionado por tamaño):** `/tmp/pasto_living_city_2min.mp4`
- **Verificación `ffprobe`:** `1280×720`, `24 fps`, `2880 frames`, duración exacta `120.000 s`, tamaño `64,18 MB`.
- **Telemetría registrada durante los 2 minutos reales:**
  - `veh_stops = 298` eventos de parada vehicular en semáforo rojo.
  - `bus_stops = 7` paradas completadas por buses de la Ruta T1.
  - `bus_boarded = 21` pasajeros abordados en paraderos reales.
- **Cuadros de prueba inspeccionados visualmente:**
  - `/tmp/pasto_living_city_frame1_intersection.png` (Calle 16 / Centro a las 10:30)
  - `/tmp/pasto_living_city_frame2_bus.png` (Bus Ruta T1 `20/36 pax` circulando por Carrera 25 frente a edificio comercial con balcón)
  - `/tmp/pasto_living_city_frame3_plaza.png` (Plaza de Nariño a las 18:21 con templo iluminado, farolas con halo y lluvia)

### Reproducibilidad
```bash
DISPLAY=:0 ~/Applications/Godot/Godot_v4.7.2-stable_linux.x86_64 \
  --path . --rendering-method gl_compatibility --resolution 1280x720 --position 0,0 \
  --script res://tools/demo_living_city_video.gd
```
