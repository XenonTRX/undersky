#!/bin/bash
# Play the game.
source "$(dirname "$0")/env.sh"
exec "$GODOT" --path "$ROOT"
