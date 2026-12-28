#!/bin/bash
# Films the drone fly-through with sound: tools/film_flythrough.sh [WIDTHxHEIGHT] [FPS] [OUTPUT.mp4]
# Anything after the output name goes to Godot.
set -e
cd "$(dirname "$0")/.."
. tools/film.sh
size=${1:-3840x2160}; fps=${2:-60}; out=${3:-$PWD/flythrough.mp4}; shift $(( $# < 3 ? $# : 3 ))
film "$size" "$fps" "$out" "$@" -- --fly --no-intro
