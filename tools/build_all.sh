#!/bin/sh
# Rebuilds every generated asset and scene. Needs Python with the packages in
# docs/PROGRESS.md and "godot" on the PATH. The vegetation bake needs a real
# renderer, so it opens a window for a moment (use xvfb-run on a server).
set -e
cd "$(dirname "$0")/pipeline"
for step in "${@:-leafpaint botany foliage boards library bar cottage hearth annex water waterfields props terrain grounds place materials assemble materials}"; do
	for s in $step; do python3 "$s.py" > /tmp/pipeline_step.log 2>&1 || { cat /tmp/pipeline_step.log; echo "FAILED: $s"; exit 1; }; done
done
cd ../..
godot --headless --path . --import 2>&1 | grep -iE "error|warning" || true
godot --audio-driver Dummy --path . -s tools/bake_vegetation.gd 2>&1 | grep -E "vegetation|ERROR"
