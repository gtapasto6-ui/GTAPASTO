# GTA PASTO — Organización de Recursos Artísticos (`assets/`)

Esta estructura organiza los recursos artísticos de producción (modelos GLB exportados desde Blender, materiales PBR y entornos) sin duplicar las carpetas existentes del proyecto (`textures/`, `shaders/`, `models/`, `audio/`).

## Estructura

- `assets/models/architecture/` — Módulos arquitectónicos republicanos y modernos de Pasto (balcones, cornisas, portones).
- `assets/models/landmarks/` — Edificios y monumentos emblemáticos de Pasto (Plaza de Nariño, Catedral/Templos, Udenar).
- `assets/models/props/` — Mobiliario urbano (faroles republicanos, bancas, señalización).
- `assets/materials/` — Biblioteca PBR compartida para `GL Compatibility` (gestionada en código por `scripts/pasto_architecture.gd`).
- `textures/` — Texturas albedo y normal maps existentes (asfalto, ladrillo, revoque, teja, adoquín, aceras).
- `models/` — Modelos 3D existentes de vehículos y personajes.
- `audio/` — Recursos de audio existentes y música local.

## Pipeline Blender → Godot

Cuando Blender 4.x esté instalado en el equipo, ejecutar:

```bash
blender --background --python tools/blender/generate_pasto_assets.py -- --out assets/models
```

Mientras Blender no esté instalado, la vertical slice del Centro Histórico (`scripts/centro_historico_slice.gd`) y las 10 familias arquitectónicas (`scripts/pasto_architecture.gd`) generan la geometría PBR directamente en Godot 4.7.2 con `GL Compatibility`.
