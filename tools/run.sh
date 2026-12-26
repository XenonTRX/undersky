#!/bin/bash
# Launch straight into the game with the dev harness. Options: see core/dev.gd
#   tools/run.sh --island=halcyon --mode=car --shots=3,6 --out=/tmp/shot --quit=7
#   HEADLESS=1 tools/run.sh --bot=res://tests/bots/x.gd     (no window, no screenshots)
source "$(dirname "$0")/env.sh"
RES="${RES:-1280x720}"
if [ -n "$HEADLESS" ]; then exec "$GODOT" --path "$ROOT" --headless -- --dev "$@"; fi
take_slot gpu 2
exec "$GODOT" --path "$ROOT" --windowed --resolution "$RES" --audio-driver "${AUDIO:-Dummy}" -- --dev "$@"
