#!/usr/bin/env bash
# Puts the game's own web engine in build/engine/, where the Web export preset expects it. Each recipe (build.sh and
# patches/) is built once by .github/workflows/engine.yml and kept as the asset of a pre-release named after it, so
# nobody compiles it to work on the game.
# Usage: tools/engine/get.sh          download it if this recipe's engine is not here yet
#        tools/engine/get.sh --name   print the recipe's name
set -euo pipefail
cd "$(dirname "$0")/../.."
name="engine-$(cat tools/engine/build.sh tools/engine/patches/*.patch | tr -d '\r' | sha256sum | cut -c1-12)"
[ "${1:-}" = "--name" ] && { echo "$name"; exit 0; }
dir=build/engine; zip=$dir/web_nothreads_release.zip
[ -f "$zip" ] && [ "$(cat "$dir/name" 2>/dev/null)" = "$name" ] && exit 0
mkdir -p "$dir"; touch build/.gdignore
url="https://github.com/alexanderkholodov1/farpoint-horizon-forever/releases/download/$name/web_nothreads_release.zip"
echo "Downloading the web engine $name"
if ! curl -fsSL --retry 3 -o "$zip.part" "$url"; then
  echo "The engine $name is not published yet: see the Engine workflow's run for this branch." >&2
  exit 1
fi
mv "$zip.part" "$zip"; echo "$name" > "$dir/name"
