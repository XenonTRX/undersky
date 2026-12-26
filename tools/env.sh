# Sourced by the other scripts. Override GODOT / BLENDER in your shell if yours live elsewhere.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="${GODOT:-$HOME/gamedev/godot_install/Godot.app/Contents/MacOS/Godot}"
BLENDER="${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}"
BPY="${BPY:-$(ls /Applications/Blender.app/Contents/Resources/*/python/bin/python3.* 2>/dev/null | head -1)}"

# take_slot <class> <n>: at most n heavy jobs of a class at once across every worktree on this machine.
# The slot belongs to this PID (which `exec` keeps), so it frees itself when the process dies.
take_slot() {
  local dir="${TMPDIR:-/tmp}/undersky-slots" i f waited=0
  mkdir -p "$dir"
  while :; do
    for ((i = 0; i < $2; i++)); do
      f="$dir/$1.$i"
      if [ -f "$f" ] && ! kill -0 "$(cat "$f" 2>/dev/null)" 2>/dev/null; then rm -f "$f"; fi
      if (set -C; echo $$ >"$f") 2>/dev/null; then return; fi
    done
    [ $waited -eq 0 ] && echo "[slot] waiting for a free $1 slot" >&2; waited=1
    sleep 0.5
  done
}
