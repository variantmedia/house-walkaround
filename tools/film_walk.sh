#!/bin/bash
# Films your own walk on High Quality, with sound: tools/film_walk.sh [WIDTHxHEIGHT] [FPS] [OUTPUT.mp4] [walk=FILE] [preset=2] [scale=1.0] [smooth=0.12]
# First record one: play on Performance, press R, walk about, press R again. The last one is filmed unless walk= names another.
set -e
cd "$(dirname "$0")/.."
. tools/film.sh
plain=(); named=()
for a in "$@"; do case $a in *=*) named+=("$a");; *) plain+=("$a");; esac; done
film "${plain[0]:-2560x1440}" "${plain[1]:-60}" "${plain[2]:-$PWD/walk.mp4}" -- --film --no-intro "${named[@]}"
