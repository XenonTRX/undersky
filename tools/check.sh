#!/bin/bash
# Import and parse every script, then run the independent checks side by side: unit tests in three parts, a headless
# world boot, and a two-peer network session. Non-zero exit = broken.  FAST=1 skips the network session.
source "$(dirname "$0")/env.sh"
cd "$ROOT"
take_slot check 2
D="$(mktemp -d)"
PORT=$((20000 + RANDOM % 20000))   # several worktrees may be checking at once
T0=$SECONDS; "$GODOT" --path . --headless --import >"$D/import" 2>&1; echo "[time] $((SECONDS - T0))s" >>"$D/import"
declare -a NAMES PIDS
start() { local n="$1"; shift; ( local t=$SECONDS; "$@"; local r=$?; echo "[time] $((SECONDS - t))s"; exit $r ) >"$D/$n" 2>&1 & NAMES+=("$n"); PIDS+=("$!"); }
for n in 0 1 2; do start unit_$n "$GODOT" --path . --headless --script res://tests/run_tests.gd -- --shard=$n/3; done
start boot env HEADLESS=1 tools/run.sh --max=75 --profile=check --quit=3
if [ -z "$FAST" ]; then
  BOT=res://tests/bots/net_probe.gd
  start net_host env HEADLESS=1 tools/run.sh --max=75 --host --load_delay=4 --port=$PORT --profile=check_h --bot=$BOT
  start net_join env HEADLESS=1 tools/run.sh --max=75 --join=127.0.0.1 --port=$PORT --profile=check_c --bot=$BOT
fi
BAD=0
for i in "${!PIDS[@]}"; do wait "${PIDS[$i]}" || { BAD=1; echo "FAILED: ${NAMES[$i]}"; }; done
for f in "$D"/*; do grep -HE "^(\[test\]|\[file\]|\[time\]|\[dev\] (PASS|FAIL))" "$f" | sed "s|$D/||"; done
ERR=$(cat "$D"/* | grep -E "SCRIPT ERROR|Parse Error|Compile Error|ERROR: Failed|Invalid (call|access)" | sort | uniq -c | head -40)
[ -n "$ERR" ] && echo "--- errors" && echo "$ERR" && cat "$D"/* | grep -A3 -E "SCRIPT ERROR|Parse Error" | head -60
rm -rf "$D"
[ $BAD -eq 0 ] && [ -z "$ERR" ] && echo "CHECK OK" && exit 0
echo "CHECK FAILED"; exit 1
