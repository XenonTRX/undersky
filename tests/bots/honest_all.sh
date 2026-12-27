#!/bin/bash
# Plays all ten story jobs with honest_play.gd (no teleporting), N at a time (default 4). One line per job.
#   OUT=/tmp/x N=4 tests/bots/honest_all.sh [first_drop smash_and_grab ...]
cd "$(dirname "$0")/../.."
OUT="${OUT:-$(mktemp -d)}"; mkdir -p "$OUT"
ALL=(first_drop smash_and_grab hot_metal cold_corners air_mail weeping_choir soft_landing glass_ceiling dress_rehearsal keystone)
[ $# -eq 0 ] && set -- "${ALL[@]}"
for m in "$@"; do
  while [ "$(jobs -rp | wc -l)" -ge "${N:-4}" ]; do sleep 0.3; done
  for i in "${!ALL[@]}"; do [ "${ALL[$i]}" = "$m" ] && s=$i; done
  HEADLESS=1 tools/run.sh --bot=res://tests/bots/honest_play.gd --mission=$m --story=$s --fast=4 --max="${MAX:-170}" --limit="${LIMIT:-640}" --profile=hp_$m $FLAGS >"$OUT/$m.log" 2>&1 &
done; wait
for m in "$@"; do
  printf '%-16s %s  errors=%s\n' "$m" "$(grep -hE '^\[dev\] (PASS|FAIL)' "$OUT/$m.log" | head -1)" "$(grep -cE 'SCRIPT ERROR' "$OUT/$m.log")"
  grep -h 'SUMMARY' "$OUT/$m.log" | sed 's/.*SUMMARY [a-z_]*:/                   /'
done
