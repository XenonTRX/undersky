#!/bin/bash
# Plays jobs with mission_play.gd, six at a time. Arguments are groups: story contracts faults coop (default: all of them).
# Logs land in $OUT (default a temp dir); prints one line per job and exits non-zero if any of them failed.
cd "$(dirname "$0")/../.."
OUT="${OUT:-$(mktemp -d)}"; mkdir -p "$OUT"
BOT=res://tests/bots/mission_play.gd
JOBS=()
play() { local n="$1"; shift; JOBS+=("$n|$*"); }
STORY=(first_drop smash_and_grab hot_metal cold_corners air_mail weeping_choir soft_landing glass_ceiling dress_rehearsal keystone)
[ $# -eq 0 ] && set -- story contracts faults coop
for g in "$@"; do case "$g" in
  story) for i in "${!STORY[@]}"; do play "${STORY[$i]}" --mission=${STORY[$i]} --story=$i; done ;;
  contracts) for k in vault truck cores courier raid hunt relic; do play "job_$k" --contract=$k --story=4; play "late_$k" --contract=$k --story=10 --board=900; done ;;
  faults)
    play bust_story --mission=smash_and_grab --story=1 --fault=bust; play die_story --mission=weeping_choir --story=5 --fault=die
    play time_story --mission=glass_ceiling --story=7 --fault=time; play die_finale --mission=keystone --story=9 --fault=die
    play drop_story --mission=hot_metal --story=2 --fault=abandon
    play bust_job --contract=vault --story=4 --fault=bust; play die_job --contract=cores --story=4 --fault=die
    play time_job --contract=courier --story=4 --fault=time; play drop_job --contract=raid --story=4 --fault=abandon ;;
  courier) play job_courier --contract=courier --story=4; play late_courier --contract=courier --story=10 --board=900; play time_job --contract=courier --story=4 --fault=time ;;
  coop) play coop_glass "coop --mission=glass_ceiling --story=7"; play coop_keystone "coop --mission=keystone --story=9"; play coop_vault "coop --contract=vault --story=4" ;;
  *) play "$g" --mission=$g --story=$(printf '%s\n' "${STORY[@]}" | grep -n "^$g$" | cut -d: -f1 | awk '{print $1-1}') ;;
esac; done
one() {
  local n="${1%%|*}" a="${1#*|}" common="--bot=$BOT --time=3 --max=100 --limit=240"
  if [[ "$a" == coop* ]]; then
    local port=$((21000 + RANDOM % 20000)); a="${a#coop }"
    HEADLESS=1 tools/run.sh $common $a --crew=2 --host --port=$port --profile=mp_h_$n >"$OUT/$n.log" 2>&1 & local h=$!
    HEADLESS=1 tools/run.sh $common --join=127.0.0.1 --port=$port --load_delay=3 --profile=mp_c_$n >"$OUT/$n.join.log" 2>&1; wait $h
  else HEADLESS=1 tools/run.sh $common $a --profile=mp_$n >"$OUT/$n.log" 2>&1; fi
}
for j in "${JOBS[@]}"; do
  while [ "$(jobs -rp | wc -l)" -ge "${N:-6}" ]; do sleep 0.3; done
  one "$j" &
done; wait
BAD=0
for f in "$OUT"/*.log; do
  r=$(grep -hE '^\[dev\] (PASS|FAIL)' "$f" | head -1); e=$(grep -cE 'SCRIPT ERROR|Invalid (call|access)' "$f")
  [[ "$r" == *PASS* && $e -eq 0 ]] || BAD=1
  printf '%-22s %s%s\n' "$(basename "$f" .log)" "${r:-no result}" "$([ $e -gt 0 ] && echo "   ($e script errors)")"
done
echo "logs: $OUT"; [ $BAD -eq 0 ] && echo "MISSIONS OK" || { echo "MISSIONS FAILED"; exit 1; }
