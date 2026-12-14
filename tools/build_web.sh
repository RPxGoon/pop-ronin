#!/usr/bin/env bash
# Builds the browser version of Pop Ronin from the Godot project.
#   tools/build_web.sh [output-folder]      (default: the repo root, for GitHub Pages)
# Needs Godot 4.8 on PATH as `godot` with the 4.8 Web export templates installed
# (Godot: Editor > Manage Export Templates > Download).
#
# Output: index.html (page + loader), index.js, index.wasm.gz (engine, gzipped:
# the page unpacks it), index.zip (the game itself: art, sound, scripts) and the
# two audio worklet scripts.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$(mkdir -p "${1:-$ROOT}" && cd "${1:-$ROOT}" && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

godot --headless --path "$ROOT/godot" --import >/dev/null 2>&1 || true
godot --headless --path "$ROOT/godot" --export-release "Web" "$TMP/index.html"
# The game data as a zip pack instead of .pck: smaller, and a type more web hosts serve.
rm -f "$TMP/index.pck"
godot --headless --path "$ROOT/godot" --export-pack "Web" "$TMP/index.zip"
python3 - "$TMP" <<'PY'
import json, os, re, sys
d = sys.argv[1]
p = os.path.join(d, "index.html")
html = open(p).read()
m = re.search(r"const GODOT_CONFIG = (\{.*?\});", html)
cfg = json.loads(m.group(1))
cfg["mainPack"] = "index.zip"
cfg["fileSizes"] = {"index.zip": os.path.getsize(os.path.join(d, "index.zip")),
                    "index.wasm": os.path.getsize(os.path.join(d, "index.wasm"))}
open(p, "w").write(html[:m.start(1)] + json.dumps(cfg) + html[m.end(1):])
PY
gzip -9 -n "$TMP/index.wasm"
rm -f "$TMP"/index.png "$TMP"/index.icon.png "$TMP"/index.apple-touch-icon.png

rm -f "$OUT"/index.wasm "$OUT"/index.pck "$OUT"/index.pck.gz
cp "$TMP"/index.* "$OUT"/
if [ "$OUT" != "$ROOT" ]; then
  mkdir -p "$OUT/icons" "$OUT/fonts"
  cp "$ROOT"/icons/*.png "$OUT/icons/"
  cp "$ROOT"/fonts/bungee-latin.woff2 "$OUT/fonts/"
  cp "$ROOT"/manifest.webmanifest "$ROOT"/sw.js "$OUT/"
fi

# New cache name every build so installed copies pick up the update.
STAMP="$(cat "$OUT"/index.wasm.gz "$OUT"/index.zip "$OUT"/index.html | sha1sum | cut -c1-10)"
sed -i -E "s/^const VERSION = .*/const VERSION = 'pop-ronin-$STAMP';/" "$OUT/sw.js"
echo "Built into $OUT"
ls -la "$OUT"/index.*
