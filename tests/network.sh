#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
GODOT=${GODOT:-godot}
"$GODOT" --headless --max-fps 60 -s tests/network.gd -- host "$@" &
host_pid=$!
sleep 0.8
"$GODOT" --headless --max-fps 60 -s tests/network.gd -- client "$@"
wait "$host_pid"
