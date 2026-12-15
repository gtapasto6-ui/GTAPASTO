#!/bin/bash
# uso: tools/shoot.sh views.json prefijo
cd "$(dirname "$0")/.."
G=${GODOT:-../Godot_v4.3-stable_linux.x86_64}
timeout 280 xvfb-run -a -s "-screen 0 1360x625x24" $G --path . --rendering-driver opengl3 --resolution 1360x625 -s res://tools/photoshot.gd -- "$1" "$2" 2>&1 | grep -i "script error\|parse error\|^ERROR" | grep -v "surface_count\|is null" | head
