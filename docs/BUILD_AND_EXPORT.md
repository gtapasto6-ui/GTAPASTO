# Compilación, Exportación y Distribución — GTA PASTO (Fases 10–12)

## 1. Cadena de Herramientas Instalada y Verificada (Bloque H)

Instalada en espacio de usuario (`~/.local/`, `~/Applications/`, `~/Android/Sdk/`, sin `sudo` destructivo ni archivos binarios versionados en el repositorio):

| Componente | Versión Exacta Verificada | Ruta Local | Integridad / Evidencia |
|---|---|---|---|
| **Godot Engine** | `4.7.2.stable.official.ed1daf0bf` | `~/Applications/Godot/Godot_v4.7.2-stable_linux.x86_64` | `godot --version` → `4.7.2.stable.official.ed1daf0bf` |
| **Godot Export Templates** | `4.7.2.stable` (`35` plantillas) | `~/.local/share/godot/export_templates/4.7.2.stable/` | SHA-512 oficial verificado (`ca4d71c4...ccb84079`); `version.txt = 4.7.2.stable`, incluye `linux_release.x86_64` (`71 MB`), `windows_release_x86_64.exe` (`105 MB`), `android_debug.apk` (`122 MB`), `android_release.apk` (`100 MB`) |
| **Temurin OpenJDK 17** | `17.0.21.1+2` | `~/Applications/jdk-17/` | `java -version` → `openjdk version "17.0.21.1"`; `debug.keystore` generado en `~/.android/debug.keystore` y copiado a `~/.local/share/godot/keystores/debug.keystore`; configurado en `editor_settings-4.7.tres` (`export/android/java_sdk_path`) |
| **Android SDK** | `cmdline-tools 13114758`, `platform-tools 37.0.3` (`adb 1.0.41`), `platforms;android-34`, `build-tools;34.0.0`, `emulator 37.3.10.0`, `system-images;android-34;google_apis;x86_64` | `~/Android/Sdk/` | `adb version` + `ls ~/Android/Sdk/platforms/android-34/` + `ls ~/Android/Sdk/build-tools/34.0.0/` verificados; configurado en `editor_settings-4.7.tres` (`export/android/android_sdk_path`) |
| **Blender 4.x** | `4.2.23 LTS` (`d0cbe84903e8`) | `~/Applications/blender/blender` | `blender --version` → `Blender 4.2.23 LTS` |

---

## 2. Exportación Multiplataforma Verificada (Bloque I → Reexportación Fase 12 K12)

Plantilla reproducible en el repositorio: [tools/export_presets.template.cfg](../tools/export_presets.template.cfg) (copiada localmente a `export_presets.cfg`, ignorado por `.gitignore`).  
Artefactos reexportados en **Fase 12 (Bloque K12)** con las mejoras gráficas N1+N2+N3, texturas 2× comprimidas VRAM (`S3TC/ETC2`) y optimizaciones Android fuera del repositorio en `~/exports/`:

| Plataforma | Artefacto(s) en `~/exports/` | Tamaño | SHA-256 (Fase 12 K12) | Verificación Técnica | Estado Honesto | Evidencia en Repo |
|---|---|---|---|---|---|---|
| **Linux (x86_64)** | `~/exports/gta_pasto_linux/gta_pasto.x86_64` + `gta_pasto.pck` | `70,11 MB` + `184,80 MB` | bin `d9f79ab8...c63` / pck `458758a9...7b7` | `EXIT=0`, ELF 64-bit x86-64. Ejecutado en GPU real AMD Radeon Vega (`DISPLAY=:0`, OpenGL 4.6 Mesa 25.2.8, `1280×720`); `[world] listo total_ms=8943` (**`8,94 s`**), 4 capturas de framebuffer frescas. | **Exportado y verificado en ejecución** | [export_build.log](evidence/exports/linux/export_build.log), [runtime_boot.log](evidence/exports/linux/runtime_boot.log), [linux_bin_0.png](evidence/exports/linux/linux_bin_0.png), [linux_bin_1.png](evidence/exports/linux/linux_bin_1.png), [linux_bin_2.png](evidence/exports/linux/linux_bin_2.png), [linux_bin_3.png](evidence/exports/linux/linux_bin_3.png) |
| **Windows (x86_64)** | `~/exports/gta_pasto_windows/gta_pasto.exe` + `gta_pasto.pck` | `104,07 MB` + `184,80 MB` | exe `4b6b00b1...dfa` / pck `458758a9...7b7` | `EXIT=0`, PE32+ GUI x86-64 verificado con `file`, cabecera `GDPC` en `.pck` y `sha256sum`. **Wine no está instalado** en el equipo Linux; ejecución interactiva en Windows nativo pendiente. | **Exportado (prueba nativa Windows pendiente)** | [export_build.log](evidence/exports/windows/export_build.log), [verify_artifact.log](evidence/exports/windows/verify_artifact.log) |
| **Android (APK)** | `~/exports/gta_pasto_android/gta_pasto.apk` | `232,50 MB` | apk `5096d079...ac1` | `EXIT=0`, `apksigner verify` v2+v3 OK, `com.pasto.gta`, `arm64-v8a` + `x86_64`, offline. Postprocesado fullscreen, niebla de ladera y `ReflectionProbe` se desactivan automáticamente en `OS.has_feature("android")`. Instalado (`adb install -> Success`) y arrancado en emulador Android 34 (`-gpu host`, OpenGL ES 3.1): **alcanzó 100 % (`[world] listo total_ms=86502`, `vehiculos_glb_precargados=0 vehiculos_glb_lazy=33`, `android_live_frame=1`) con 0 crashes**. Queda pendiente prueba táctil en teléfono físico `arm64-v8a`. | **Exportado, instalado y 100 % `[world] listo` en emulador (prueba en teléfono físico pendiente)** | [export_build.log](evidence/exports/android/export_build.log), [aapt_badging.txt](evidence/exports/android/aapt_badging.txt), [android_k12_logcat.log](evidence/phase12_k12/android_k12_logcat.log), [android_100.png](evidence/phase11_a2/android_100.png) |

### Correcciones Reales Descubiertas al Exportar y Probar en Android (Fases 10 y 11)
1. **`project.godot` — Compresión VRAM ETC2/ASTC:** Se habilitó `textures/vram_compression/import_etc2_astc=true` y se reimportaron las 54 texturas para compatibilidad real con GPUs móviles Android GLES3.
2. **`project.godot` — Límite de uniformes GLES3:** La prueba en emulador detectó `Fragment shader active uniforms exceed GL_MAX_FRAGMENT_UNIFORM_VECTORS` cuando `max_renderable_lights=48` / `max_lights_per_object=16`. Se calibró a `24 / 8` en escritorio y `16 / 4` en `.mobile`.
3. **`scripts/world.gd` + `scripts/pedestrian.gd` + `scripts/traffic.gd` + `scripts/props_builder.gd` — Carga perezosa total de `.glb` en Android (Bloque A2):** En `OS.has_feature("android")` los 33 vehículos de tráfico nacen con malla procedural ligera (`vehiculos_glb_precargados=0`, `vehiculos_glb_lazy=33`) y promueven su `.glb` bajo demanda al acercarse (`< 135 m`, tope `1/frame`); los carros parqueados en acera usan malla procedural ligera en Android; los peatones omiten la precarga síncrona masiva. Resultado en emulador: `stage=06_actors` cayó a **`6,6–7,1 s`**.
4. **`scripts/ambience.gd` + `scripts/car.gd` + `scripts/plane.gd` + `scripts/police_car.gd` — Fix de crash nativo `SIGSEGV (SEGV_ACCERR)` en `AudioTrack` (Bloque A2):** La telemetría en Android 34 expuso un fallo nativo `SIGSEGV` al leer pasado el final de un buffer `AudioStreamWAV` en bucle bajo el asignador endurecido Scudo de Android 14 (`loop_end = samples.size()`). Se añadió padding de seguridad de 32 muestras (64 bytes) y `loop_end = maxi(1, n - 4)` en todos los generadores `AudioStreamWAV` en bucle (y síntesis a `11025 Hz` en Android en `ambience.gd`), eliminando el crash por completo (`0` fallos).
5. **`scripts/world.gd` + `scripts/gang_manager.gd` + `scripts/gang_member.gd` — Cámara diferida y pandillas acotadas en Android (Bloque A2):** Se difirió `rig.cam.current = true` hasta después de `GraphicsProfiles.apply()` (evitando doble compilación de shaders con MSAA 4× durante la pantalla de carga; también aceleró el arranque de escritorio de `14,6 s` a **`10,1–10,7 s`**), se cacheó `ResourceLoader.exists()` por modelo en `GangMember`, se indexó `_bgrid` 250 m en `GangManager` y se limitó la población inicial en Android a los 64 barrios más cercanos (`stage=07_gangs` bajó de **`174,37 s` a `1,14 s`**).

### Comandos para Reproducir las Exportaciones
```bash
cp tools/export_presets.template.cfg export_presets.cfg
mkdir -p ~/exports/gta_pasto_linux ~/exports/gta_pasto_windows ~/exports/gta_pasto_android

~/Applications/Godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path . --export-release "Linux/X11" ~/exports/gta_pasto_linux/gta_pasto.x86_64
~/Applications/Godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path . --export-release "Windows Desktop" ~/exports/gta_pasto_windows/gta_pasto.exe
JAVA_HOME=~/Applications/jdk-17 ANDROID_HOME=~/Android/Sdk \
  ~/Applications/Godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path . --export-debug "Android" ~/exports/gta_pasto_android/gta_pasto.apk
```

---

## 3. Pipeline Blender 4.2.23 LTS → Godot 4.7.2 (Bloque J)

Ejecutado con:
```bash
~/Applications/blender/blender --background --python tools/blender/generate_pasto_assets.py -- --output assets/blender
~/Applications/Godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path . --rendering-method gl_compatibility --script res://tools/test_blender_glb.gd
```

Resultado de validación en Godot 4.7.2 (**5/5 PASS**):

| Archivo `.glb` | Tamaño | Mallas (`MeshInstance3D`) | Superficies PBR | Colisión `-colonly` (`CollisionShape3D`) |
|---|---:|---:|---:|---:|
| `assets/blender/landmarks/monumento_narino.glb` | `16 KB` | `6` | `6` | `1` |
| `assets/blender/landmarks/udenar_totem.glb` | `6,3 KB` | `3` | `3` | `1` |
| `assets/blender/props/banca_plaza_narino.glb` | `7,8 KB` | `4` | `4` | `1` |
| `assets/blender/props/farol_republicano.glb` | `20 KB` | `5` | `5` | `0` (luminaria aérea) |
| `assets/blender/props/semaforo_pasto.glb` | `8,5 KB` | `6` | `6` | `1` |

---

## 4. Validación y Pruebas Automatizadas (Bloque K)

```bash
# Validadores Python (3/3 PASS, 0 errores)
python3 tools/validate_project.py
python3 tools/validate_cartography.py
python3 tools/audit_roads_barrios_72.py

# 14 suites Godot 4.7.2 (13 núcleo + 1 Blender GLB -> 14/14 PASS)
~/Applications/Godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path . --rendering-method gl_compatibility --script res://tools/test_blender_glb.gd
```

Ver métricas de rendimiento completas en [docs/PERFORMANCE.md](PERFORMANCE.md).

---

## 5. Reexportación Final Verificada — Fase 13 (Bloque K13)

Todos los artefactos fueron regenerados fuera del repositorio en `~/exports/` tras integrar Branding (`johan-kenneth productions`), pantallas de carga GTA V, UI comercial y Mapa Rockstar:

| Plataforma | Artefacto (`~/exports/`) | Tamaño | SHA-256 | Estado de Verificación |
|---|---|---:|---|---|
| **Linux (`x86_64`)** | `gta_pasto_linux/gta_pasto.x86_64` | `70,11 MB` | `d9f79ab89b5ae369aeed11c6052d402e8218cd503bf85b4a235f9c30c46a7c63` | **Arrancado en GPU real Vega (`10,42 s`, 4 capturas en `docs/evidence/exports/linux/`)** |
| **PCK compartido** | `gta_pasto.pck` | `194,00 MB` | `6ffe8df98575a15717f22be49437ac8f59f12fd8e3b950560a168db8be9517a6` | Cabecera `GDPC` válida |
| **Windows (`x86_64`)** | `gta_pasto_windows/gta_pasto.exe` | `104,07 MB` | `4b6b00b1ffb09af64f2e7e159edbcf26ed4cfa720f998294d4d45bd161587dfa` | **PE32+ GUI x86-64 verificado** (`docs/evidence/exports/windows/verify_artifact.log`); prueba nativa en PC Windows pendiente |
| **Android (`arm64-v8a` + `x86_64`)** | `gta_pasto_android/gta_pasto.apk` | `241,70 MB` | `f77760902c2bf6529e55dfe19600ee4a00d03bda45a060654b895c7ede90307a` | **`apksigner` v2+v3 PASS; instalado y arrancado `StartupSplash → MainMenu` en emulador Android 34 (`docs/evidence/phase13_k13/`)**; prueba táctil en teléfono físico pendiente |
