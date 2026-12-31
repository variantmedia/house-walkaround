#!/bin/sh
# Rebuilds every generated asset and scene. Needs Python with the packages in
# docs/PROGRESS.md and "godot" on the PATH. The vegetation bake needs a real
# renderer, so it opens a window for a moment (use xvfb-run on a server).
set -e
cd "$(dirname "$0")/pipeline"
for step in "${@:-leafpaint botany foliage boards library things bar cottage hearth annex water waterfields props terrain grounds place materials assemble materials}"; do
	for s in $step; do python3 "$s.py" > /tmp/pipeline_step.log 2>&1 || { cat /tmp/pipeline_step.log; echo "FAILED: $s"; exit 1; }; done
done
# The person: her clothes are draped first, then fitted, painted and built, in a plain and a finer version, and her movement averaged from the captures.
if [ $# -eq 0 ]; then
	for s in clothes outfit paint fine_skin build build_fine motion; do (cd person && python3 "$s.py") > /tmp/pipeline_step.log 2>&1 || { cat /tmp/pipeline_step.log; echo "FAILED: person/$s"; exit 1; }; done
fi
cd ../..
godot --headless --path . --import 2>&1 | grep -iE "error|warning" || true
godot --headless --path . -s tools/bake_motion.gd 2>&1 | grep -E "ERROR" || true
# Her own body in simple pieces, so that her hands lie on her and on each other and not in her.
godot --headless --path . res://tools/bake_body.tscn 2>&1 | grep -E "body:|ERROR"
# Seats and everything a hand can meet are measured from the finished rooms, so that she can fit them.
# It fails if something the pipeline described is not there.
godot --headless --path . res://tools/bake_contacts.tscn > /tmp/pipeline_step.log 2>&1 || { grep -E "MISSED|ERROR" /tmp/pipeline_step.log; echo "FAILED: bake_contacts"; exit 1; }
grep "contacts:" /tmp/pipeline_step.log
godot --headless --path . res://tools/bake_seats.tscn 2>&1 | grep -E "seats,|ERROR"
# What her boots, hands, legs and back can feel: the house and garden as they are drawn, and not the plain shapes she bumps into.
godot --headless --path . res://tools/bake_touch.tscn 2>&1 | grep -E "touch:|ERROR"
# A mug, a glass or a book for every seat that has a table within her reach.
godot --headless --path . res://tools/bake_things.tscn 2>&1 | grep -E "things:|ERROR"
# The furniture joined into a few unseen shapes, so that a lamp has little to draw when it draws its shadows again.
godot --headless --path . res://tools/bake_shadows.tscn 2>&1 | grep -E "house shadows:|push_error"
# What never moves joined by what it is made of, so that the walls, furniture and garden are a hundred pieces to draw, not seven.
godot --headless --path . res://tools/bake_joined.tscn 2>&1 | grep -E "joined:|push_error"
# Cushions cut fine enough to take a dent, round every seat that gives.
godot --headless --path . res://tools/bake_cushions.tscn 2>&1 | grep -E "soft seats|ERROR"
godot --audio-driver Dummy --path . -s tools/bake_vegetation.gd 2>&1 | grep -E "vegetation|ERROR"
