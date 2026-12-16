# Licencias y Proveniencia Cartográfica — GTA PASTO

## Fuentes Cartográficas y Topográficas (Fase 7 — 48,000 km² de Pasto)

| Fuente | URL Oficial | Fecha de Descarga | Licencia | Uso / Transformación |
|---|---|---|---|---|
| **OpenStreetMap** | https://overpass.osm.lat/api/interpreter (`download.geofabrik.de/south-america/colombia/`) | 2026-12-15 | **ODbL** (© OpenStreetMap contributors) | 5.371 vías, 31.260 huellas de edificios (674 con altura real OSM, 30.586 con altura estimada proceduralmente), 958 POIs, 511 áreas/parques/canchas, 26 ríos/líneas recortados al polígono de 48,000 km² de Pasto. |
| **Geoportal Oficial de Pasto** | https://geoportal.pasto.gov.co/server/rest/services/Planeacion/Division_politico_administrativa/MapServer (Capa 1: `Barrios`) | 2026-12-15 | Datos abiertos públicos — Alcaldía de Pasto | 413 barrios oficiales integrados sobre los 38 barrios base (451 barrios totales con atributos `comuna` y `estrato`). *Nota del servicio oficial:* algunos límites de barrios se encuentran en proceso de actualización y no constituyen exactitud catastral definitiva. |
| **NASA SRTM GL1 (~30 m)** | https://step.esa.int/auxdata/dem/SRTMGL1/ (`N01W078.hgt.gz`) | Local (`tools/N01W078.hgt.gz`) | Dominio público (NASA / USGS) | Modelo Digital de Elevación muestreado y suavizado en rejilla continua `1000×1013` (`CELL=8,0 m`, mediana `2.671,4 m s.n.m.`, rango relativo `-356,2 m` a `+527,1 m`). No es un modelo de precisión arquitectónica. |

## Separación entre Datos Reales y Estimados
- **Datos reales:** Trazado y jerarquía de vías, huellas poligonales de edificios, ubicaciones de POIs/parques/ríos, nombres y centroides de barrios oficiales, y relieve topográfico SRTM + posición real del Volcán Galeras (`1.22111° N, -77.35917° W`).
- **Valores estimados / procedurales:** Alturas de los 30.586 edificios sin etiqueta `height`/`building:levels` en OSM (estimadas por tipología y cercanía a vías principales), fachadas/balcones/letreros vernáculos pastusos, y mapa `splat.png` derivado de pendiente y vías.

## Reproducibilidad sin Bloat en Git
Los archivos crudos descargados de Overpass (`~24 MB`) y el GeoJSON completo del Geoportal se procesan en `/tmp/gtapasto_gis/` (fuera del repositorio) mediante [tools/expand_pasto_48km2.py](tools/expand_pasto_48km2.py) (100 % Python stdlib) y se validan con [tools/validate_cartography.py](tools/validate_cartography.py).

## Tipografía, Audio y Propiedad Intelectual
- **Russo One (`fonts/RussoOne-Regular.ttf`):** Licencia SIL Open Font License (OFL). Ver `fonts/LICENCIA.txt`.
- **Audio y Radio:** Ver `audio/CREDITOS.txt`. Los efectos ambientales (ciudad, lluvia, viento, truenos, grillos, pájaros, pitos, disparos) son sintetizados proceduralmente en GDScript.
- **Identidad propia:** GTA PASTO es un proyecto original ambientado exclusivamente en San Juan de Pasto, Nariño, Colombia. No incluye ni redistribuye código, mapas, personajes ni música protegidos de terceros.
- **Producción artística original (Fases 8–8.1):** Los scripts procedurales `scripts/pasto_architecture.gd`, `scripts/centro_historico_slice.gd`, `scripts/vertical_slice_manager.gd`, `scripts/traffic_lights.gd` y `tools/blender/generate_pasto_assets.py` generan geometría y materiales PBR originales usando exclusivamente las texturas propias del repositorio (`textures/`). Las representaciones del Monumento a Antonio Nariño, templo del borde norte de Plaza de Nariño, Teatro Imperial, Campus Torobajo (Universidad de Nariño), Hospital Civil de Pasto y Terminal de Transportes son reconstrucciones arquitectónicas aproximadas basadas en las coordenadas y huellas cartográficas reales de Pasto.
