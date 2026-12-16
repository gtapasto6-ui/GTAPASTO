# Compilación, Exportación y Objetivos de Rendimiento — GTA PASTO

## Plataformas Objetivo

- **Windows (x86_64):** Renderizador `GL Compatibility` (`opengl3`).
- **Linux (x86_64):** Renderizador `GL Compatibility` (`opengl3`).
- **Android (arm64-v8a / GLES3):** Renderizador `GL Compatibility` con controles táctiles automáticos (`TouchControls`).

## Preparación del Entorno de Exportación

1. Instalar **Godot 4.3+** (Standard) y sus **Export Templates** oficiales correspondientes a la versión exacta del editor.
2. Para Android:
   - Instalar OpenJDK 17 y Android SDK (Platform Tools + Build Tools + NDK r23c o recomendado por Godot 4).
   - Configurar keystore de firma en Godot (`Editor -> Editor Settings -> Export -> Android`).
3. Ejecutar la validación previa al empaquetado:
   ```bash
   python3 tools/validate_project.py
   ```
4. Ejecutar verificación en motor (**Godot 4.7.2-stable** recomendado, `--rendering-method gl_compatibility`):
   ```bash
   godot --headless --path . --editor --quit --verbose
   godot --headless --path . --rendering-method gl_compatibility --script res://tools/test_streaming.gd
   godot --headless --path . --rendering-method gl_compatibility --script res://tools/test_phase6.gd
   godot --headless --path . --rendering-method gl_compatibility --script res://tools/verify.gd -- /tmp/pasto_verify
   godot --headless --path . --rendering-method gl_compatibility --script res://tools/play_test.gd -- car /tmp/pasto_car
   godot --headless --path . --rendering-method gl_compatibility --script res://tools/play_test.gd -- police /tmp/pasto_police
   godot --headless --path . --rendering-method gl_compatibility --script res://tools/play_test.gd -- mission /tmp/pasto_mission
   godot --headless --path . --rendering-method gl_compatibility --script res://tools/bench.gd -- /tmp/pasto_bench 11 3 0 0
   ```

## Medición Real de Referencia (Fase 6.3 — Streaming + Caché, Headless)

- **Entorno:** Godot `4.7.2.stable.official.ed1daf0bf`, Linux x86_64, 2 vCPU, 9,6 GiB RAM, `--headless --rendering-method gl_compatibility` (sin GPU/ventana).
- **Evolución de carga y RAM:**
  - Fase 6.1 (monolítico): carga `30.156 ms`, RAM estática `944 MB`.
  - Fase 6.2 (optimización CPU/CityBuilder): carga `15.508 ms`, RAM estática `936–944 MB`.
  - Fase 6.3 (3,135 km², streaming 250×250 m + `WorldCache`): carga `11.240 ms` frío / `7.959 ms` caliente (`8.195 ms` en `bench.gd`), RAM `678,3–799 MB`.
  - Fase 7 (48,000 km², sin streaming de vías/landmarks/terreno): carga `31.209 ms`, RAM `1.107–1.178 MB`.
  - Fase 7.1 (**48,000 km²**, streaming total terreno + vías + landmarks + edificios + caché PSEC v2): carga **`12.547 ms`** en `bench.gd` (**-59,8 %**; `16.699 ms` frío / `12.989 ms` caliente en `profile_load.gd`), RAM estática **`590,5 MB`** en arranque (`626–699 MB` en recorrido, **-45 %**), sector `(0,0)` completo `145,4 ms` frío → `19,4 ms` caliente (`7,5×`).

## Procedimiento de Validación Visual en Escritorio Linux Mint (con GPU AMD Radeon Vega)

Desde una sesión gráfica activa (`DISPLAY` o `WAYLAND_DISPLAY` configurado):
```bash
cd /home/johanxinho/GTAPASTO
# 1) Benchmark gráfico real en perfil BAJO (guarda capturas PNG y mide FPS/draw calls reales en GPU)
~/Applications/Godot/Godot_v4.7.2-stable_linux.x86_64 --path . --rendering-method gl_compatibility --script res://tools/bench.gd -- /tmp/pasto_gpu_bajo 11 3 0 0
# 2) Sesión interactiva jugable
~/Applications/Godot/Godot_v4.7.2-stable_linux.x86_64 --path . --rendering-method gl_compatibility
```
- **Nota:** Al ejecutarse sin GPU (`draw_calls = 0`), los FPS finales con renderizado real deben medirse en un equipo con GPU y sesión gráfica activa.

## Exportación por Línea de Comandos (CI / Local — Bloque E)

El repositorio incluye la plantilla limpia [tools/export_presets.template.cfg](../tools/export_presets.template.cfg) (sin credenciales ni rutas locales; `export_presets.cfg` está en `.gitignore`) con los tres presets oficiales:
1. **`Linux/X11`** (`x86_64`, `gl_compatibility`, `build/linux/gtapasto.x86_64`)
2. **`Windows Desktop`** (`x86_64`, `gl_compatibility`, `build/windows/gtapasto.exe`)
3. **`Android`** (`arm64-v8a`, `gl_compatibility` / GLES3, `co.gtapasto.sanjuandepasto`, `min_sdk=24`, `target_sdk=34`, modo inmersivo horizontal, **sin permiso `INTERNET`** porque todo el juego opera 100 % offline)

### Estado Real de Exportación en Este Equipo (Verificado 2026-12-16)

| Plataforma | Preset y Configuración | Prerrequisitos en este equipo | Estado honesto |
|---|---|---|---|
| **Linux (x86_64)** | Listo (`tools/export_presets.template.cfg`) | `~/.local/share/godot/export_templates/4.7.2.stable/` **vacío** | **Bloqueado (faltan Export Templates 4.7.2)** |
| **Windows (x86_64)** | Listo (`tools/export_presets.template.cfg`) | `~/.local/share/godot/export_templates/4.7.2.stable/` **vacío** | **Bloqueado (faltan Export Templates 4.7.2)** |
| **Android (APK/AAB)** | Listo (`canvas_items`/`expand`, `TouchControls`, `ChaseCam` touch drag, `NOTIFICATION_APPLICATION_PAUSED`, `NOTIFICATION_WM_GO_BACK_REQUEST`, perfil por defecto `BAJO`) | `adb` instalado (`/usr/bin/adb`), pero **faltan Export Templates 4.7.2, OpenJDK 17 (`java`/`keytool`) y Android SDK (`ANDROID_HOME`)** | **Bloqueado (sin Templates/JDK/SDK; no instalados sin autorización)** |

> **Regla de honestidad:** Ningún binario Linux, Windows ni APK Android se marca como «Exportado» hasta instalar las plantillas oficiales y generar/verificar el artefacto ejecutable real.

### Procedimiento Exacto para Generar Binarios (tras instalar Export Templates / SDK)

```bash
# 1) Copiar plantilla de presets (ignorado por Git)
cp tools/export_presets.template.cfg export_presets.cfg
mkdir -p build/linux build/windows build/android

# 2) Instalar Export Templates oficiales 4.7.2 en ~/.local/share/godot/export_templates/4.7.2.stable/
#    (desde Godot Editor -> Editor -> Manage Export Templates, o descarga oficial de godotengine.org)

# 3) Exportar Linux y Windows
~/Applications/Godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path . --export-release "Linux/X11" build/linux/gtapasto.x86_64
~/Applications/Godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path . --export-release "Windows Desktop" build/windows/gtapasto.exe

# 4) Para Android (requiere OpenJDK 17 + Android SDK + debug.keystore configurado en Editor Settings):
~/Applications/Godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path . --export-debug "Android" build/android/gtapasto.apk
adb install -r build/android/gtapasto.apk
```

## Objetivos Medibles de Rendimiento

> Estos son objetivos de referencia que deben verificarse con `tools/bench.gd` en hardware real (no se consideran alcanzados sin medición directa).

| Perfil | Dispositivo Objetivo | FPS Objetivo | Memoria RAM Máx. | Distancia Ciudad | Farolas Activas | Partículas Lluvia |
|---|---|---|---|---|---|---|
| **BAJO** | Android gama media / PC integrada | ≥ 30 FPS | ≤ 1,5 GB | 750 m | 2 | 600 |
| **MEDIO** | PC portátil / GPU gama entrada | ≥ 45–60 FPS | ≤ 2,2 GB | 1.100 m | 4 | 1.200 |
| **ALTO** | PC gamer gama media (GTX 1660 / RX 6600) | ≥ 60 FPS | ≤ 3,0 GB | 1.500 m | 6 | 2.200 |
| **ULTRA** | PC gama alta (RTX 3060+ / RX 6700+) | ≥ 60 FPS | ≤ 4,0 GB | 2.000 m | 8 | 3.400 |

## Expansión Geográfica (Territorio Exclusivo de Pasto)

Para sumar nuevos sectores de Pasto desde OpenStreetMap manteniendo el origen real (Plaza de Nariño) y el relieve SRTM real:

```bash
cd tools
python3 convert_osm.py --sumar osm/nuevo_sector_pasto.osm
python3 build_terrain.py --dem N01W078.hgt.gz
cd ..
python3 tools/validate_project.py
```

## Validación Gráfica Real en Linux (Fase 7.2)

Probado en **Linux Mint (X11 `:0`)** con **Godot 4.7.2-stable**, `--rendering-method gl_compatibility`, resolución `1280×720` y GPU **AMD Radeon Graphics (Vega / `radeonsi`, OpenGL 4.6 Mesa 25.2.8, 2048 MB VRAM)**:

```bash
# Benchmark GPU automatizado + capturas PNG de QA visual (0=BAJO, 1=MEDIO)
~/Applications/Godot/Godot_v4.7.2-stable_linux.x86_64 --path . --rendering-method gl_compatibility --resolution 1280x720 --script res://tools/gpu_bench_visual.gd -- /tmp/pasto_gpu_qa 0 45
~/Applications/Godot/Godot_v4.7.2-stable_linux.x86_64 --path . --rendering-method gl_compatibility --resolution 1280x720 --script res://tools/gpu_bench_visual.gd -- /tmp/pasto_gpu_qa 1 45
```

Resultados de referencia en AMD Radeon Vega (`1280×720`, Fase 8.1 con 5 Vertical Slices, 48 semáforos y 60 frames/zona):
- **BAJO:** `47,1 FPS` promedio / `19,7 FPS` 1% low (`60,7 FPS` Udenar, `51,3 FPS` Plaza de Nariño, `200–201 MB` VRAM, `339–356 MB` RAM).
- **MEDIO:** `29,7 FPS` promedio / `8,9 FPS` 1% low (`214–215 MB` VRAM, `351–375 MB` RAM).
