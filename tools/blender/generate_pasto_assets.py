#!/usr/bin/env python3
"""
GTA PASTO — Pipeline Blender 4.x -> Godot 4.7.2 (GLB / glTF 2.0 + LOD + Colisiones)

NOTA: Este script se ejecuta desde Blender cuando este instalado en el equipo:
    blender --background --python tools/blender/generate_pasto_assets.py -- --out assets/models

Genera activos modulares originales inspirados en San Juan de Pasto:
  1. assets/models/landmarks/monumento_narino.glb       (aproximacion arquitectonica Plaza de Narino)
  2. assets/models/landmarks/catedral_pasto_torre.glb   (torre campanario republicana aproximada)
  3. assets/models/architecture/balcon_republicano.glb  (modulo de balcon en madera y hierro forjado)
  4. assets/models/props/farol_republicano.glb          (farol colonial/republicano de doble globo)
  5. assets/models/props/banca_plaza_narino.glb         (banca urbana de hierro y madera)

Convenciones Godot 4:
  - Escala: 1 unidad Blender = 1 metro (Y-up automatico en exportador glTF 2.0).
  - Pivote: centro en la base (Z=0 en Blender -> Y=0 en Godot).
  - Colision simplificada: sufijo -colonly reconocido automaticamente al importar en Godot 4.
"""

import os
import sys

try:
    import bpy
except ImportError:
    print("ERROR: Este script requiere ejecutarse dentro de Blender (`blender --background --python ...`).")
    print("       Blender no esta instalado en este entorno; Godot usa scripts/centro_historico_slice.gd y scripts/pasto_architecture.gd.")
    sys.exit(0)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_mat(name, base_color, roughness=0.8, metallic=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    return mat


def add_box(name, loc, scale, mat=None):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    if mat:
        obj.data.materials.append(mat)
    return obj


def add_cyl(name, loc, r, h, verts=10, mat=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    if mat:
        obj.data.materials.append(mat)
    return obj


def export_glb(path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        export_yup=True,
        export_materials="EXPORT",
    )
    print(f"[blender] Exportado: {path}")


def build_monumento_narino(out_dir):
    clear_scene()
    m_stone = make_pbr_mat("AndeanStone", (0.76, 0.74, 0.70), 0.88, 0.0)
    m_bronze = make_pbr_mat("BronzeStatue", (0.36, 0.30, 0.18), 0.42, 0.82)
    add_cyl("Grada1", (0, 0, 0.14), 4.2, 0.28, 8, m_stone)
    add_cyl("Grada2", (0, 0, 0.42), 3.45, 0.28, 8, m_stone)
    add_cyl("Grada3", (0, 0, 0.70), 2.75, 0.28, 8, m_stone)
    add_box("PedestalBase", (0, 0, 1.45), (2.2, 2.2, 1.25), m_stone)
    add_box("PedestalFuste", (0, 0, 3.25), (1.55, 1.55, 1.95), m_stone)
    add_cyl("EstatuaCuerpo", (0, 0, 5.15), 0.40, 1.45, 10, m_bronze)
    add_cyl("Monumento-colonly", (0, 0, 2.5), 4.3, 5.0, 8, None)
    export_glb(os.path.join(out_dir, "landmarks", "monumento_narino.glb"))


def build_farol_republicano(out_dir):
    clear_scene()
    m_iron = make_pbr_mat("WroughtIron", (0.12, 0.13, 0.15), 0.45, 0.75)
    m_glass = make_pbr_mat("LampGlobe", (0.98, 0.94, 0.84), 0.25, 0.0)
    add_cyl("Base", (0, 0, 0.4), 0.18, 0.8, 8, m_iron)
    add_cyl("Poste", (0, 0, 2.5), 0.08, 3.8, 8, m_iron)
    add_box("Brazo", (0, 0, 4.35), (1.15, 0.07, 0.07), m_iron)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=6, radius=0.20, location=(-0.52, 0, 4.62))
    bpy.context.active_object.data.materials.append(m_glass)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=6, radius=0.20, location=(0.52, 0, 4.62))
    bpy.context.active_object.data.materials.append(m_glass)
    export_glb(os.path.join(out_dir, "props", "farol_republicano.glb"))


def build_banca_plaza(out_dir):
    clear_scene()
    m_wood = make_pbr_mat("WoodRepublican", (0.32, 0.19, 0.11), 0.72, 0.0)
    m_iron = make_pbr_mat("WroughtIron", (0.12, 0.13, 0.15), 0.45, 0.75)
    add_box("Asiento", (0, 0, 0.45), (2.1, 0.55, 0.08), m_wood)
    add_box("Espaldar", (0, -0.24, 0.80), (2.1, 0.07, 0.42), m_wood)
    add_box("PataIzq", (-0.85, 0, 0.25), (0.08, 0.52, 0.50), m_iron)
    add_box("PataDer", (0.85, 0, 0.25), (0.08, 0.52, 0.50), m_iron)
    add_box("Banca-colonly", (0, 0, 0.45), (2.1, 0.55, 0.90), None)
    export_glb(os.path.join(out_dir, "props", "banca_plaza_narino.glb"))


def build_semaforo_pasto(out_dir):
    clear_scene()
    m_pole = make_pbr_mat("SignalPole", (0.16, 0.17, 0.19), 0.65, 0.4)
    m_r = make_pbr_mat("LensRed", (0.98, 0.18, 0.15), 0.2, 0.0)
    m_y = make_pbr_mat("LensYellow", (1.0, 0.82, 0.12), 0.2, 0.0)
    m_g = make_pbr_mat("LensGreen", (0.15, 0.95, 0.30), 0.2, 0.0)
    add_box("Poste", (0, 0, 2.7), (0.18, 0.18, 5.4), m_pole)
    add_box("Brazo", (-1.4, 0, 5.2), (2.9, 0.14, 0.14), m_pole)
    add_box("Cabeza", (-2.4, 0, 4.95), (0.38, 0.34, 1.05), m_pole)
    # Lentes visibles desde ambos sentidos de circulacion (sobresalen +-0.20 m en Y)
    add_box("Rojo", (-2.4, 0.0, 5.25), (0.24, 0.40, 0.24), m_r)
    add_box("Amarillo", (-2.4, 0.0, 4.95), (0.24, 0.40, 0.24), m_y)
    add_box("Verde", (-2.4, 0.0, 4.65), (0.24, 0.40, 0.24), m_g)
    add_box("Semaforo-colonly", (0, 0, 2.7), (0.28, 0.28, 5.4), None)
    export_glb(os.path.join(out_dir, "props", "semaforo_pasto.glb"))


def build_totem_udenar(out_dir):
    clear_scene()
    m_conc = make_pbr_mat("AndeanStone", (0.76, 0.74, 0.70), 0.88, 0.0)
    m_blue = make_pbr_mat("UdenarBlue", (0.14, 0.34, 0.58), 0.75, 0.0)
    add_box("Base", (0, 0, 0.25), (4.8, 1.2, 0.5), m_conc)
    add_box("Cuerpo", (0, 0, 2.1), (4.2, 0.45, 3.2), m_blue)
    add_box("Remate", (0, 0, 3.85), (4.6, 0.72, 0.28), m_conc)
    add_box("Totem-colonly", (0, 0, 1.8), (4.6, 1.0, 3.6), None)
    export_glb(os.path.join(out_dir, "landmarks", "udenar_totem.glb"))


def main():
    out_dir = "assets/models"
    for flag in ("--out", "--output"):
        if flag in sys.argv:
            idx = sys.argv.index(flag)
            if idx + 1 < len(sys.argv):
                out_dir = sys.argv[idx + 1]
                break
    build_monumento_narino(out_dir)
    build_farol_republicano(out_dir)
    build_banca_plaza(out_dir)
    build_semaforo_pasto(out_dir)
    build_totem_udenar(out_dir)


if __name__ == "__main__":
    main()
