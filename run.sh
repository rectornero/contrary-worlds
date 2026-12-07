#!/bin/bash
# ./run.sh check            rule checks (headless)
# ./run.sh shots [plan]     screenshots into ./shots/ (see tests/shots.gd)
# ./run.sh                  play
G=${GODOT:-/tmp/claude-0/godot/Godot_v4.5.1-stable_linux.x86_64}
cd "$(dirname "$0")"
[ -x "$G" ] || tools/godot_setup.sh
[ -d .godot/imported ] || timeout 600 "$G" --headless --path . --import >/dev/null 2>&1
case "$1" in
	check) CW_FRESH=1 "$G" --headless --path . --script res://tests/check.gd ;;
	shots) CW_FRESH=1 timeout 300 xvfb-run -a -s "-screen 0 1280x720x24" "$G" --rendering-driver opengl3 --resolution 1280x720 --path . --script res://tests/shots.gd -- "$2" 2>&1 | grep -vE "ALSA|^\s*$|audio" ;;
	*) "$G" --path . ;;
esac
