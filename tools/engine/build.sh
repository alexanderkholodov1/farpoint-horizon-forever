#!/usr/bin/env bash
# Builds the game's own Godot web template: Godot's official source with the small changes of tools/engine/patches/ (each
# says why), compiled with only the modules the game uses, so a player downloads a smaller engine. Runs on Linux (CI: .github/actions/engine).
# What is left out and why it is safe: docs/guides/web-delivery.md. A piece that starts using a module that is off here
# (physics, navigation, networking, video, GLTF or JPG read at run time) turns it on in OPTIONS.
# Usage: tools/engine/build.sh <work folder> <output .zip>   (needs git, scons and an activated emsdk)
set -euo pipefail
GODOT_TAG=4.7.2-stable
work=$1; out=$(realpath -m "$2")
here=$(cd "$(dirname "$0")" && pwd)

OPTIONS=(
  platform=web target=template_release arch=wasm32 threads=no production=yes use_closure_compiler=yes debug_symbols=no
  # nodes and servers the game never creates
  disable_physics_2d=yes disable_physics_3d=yes disable_navigation_2d=yes disable_navigation_3d=yes disable_xr=yes
  deprecated=no vulkan=no openxr=no brotli=no graphite=no minizip=no disable_overrides=yes
  # modules: none except the ones the game uses
  modules_enabled_by_default=no
  module_gdscript_enabled=yes          # the game's code
  module_freetype_enabled=yes          # the fonts
  module_text_server_adv_enabled=yes   # OpenType features: the clocks' fixed-width figures (scripts/ui/kit.gd font_num)
  module_svg_enabled=yes               # the icons of Godot's default theme
  module_webp_enabled=yes              # imported textures
  module_ogg_enabled=yes module_vorbis_enabled=yes   # the music
  module_noise_enabled=yes             # terrain and materials
  module_regex_enabled=yes             # links in the credits
)

mkdir -p "$work"
[ -d "$work/godot" ] || git clone -q --depth 1 --branch "$GODOT_TAG" https://github.com/godotengine/godot.git "$work/godot"
cd "$work/godot"
git checkout -q -- .
for p in "$here"/patches/*.patch; do git apply --verbose "$p"; done
scons -j"$(nproc)" progress=no ${SCONS_CACHE_DIR:+cache_path="$SCONS_CACHE_DIR"} "${OPTIONS[@]}" ${ENGINE_EXTRA:-}
mkdir -p "$(dirname "$out")"
cp bin/godot.web.template_release.wasm32.nothreads.zip "$out"
unzip -l "$out"
