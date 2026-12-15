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
4. Ejecutar verificación en motor (requiere Godot 4.3+):
   ```bash
   godot --path . --rendering-driver opengl3 -s res://tools/test_phase6.gd
   godot --path . --rendering-driver opengl3 -s res://tools/verify.gd -- /tmp/pasto_verify
   godot --path . --rendering-driver opengl3 -s res://tools/bench.gd -- /tmp/pasto_bench
   ```

## Exportación por Línea de Comandos (CI / Local)

Una vez configurado `export_presets.cfg` en el editor de Godot (no versionado por contener rutas locales y credenciales de firma Android):

```bash
# Linux
godot --headless --export-release "Linux/X11" build/linux/gtapasto.x86_64

# Windows
godot --headless --export-release "Windows Desktop" build/windows/gtapasto.exe

# Android APK / AAB
godot --headless --export-release "Android" build/android/gtapasto.apk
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
