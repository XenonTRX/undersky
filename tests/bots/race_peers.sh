#!/bin/bash
# Two copies of the game on this machine race each other: tests/bots/race_peers.sh [options for race_peers.gd]
cd "$(dirname "$0")/../.."
D="$(mktemp -d)"; PORT=$((20000 + RANDOM % 20000)); BOT=res://tests/bots/race_peers.gd
A="--mode=car --island=halcyon --max=${MAX:-150} --port=$PORT --bot=$BOT"
HEADLESS=1 tools/run.sh $A --host --profile=rp_h$PORT "$@" >"$D/host" 2>&1 & H=$!
HEADLESS=1 tools/run.sh $A --join=127.0.0.1 --profile=rp_c$PORT "$@" >"$D/guest" 2>&1 & G=$!
BAD=0; wait $H || BAD=1; wait $G || BAD=1
grep -hE "^\[(agree|place|peers)\]|^\[dev\] (PASS|FAIL)|SCRIPT ERROR" "$D/host" "$D/guest"
[ "$(grep -h '^\[agree\]' "$D/host")" = "$(grep -h '^\[agree\]' "$D/guest")" ] || { echo "the two sides saw a different field"; BAD=1; }
[ "$(grep -ho 'P[0-9]* of' "$D/host" | head -1)" = "$(grep -ho 'P[0-9]* of' "$D/guest" | head -1)" ] && { echo "both came in the same place"; BAD=1; }
[ -n "$KEEP" ] && cp "$D/host" "$KEEP.host" && cp "$D/guest" "$KEEP.guest"
rm -rf "$D"; [ $BAD = 0 ] && echo "RACE OK" || echo "RACE BAD"; exit $BAD
