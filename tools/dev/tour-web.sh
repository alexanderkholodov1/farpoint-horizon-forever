#!/usr/bin/env bash
# Builds the web game with tests/look/webtour.tscn in place of its first scene, into build/tour/: it goes through every
# screen by itself and prints to the browser's console how long each one's frames take.
# Usage: tools/dev/tour-web.sh [webprobe] (what each frame of the heavy screens is spent on), then serve build/tour and open it with ?part=a, then ?part=b
set -euo pipefail
cd "$(dirname "$0")/../.."
keep=$(mktemp -d); cp project.godot export_presets.cfg "$keep"
trap 'cp "$keep/project.godot" "$keep/export_presets.cfg" .; rm -rf "$keep"' EXIT
sed -i "s|^run/main_scene=.*|run/main_scene=\"res://tests/look/${1:-webtour}.tscn\"|" project.godot
sed -i 's|exclude_filter="tests/\*, |exclude_filter="|' export_presets.cfg
bash tools/engine/get.sh
rm -rf build/tour && mkdir -p build/tour
bash tools/dev/godot.sh --headless --path . --export-release "Web" build/tour/index.html 2>&1 | tee "$keep/log"
if grep -q "SCRIPT ERROR" "$keep/log"; then echo "A script does not compile: nothing to measure" >&2; exit 1; fi
PY=python3; python3 --version >/dev/null 2>&1 || PY=python
"$PY" tools/dev/pack-web.py build/tour
