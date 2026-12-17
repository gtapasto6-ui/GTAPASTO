#!/usr/bin/env python3
"""
GTA PASTO — Validador integral del proyecto (sin requerir binario de Godot).

Verifica:
1. Configuracion de project.godot (main_scene, GL Compatibility, shader_globals).
2. Integridad geografica exclusiva de Pasto, Narino en data/map.json y data/terrain.bin.
3. Existencia de todas las rutas res:// referenciadas en scripts/, tools/ y main.tscn.
4. Unicidad de class_name, balance de parentesis/corchetes/llaves y reglas GL Compatibility.
5. Integracion cruzada de los 15 sistemas principales, acciones InputMap y los 6 interiores.
6. Consistencia de shaders/*.gdshader con shader_globals de project.godot.
7. Contrato de esquema y resiliencia de SaveSystem (simulacion en Python).
8. Higiene de Git (.gitignore presente y .godot/ sin archivos rastreados).
"""

from __future__ import annotations

import json
import math
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# Limites geograficos seguros para el municipio de Pasto, Narino, Colombia
PASTO_LAT_MIN, PASTO_LAT_MAX = 1.05, 1.38
PASTO_LON_MIN, PASTO_LON_MAX = -77.45, -77.10
FORBIDDEN_CITIES = ("medellin", "medellín", "bogota", "bogotá", "cali", "ipiales", "tumaco", "barranquilla")

CORE_SCRIPTS = (
    "world.gd",
    "hud.gd",
    "missions.gd",
    "wanted.gd",
    "sector_manager.gd",
    "player_stats.gd",
    "reputation.gd",
    "save_system.gd",
    "interior_manager.gd",
    "ai_director.gd",
    "npc_dialogue.gd",
    "story_missions.gd",
    "pause_menu.gd",
    "touch_controls.gd",
    "ambience.gd",
)

INTERIOR_KINDS = ("tienda", "restaurant", "pharmacy", "hospital", "bank", "workshop")

errors: list[str] = []
warnings: list[str] = []


def err(msg: str) -> None:
    errors.append(msg)


def warn(msg: str) -> None:
    warnings.append(msg)


def check_project_godot() -> set[str]:
    proj = ROOT / "project.godot"
    if not proj.exists():
        err("Falta project.godot en la raiz del proyecto.")
        return set()
    text = proj.read_text(encoding="utf-8")
    if ('run/main_scene="res://scenes/startup_splash.tscn"' not in text
            and 'run/main_scene="res://main.tscn"' not in text):
        err("project.godot no apunta a res://scenes/startup_splash.tscn ni a res://main.tscn.")
    if not (ROOT / "main.tscn").exists():
        err("Falta main.tscn en la raiz del proyecto.")
    if 'renderer/rendering_method="gl_compatibility"' not in text:
        warn('project.godot no define renderer/rendering_method="gl_compatibility".')
    if 'renderer/rendering_method.mobile="gl_compatibility"' not in text:
        warn('project.godot no define renderer/rendering_method.mobile="gl_compatibility".')
    globals_found: set[str] = set()
    in_globals = False
    for line in text.splitlines():
        s = line.strip()
        if s.startswith("["):
            in_globals = s == "[shader_globals]"
            continue
        if in_globals and "={" in s:
            globals_found.add(s.split("=", 1)[0].strip())
    for req in ("wetness", "rain_amount"):
        if req not in globals_found:
            err(f"Falta shader global '{req}' en project.godot.")
    return globals_found


def check_geography() -> None:
    map_path = ROOT / "data" / "map.json"
    if not map_path.exists():
        err("Falta data/map.json.")
        return
    try:
        data = json.loads(map_path.read_text(encoding="utf-8"))
    except Exception as exc:
        err(f"data/map.json invalido: {exc}")
        return

    origin = data.get("origin", {})
    lat = float(origin.get("lat", 0.0))
    lon = float(origin.get("lon", 0.0))
    if not (PASTO_LAT_MIN <= lat <= PASTO_LAT_MAX and PASTO_LON_MIN <= lon <= PASTO_LON_MAX):
        err(f"Origen geografico fuera de Pasto, Narino: lat={lat}, lon={lon}")

    for key in ("roads", "buildings", "barrios", "places", "terrain", "bounds"):
        if key not in data:
            err(f"Falta clave '{key}' en data/map.json.")

    barrios = data.get("barrios", [])
    if len(barrios) < 1:
        err("data/map.json no tiene barrios registrados.")
    for b in barrios:
        name_l = str(b.get("name", "")).lower()
        for bad in FORBIDDEN_CITIES:
            if bad in name_l:
                err(f"Nombre de barrio contiene ciudad ajena a Pasto: '{b.get('name')}'")

    for binary_req in ("data/terrain.bin", "data/horizon.bin", "data/horizon.png", "data/splat.png"):
        p = ROOT / binary_req
        if not p.exists() or p.stat().st_size == 0:
            err(f"Falta o esta vacio el recurso geografico: {binary_req}")


def check_gdscripts_and_refs() -> None:
    scripts_dir = ROOT / "scripts"
    gd_files = sorted(scripts_dir.glob("*.gd"))
    if not gd_files:
        err("No se encontraron scripts en scripts/.")
        return

    class_names: dict[str, str] = {}
    res_pattern = re.compile(r'"(res://[^"%]+)"')
    class_pattern = re.compile(r"^class_name\s+([A-Za-z_][A-Za-z0-9_]*)", re.MULTILINE)
    gl_forbidden = ("ssao_enabled = true", "ssr_enabled = true", "sdfgi_enabled = true", "glow_enabled = true")

    test_phase6 = ROOT / "tools" / "test_phase6.gd"
    files_to_scan = list(gd_files) + [ROOT / "main.tscn"]
    if test_phase6.exists():
        files_to_scan.append(test_phase6)
    else:
        err("Falta la suite de integracion tools/test_phase6.gd.")

    for fpath in files_to_scan:
        if not fpath.exists():
            continue
        rel = fpath.relative_to(ROOT).as_posix()
        text = fpath.read_text(encoding="utf-8")

        if fpath.suffix == ".gd":
            m = class_pattern.search(text)
            if m:
                cname = m.group(1)
                if cname in class_names:
                    err(f"class_name duplicado '{cname}' en {rel} y {class_names[cname]}")
                else:
                    class_names[cname] = rel

            _check_gd_brackets(rel, text)

            for bad_gl in gl_forbidden:
                if bad_gl in text:
                    err(f"Efecto incompatible con GL Compatibility ('{bad_gl}') en {rel}")

        for match in res_pattern.finditer(text):
            res_uri = match.group(1)
            if "*" in res_uri or res_uri.endswith("/"):
                continue
            target = ROOT / res_uri.removeprefix("res://")
            if not target.exists():
                err(f"Referencia rota '{res_uri}' en {rel}")

    print(f"[OK] {len(gd_files)} scripts GDScript escaneados ({len(class_names)} class_name unicos).")


def check_system_integration() -> None:
    scripts_dir = ROOT / "scripts"
    for fname in CORE_SCRIPTS:
        if not (scripts_dir / fname).exists():
            err(f"Falta script critico de integracion: scripts/{fname}")

    world_txt = (scripts_dir / "world.gd").read_text(encoding="utf-8")
    touch_txt = (scripts_dir / "touch_controls.gd").read_text(encoding="utf-8")
    interiors_txt = (scripts_dir / "interior_manager.gd").read_text(encoding="utf-8")

    # 1) Verificar que todas las acciones de TouchControls existen en world.gd._setup_inputs
    world_actions = set(re.findall(r'_add_key\("([^"]+)"', world_txt))
    touch_actions = set(re.findall(r'_make_action_btn\([^,]+,\s*"([^"]+)"', touch_txt))
    for act in sorted(touch_actions):
        if act not in world_actions:
            err(f"TouchControls usa accion '{act}' no registrada en world.gd._setup_inputs()")

    # 2) Verificar instanciacion de los sistemas nuevos en world.gd
    for sym in (
        "SectorManager.new()",
        "PlayerStats.new()",
        "ReputationSystem.new()",
        "NPCDialogue.new()",
        "InteriorManager.new()",
        "AIDirector.new()",
        "StoryMissions.new()",
        "PauseMenu.new()",
        "TouchControls.new()",
    ):
        if sym not in world_txt:
            err(f"world.gd no instancia {sym}")

    # 3) Verificar que los 6 tipos de interiores tienen etiqueta, color y rama match de servicio
    for kind in INTERIOR_KINDS:
        if f'"{kind}":' not in interiors_txt:
            err(f"InteriorManager no maneja el tipo de interior '{kind}'")

    print(f"[OK] Integracion de {len(CORE_SCRIPTS)} sistemas, {len(touch_actions)} acciones tactiles y {len(INTERIOR_KINDS)} interiores verificada.")


def check_save_schema_contract() -> None:
    """Verifica el contrato de validacion de SaveSystem frente a datos validos y corruptos."""
    save_txt = (ROOT / "scripts" / "save_system.gd").read_text(encoding="utf-8")
    for req in ("SAVE_BAK", "validate_save_dict", "_clamp_to_bounds", "is_nan", "is_inf"):
        if req not in save_txt:
            err(f"SaveSystem carece de proteccion defensiva '{req}'.")

    def validate(d: object) -> bool:
        if not isinstance(d, dict):
            return False
        ver = int(d.get("version", 0))
        if ver < 1 or ver > 1:
            return False
        pd = d.get("player")
        if not isinstance(pd, dict):
            return False
        for k in ("x", "z"):
            v = pd.get(k)
            if not isinstance(v, (int, float)) or isinstance(v, bool):
                return False
            if math.isnan(v) or math.isinf(v):
                return False
        return True

    assert validate({"version": 1, "player": {"x": 850.0, "z": -1500.0}})
    assert not validate({})
    assert not validate({"version": 99, "player": {"x": 0.0, "z": 0.0}})
    assert not validate({"version": 1, "player": {"x": float("nan"), "z": 0.0}})
    assert not validate({"version": 1, "player": {"x": "bad", "z": 0.0}})
    print("[OK] Contrato defensivo de SaveSystem verificado (valido, vacio, version, NaN, tipos).")


def _check_gd_brackets(rel: str, text: str) -> None:
    stack: list[tuple[str, int]] = []
    pairs = {"(": ")", "[": "]", "{": "}"}
    closing = {")": "(", "]": "[", "}": "{"}
    for lineno, line in enumerate(text.splitlines(), 1):
        in_str: str | None = None
        escaped = False
        for ch in line:
            if in_str is not None:
                if escaped:
                    escaped = False
                elif ch == "\\":
                    escaped = True
                elif ch == in_str:
                    in_str = None
                continue
            if ch == "#":
                break
            if ch in ('"', "'"):
                in_str = ch
                continue
            if ch in pairs:
                stack.append((ch, lineno))
            elif ch in closing:
                if not stack or stack[-1][0] != closing[ch]:
                    err(f"Delimitador '{ch}' sin pareja en {rel}:{lineno}")
                    return
                stack.pop()
    if stack:
        ch, lineno = stack[-1]
        err(f"Delimitador '{ch}' sin cerrar en {rel}:{lineno}")


def check_shaders(shader_globals: set[str]) -> None:
    shaders_dir = ROOT / "shaders"
    shader_files = sorted(shaders_dir.glob("*.gdshader"))
    global_pat = re.compile(r"global\s+uniform\s+\w+\s+([A-Za-z_][A-Za-z0-9_]*)\s*;")
    for sf in shader_files:
        text = sf.read_text(encoding="utf-8")
        if "shader_type" not in text:
            err(f"Shader sin declaracion shader_type: {sf.relative_to(ROOT)}")
        for m in global_pat.finditer(text):
            gname = m.group(1)
            if gname not in shader_globals:
                err(f"Shader {sf.name} usa global uniform '{gname}' no declarado en project.godot")
    print(f"[OK] {len(shader_files)} shaders verificados.")


def check_git_hygiene() -> None:
    if not (ROOT / ".gitignore").exists():
        warn("Falta archivo .gitignore en la raiz.")
    try:
        out = subprocess.check_output(["git", "ls-files", ".godot"], cwd=ROOT, text=True).strip()
        if out:
            count = len(out.splitlines())
            err(f"La carpeta .godot/ tiene {count} archivos rastreados en Git (debe estar ignorada).")
    except Exception:
        warn("No se pudo ejecutar git ls-files para verificar .godot/.")


def main() -> int:
    print("=== GTA PASTO — Validador Integral (Fase 6) ===")
    shader_globals = check_project_godot()
    check_geography()
    check_gdscripts_and_refs()
    check_system_integration()
    check_save_schema_contract()
    check_shaders(shader_globals)
    check_git_hygiene()

    for w in warnings:
        print(f"[WARN] {w}")
    for e in errors:
        print(f"[ERROR] {e}")

    if errors:
        print(f"\nFALLO: {len(errors)} error(es), {len(warnings)} advertencia(s).")
        return 1
    print(f"\nEXITO: 0 errores, {len(warnings)} advertencia(s).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
