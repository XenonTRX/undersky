#!/bin/bash
# Starts a packaged game without a window, lets it build the world and open every file, and fails on any script error.
#   tests/export_check.sh /path/to/undersky.x86_64           (or UNDERSKY.exe, or UNDERSKY.app/Contents/MacOS/UNDERSKY)
#   tests/export_check.sh /path/to/Godot --main-pack /path/to/game.pck
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
real() { if command -v cygpath >/dev/null; then cygpath -m "$1"; else echo "$1"; fi; }   # Windows wants C:/...
D="$(mktemp -d)"
(cd "$HERE/.." && git ls-files assets core game ui | grep -E '\.(gd|gdshader|gdshaderinc|tscn|tres|png|glb|wav|ogg)$') >"$D/files.txt"
cd "$D"   # away from the project, or it would find the loose files
"$@" --headless -- --dev --max=240 --profile=export --bot="$(real "$HERE/bots/export_probe.gd")" --list="$(real "$D/files.txt")" >"$D/log" 2>&1
CODE=$?
grep -E "^\[(dev|probe)\]" "$D/log"
if [ $CODE -ne 0 ] || ! grep -q "^\[dev\] PASS" "$D/log" || grep -qE "SCRIPT ERROR|Parse Error|Failed loading|Invalid (call|access)" "$D/log"; then
  echo "EXPORT CHECK FAILED (exit $CODE)"; grep -E "ERROR|rror:" "$D/log" | sort | uniq -c | head -20; tail -15 "$D/log"; exit 1
fi
echo "EXPORT CHECK OK"
