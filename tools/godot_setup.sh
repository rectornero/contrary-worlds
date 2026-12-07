#!/bin/bash
# Fetch Godot 4.5.1 (Linux) for headless checks and screenshots in a fresh container.
set -e
G=/tmp/claude-0/godot/Godot_v4.5.1-stable_linux.x86_64
mkdir -p "$(dirname "$G")"
curl -sSL -o "$(dirname "$G")/g.zip" https://github.com/godotengine/godot/releases/download/4.5.1-stable/Godot_v4.5.1-stable_linux.x86_64.zip
unzip -oq "$(dirname "$G")/g.zip" -d "$(dirname "$G")" && rm -f "$(dirname "$G")/g.zip"
