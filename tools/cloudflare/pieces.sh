#!/usr/bin/env bash
# Publishes a folder of the game's pieces on Cloudflare, replacing what was there: the folder must hold every piece
# still in use, as the branch web-data does (tools/dev/publish-data.sh, which calls this).
# Usage: tools/cloudflare/pieces.sh <folder>
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
if [ -n "${CI:-}" ] && [ -z "${CLOUDFLARE_API_TOKEN:-}" ]; then
  echo "::warning::No CLOUDFLARE_API_TOKEN: the pieces are only on GitHub Pages, and every player downloads them from there."
  exit 0
fi
out=$(mktemp -d); trap 'rm -rf "$out"' EXIT
find "$1" -maxdepth 1 -type f -regextype posix-extended -regex '.*/[0-9a-f]{64}' -exec cp {} "$out" \;
# Any page may ask for a piece. No Cache-Control here: these headers also go on a 404, and a browser would keep that
# too (a piece takes a moment to reach every Cloudflare server); web/delivery.js keeps the pieces itself.
printf '/*\n  Access-Control-Allow-Origin: *\n' > "$out/_headers"
npx --yes wrangler@4 deploy --config "$here/wrangler.jsonc" --assets "$out"
