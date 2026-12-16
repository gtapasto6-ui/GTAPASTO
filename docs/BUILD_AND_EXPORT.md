# Compilación, Exportación y Distribución — GTA PASTO (Fase 10)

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

## 2. Exportación Multiplataforma Verificada (Bloque I)

Plantilla reproducible en el repositorio: [tools/export_presets.template.cfg](../tools/export_presets.template.cfg) (copiada localmente a `export_presets.cfg`, ignorado por `.gitignore`).  
Artefactos generados fuera del repositorio en `~/exports/`:

| Plataforma | Artefacto(s) en `~/exports/` | Tamaño | Verificación Técnica | Estado Honesto | Evidencia en Repo |
|---|---|---|---|---|---|
| **Linux (x86_64)** | `~/exports/gta_pasto_linux/gta_pasto.x86_64` + `gta_pasto.pck` | `70,1 MB` + `175,7 MB` | `EXIT=0`, ELF 64-bit x86-64. Ejecutado en GPU real AMD Radeon Vega (`DISPLAY=:0`, OpenGL 4.6 Mesa 25.2.8, `1280×720`); mundo 3D completo (Galeras, barrios, atardecer, `451` pandillas) renderizado con 4 capturas de framebuffer reales. | **Exportado y verificado en ejecución** | [export_build.log](evidence/exports/linux/export_build.log), [runtime_boot.log](evidence/exports/linux/runtime_boot.log), [linux_bin_0.png](evidence/exports/linux/linux_bin_0.png), [linux_bin_1.png](evidence/exports/linux/linux_bin_1.png), [linux_bin_2.png](evidence/exports/linux/linux_bin_2.png), [linux_bin_3.png](evidence/exports/linux/linux_bin_3.png) |
| **Windows (x86_64)** | `~/exports/gta_pasto_windows/gta_pasto.exe` + `gta_pasto.pck` | `104,1 MB` + `175,7 MB` | `EXIT=0`, PE32+ GUI x86-64 verificado con `file` y `sha256sum`. **Wine no está instalado** en el equipo Linux; ejecución interactiva en Windows nativo pendiente. | **Exportado (ejecución Windows nativa pendiente)** | [export_build.log](evidence/exports/windows/export_build.log), [verify_artifact.log](evidence/exports/windows/verify_artifact.log) |
| **Android (APK)** | `~/exports/gta_pasto_android/gta_pasto.apk` | `223,4 MB` | `EXIT=0`, firmado debug, `aapt dump badging`: `package='com.pasto.gta'`, `versionName='0.10.0'`, `sdkVersion=24`, `targetSdkVersion=36`, `native-code: 'arm64-v8a' 'x86_64'`, offline (`permissions/internet=false`). Instalado (`adb install -> Success`) y arrancado en frío en emulador Android 34 (`Status: ok`, `Displayed +6.1s`, `OpenGL ES 3.1` vía GPU host AMD Vega, `0` errores de shaders tras ajustar `limits/opengl/max_renderable_lights=24/16` y `max_lights_per_object=8/4`). Pantalla de carga verificada hasta `46%` y `92%` (`android_01_boot.png`, `android_02_world.png`; bajo SwiftShader alcanzó `[pandillas] 451 pandillas / 1907 integrantes`). **Nota honesta:** el paso final `92% → 100%` en emulador superó el timeout de 200 s; queda pendiente prueba interactiva en teléfono físico `arm64-v8a`. | **Exportado, instalado y arrancado en emulador (prueba en teléfono físico pendiente)** | [export_build.log](evidence/exports/android/export_build.log), [aapt_badging.txt](evidence/exports/android/aapt_badging.txt), [logcat_godot.log](evidence/exports/android/logcat_godot.log), [dumpsys_package.txt](evidence/exports/android/dumpsys_package.txt), [android_01_boot.png](evidence/exports/android/android_01_boot.png), [android_02_world.png](evidence/exports/android/android_02_world.png) |

### Correcciones Reales Descubiertas al Exportar y Probar en Android
1. **`project.godot` — Compresión VRAM ETC2/ASTC:** Se habilitó `textures/vram_compression/import_etc2_astc=true` y se reimportaron las 54 texturas para compatibilidad real con GPUs móviles Android GLES3.
2. **`project.godot` — Límite de uniformes GLES3:** La prueba en emulador detectó `Fragment shader active uniforms exceed GL_MAX_FRAGMENT_UNIFORM_VECTORS` cuando `max_renderable_lights=48` / `max_lights_per_object=16`. Se calibró a `24 / 8` en escritorio y `16 / 4` en `.mobile` (reduciendo además el coste de shaders en AMD Vega).
3. **`scripts/world.gd` + `scripts/pedestrian.gd` — Carga perezosa en Android:** Se omitió la precarga síncrona masiva de los 11 `.glb` de peatones al arrancar en `OS.has_feature("android")` (`ResourceLoader.exists(...)` en `Pedestrian.setup()`), manteniendo instanciación progresiva a `1/frame`.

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
