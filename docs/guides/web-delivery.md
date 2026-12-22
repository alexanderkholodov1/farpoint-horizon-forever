# How the game reaches a browser

The game is on free hosting only. Firebase's free plan allows 360 MB of transfer a day, which was six first visits
when it served everything. So Firebase serves the page, and the two big files come from elsewhere.

| What | Where from | First visit |
|---|---|---|
| The page, its scripts, the icon | Firebase Hosting | 81 KB |
| The engine (`index.wasm`) | the data hosts, in pieces | 6.7 MB |
| The game's data (`index.pck`) | the data hosts, in pieces | 45.7 MB |

Measured on 2026-12-21; `tools/dev/export-web.sh` prints the numbers of each build.

## The pieces
- `tools/dev/pack-web.py` cuts the two files into pieces of 8 MiB, compresses each one with gzip and names it by the
  SHA-256 of its bytes. The page carries the list.
- `web/delivery.js` answers Godot's two requests: it downloads the pieces, four at a time, checks each one against its
  name, and keeps it in the browser. A second visit downloads nothing; a new version downloads only what changed.
- A piece that is slow, missing or damaged is asked from the next host of `web/hosts.json`, three rounds over all of
  them; then the loading screen says what happened and offers to try again. To add a host, serve the same files with
  `Access-Control-Allow-Origin: *` and add its address to that list.
- On localhost and on a local network the pieces come from the build itself (`data/`).

## GitHub Pages
The one data host today. `tools/dev/publish-data.sh <channel>` writes the pieces to the branch `web-data`, which Pages
serves, and waits until every piece answers; the page is deployed only after that. The branch is one commit,
rewritten each time, with the pieces of the release, of `next` and of the version before each. Nobody else writes it.
Pages asks for less than 100 GB a month (a soft limit): about 1,900 first visits with today's weight. A second host
and lighter data raise it.

## The engine
Godot's own web template carries modules this game never uses. `tools/engine/build.sh` builds one with only what it
needs (39.5 to 27.1 MB, 10.1 to 6.7 compressed), and applies the patches in `tools/engine/patches/`.
`compile-shaders-on-use.patch` compiles a shader variant when it is first drawn: the stock engine compiles default
variants the game never draws, and on Windows that froze the first start for about 80 seconds.

GitHub builds it (`.github/workflows/engine.yml`) when the recipe changes and publishes it as a pre-release named by
the recipe's hash; `tools/engine/get.sh` downloads it for an export. If a script needs a module that is missing, the
export runs but the browser's console shows a parse error: add the module to `tools/engine/build.sh`.
