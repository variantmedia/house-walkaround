#!/bin/sh
# Fails if any script has a warning. The editor shows these; a plain headless run keeps them to itself, so this one
# is run as the editor runs it, with -d.
cd "$(dirname "$0")/.."
out=$(timeout 120 godot --headless --path . -d res://tools/check_scripts.tscn < /dev/null 2>&1)
echo "$out" | grep -B1 "at: GDScript::reload" && { echo "FAILED: script warnings"; exit 1; }
echo "$out" | grep -E "SCRIPT ERROR|Parse Error|Failed to load" && exit 1
echo "$out" | grep -E "^[0-9]+ scripts" || { echo "$out" | tail -5; echo "FAILED: it never finished"; exit 1; }
