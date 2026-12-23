#!/usr/bin/env bash
# Puts this branch's whole game at a temporary public address, https://preview-farpoint-horizon.<account>.workers.dev,
# to play it on any device before it is released. Its pieces go to the same hosts as a release's, so it tests them too.
# Usage: tools/cloudflare/preview.sh        (after npx wrangler@4 login)
set -euo pipefail
cd "$(dirname "$0")/../.."
bash tools/dev/export-web.sh
bash tools/dev/publish-data.sh preview
out=$(mktemp -d); trap 'rm -rf "$out"' EXIT
find build/web -maxdepth 1 -type f ! -name '*.import' -exec cp {} "$out" \;
printf '/*\n  Cache-Control: no-cache\n  X-Robots-Tag: noindex\n' > "$out/_headers"
npx --yes wrangler@4 versions upload --config tools/cloudflare/wrangler.jsonc --assets "$out" --preview-alias preview
