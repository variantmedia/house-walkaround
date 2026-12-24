#!/bin/bash
# Films the drone fly-through with sound: tools/film_flythrough.sh [WIDTHxHEIGHT] [FPS] [OUTPUT.avi]
# Set GODOT if it is not in /Applications or on the path. Anything after the output name goes to Godot.
set -e
cd "$(dirname "$0")/.."
size=${1:-3840x2160}; fps=${2:-60}; out=${3:-$PWD/flythrough.avi}; shift $(( $# < 3 ? $# : 3 ))
if [ -z "$GODOT" ]; then GODOT=/Applications/Godot.app/Contents/MacOS/Godot; [ -x "$GODOT" ] || GODOT=godot; fi
# Godot films at the project's own window size and ignores --resolution, so override that for the moment
if [ -e override.cfg ]; then echo "override.cfg already exists; move it away first"; exit 1; fi
trap 'rm -f override.cfg' EXIT
printf '[display]\n\nwindow/size/viewport_width=%s\nwindow/size/viewport_height=%s\nwindow/size/window_width_override=0\nwindow/size/window_height_override=0\n' "${size%x*}" "${size#*x}" > override.cfg
"$GODOT" --path . --fixed-fps "$fps" --write-movie "$out" "$@" -- --fly --no-intro
echo "Saved $out"
