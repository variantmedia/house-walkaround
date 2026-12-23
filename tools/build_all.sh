#!/bin/sh
# Rebuilds every generated asset and scene. Needs Python with the packages in
# docs/PROGRESS.md and "godot" on the PATH. The vegetation bake needs a real
# renderer, so it opens a window for a moment (use xvfb-run on a server).
set -e
cd "$(dirname "$0")/pipeline"
for step in "${@:-foliage cottage annex water props terrain place materials assemble}"; do
	for s in $step; do python3 "$s.py" | tail -n 1; done
done
cd ../..
godot --headless --path . --import 2>&1 | grep -iE "error|warning" || true
godot --audio-driver Dummy --path . -s tools/bake_vegetation.gd 2>&1 | grep -E "vegetation|ERROR"
