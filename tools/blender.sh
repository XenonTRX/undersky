#!/bin/bash
# Run a modelling script in background Blender: tools/blender.sh tools/blender/make_ships.py [args]
source "$(dirname "$0")/env.sh"
take_slot blender 2
S="$1"; shift
exec "$BLENDER" --background --factory-startup --python-exit-code 1 --python "$S" -- "$@"
