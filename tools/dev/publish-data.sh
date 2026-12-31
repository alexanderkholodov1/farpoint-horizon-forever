#!/usr/bin/env bash
# Publishes the pieces of build/web/data/ (tools/dev/pack-web.py) on every data host (web/hosts.json: Cloudflare and
# GitHub Pages), before the page that asks for them goes to Firebase. The branch web-data holds one single commit,
# rewritten each time: the pieces of every channel (release, next, preview) and of the version before it, so a page
# someone still has open keeps finding its own.
# Nobody works on that branch; only this script writes it.
# Usage: tools/dev/publish-data.sh <channel>      (CI: release.yml and next-preview.yml, with push rights)
set -euo pipefail
cd "$(dirname "$0")/../.."
channel=$1
root=$(pwd); data=$root/build/web/data
[ -f "$data/files.json" ] || { echo "Build the web game first (tools/dev/export-web.sh)" >&2; exit 1; }
remote=$(git remote get-url origin)
auth=$(git config --get-all http.https://github.com/.extraheader || true)   # the token actions/checkout left, in CI
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
g() { if [ -n "$auth" ]; then git -c "http.https://github.com/.extraheader=$auth" "$@"; else git "$@"; fi; }

if ! g clone -q --depth 1 --branch web-data "$remote" "$work/site" 2>/dev/null; then
  if g ls-remote --exit-code --heads "$remote" web-data >/dev/null 2>&1; then echo "web-data exists but could not be read" >&2; exit 1; fi
  mkdir -p "$work/site"
fi
was=$(git -C "$work/site" rev-parse HEAD 2>/dev/null || true)
cd "$work/site"; rm -rf .git; mkdir -p channels; touch .nojekyll
now=channels/$channel.json; before=channels/$channel.before.json
[ "$channel" = release ] && rm -f channels/preview*.json     # what was played before the release is no longer needed
if [ -f "$now" ] && ! cmp -s "$now" "$data/files.json"; then mv "$now" "$before"; fi
cp "$data"/* .; mv files.json "$now"
cat channels/*.json | grep -oE '[0-9a-f]{64}' | sort -u > "$work/keep"
for f in *; do [ -f "$f" ] && ! grep -qx "$f" "$work/keep" && rm "$f"; done
echo "$(wc -l < "$work/keep") pieces, $(du -sh . | cut -f1) in all"
git init -q -b web-data
git add -- .
git -c user.name="github-actions[bot]" -c user.email="41898282+github-actions[bot]@users.noreply.github.com" \
  commit -qm "Pieces of the web game, written by tools/dev/publish-data.sh"
# only over the state it read: if the other channel published meanwhile, start again from what it left
if ! g push -q --force-with-lease="web-data:$was" "$remote" web-data; then
  [ "${2:-1}" -lt 4 ] || { echo "web-data could not be written" >&2; exit 1; }
  cd "$root"; rm -rf "$work"; exec bash tools/dev/publish-data.sh "$channel" $((${2:-1} + 1))
fi
# A push made with a workflow's own token starts no GitHub Pages build (GitHub's docs on GITHUB_TOKEN): ask for one.
[ -z "${CI:-}" ] || [ -z "${GITHUB_REPOSITORY:-}" ] || gh api -X POST "repos/$GITHUB_REPOSITORY/pages/builds" --silent

# Cloudflare gets the whole branch each time. If another channel wrote the branch meanwhile, its pieces go too.
while :; do
  bash "$root/tools/cloudflare/pieces.sh" "$work/site"
  sent=$(git rev-parse HEAD); g fetch -q --depth 1 "$remote" web-data
  [ "$(git rev-parse FETCH_HEAD)" = "$sent" ] && break
  git reset -q --hard FETCH_HEAD
done

for host in $(grep -oE 'https://[^"]+' "$root/web/hosts.json"); do
  case $host in *workers.dev/) [ -n "${CI:-}" ] && [ -z "${CLOUDFLARE_API_TOKEN:-}" ] && continue ;; esac   # pieces.sh warned
  for sha in $(grep -oE '[0-9a-f]{64}' "$data/files.json"); do
    for _ in $(seq 1 60); do
      have=$(curl -sfL "$host$sha" | sha256sum | cut -c1-64) || true
      [ "$have" = "$sha" ] && break
      sleep 5
    done
    [ "$have" = "$sha" ] || { echo "$host$sha is not served whole" >&2; exit 1; }
  done
  echo "Every piece answers from $host"
done
