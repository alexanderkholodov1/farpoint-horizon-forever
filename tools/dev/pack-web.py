"""Cuts the exported web game for free hosting: run by tools/dev/export-web.sh after Godot's export.

build/web/index.wasm and index.pck become gzip pieces in build/web/data/, each named by the SHA-256 of its bytes, and
the page gets the list of them (web/delivery.js reads it). Firebase never receives data/ (firebase.json ignores it): it
is published apart (docs/guides/web-delivery.md). On this machine the pieces come from data/ itself.
"""
import gzip
import hashlib
import json
import re
import shutil
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WEB = ROOT / (sys.argv[1] if len(sys.argv) > 1 else "build/web")     # build/tour for tools/dev/tour-web.sh
PIECE = 8 * 1024 * 1024     # before compression: under every free host's limit per file (Cloudflare's is 25 MiB)

data = WEB / "data"
shutil.rmtree(data, ignore_errors=True)
data.mkdir()


def cut(raw: bytes):
    packed = gzip.compress(raw, 9, mtime=0)     # mtime=0: the same bytes always give the same name
    sha = hashlib.sha256(packed).hexdigest()
    (data / sha).write_bytes(packed)
    return [sha, len(packed)]


files = {}
with ThreadPoolExecutor() as pool:
    for name in ("index.wasm", "index.pck"):
        raw = (WEB / name).read_bytes()
        pieces = list(pool.map(cut, [raw[i:i + PIECE] for i in range(0, len(raw), PIECE)]))
        files[name] = {"size": len(raw), "pieces": pieces}
        (WEB / name).unlink()

listing = {"hosts": json.loads((ROOT / "web" / "hosts.json").read_text(encoding="utf-8")), "files": files}
(data / "files.json").write_text(json.dumps(listing), encoding="utf-8")
page = (WEB / "index.html").read_text(encoding="utf-8")
# A build opened from this machine reads its own data/ folder; the published page reads the hosts.
value = ("Object.assign(%s, /^(localhost|127\\.|192\\.168\\.|10\\.)/.test(location.hostname) ? { hosts: [\"data/\"] } : {})"
         % json.dumps(listing, separators=(",", ":")))
page, n = re.subn(r"/\*FP_FILES\*/null/\*FP_FILES\*/", lambda _: value, page)
if n != 1:
    sys.exit("pack-web: web/shell.html has no place for the list of files")
(WEB / "index.html").write_text(page, encoding="utf-8", newline="\n")
for f in ("delivery.js", "brand.woff2", "share.jpg"):
    shutil.copyfile(ROOT / "web" / f, WEB / f)
for f in ("index.png", *(p.name for p in WEB.glob("*.import"))):     # Godot's own splash and leftovers: the page has its own
    (WEB / f).unlink(missing_ok=True)

heavy = sum(p[1] for f in files.values() for p in f["pieces"])
light = sum(len(gzip.compress(p.read_bytes(), 9)) for p in WEB.iterdir() if p.is_file() and p.name != "share.jpg")     # only social networks fetch that one
print(f"First visit: {light / 1e3:.0f} KB from the page's host, {heavy / 1e6:.1f} MB from the data hosts "
      f"(engine {sum(p[1] for p in files['index.wasm']['pieces']) / 1e6:.1f}, game {sum(p[1] for p in files['index.pck']['pieces']) / 1e6:.1f})")
