# Progress

This cottage is **Mimi's House**, the first of a planned neighborhood. The name and the sign's position are `HOUSE_NAME` in `tools/pipeline/props.py` and `SIGN` in `tools/pipeline/layout.py`.

Everything here was built and checked in a cloud container with no graphics card. **Nobody has played it on a Mac or an iPhone yet**, so frame rate, feel and sound still need you.

- **Tested**: covered by the automatic tests
- **Looked at**: checked in pictures rendered in the container
- **Playtest**: needs a person on real hardware

## What to try first

1. Run the benchmark (see the README) and send me `benchmark.txt`. It decides what gets tuned.
2. Walk from the start to the front door, past the Mimi's House sign.
3. Stand by the hot tub and watch the steam, the jets and the overflow into the pool for a minute.
4. Ride the slide from the game room. Is the camera comfortable? Does the splash feel right?
5. Swim: watch your wake reach the walls and bounce back, then dive and look up.
6. Sit in the hot tub (E), then get out.
7. Try **Escape → Graphics → Water detail** on each setting.

## Features

| Feature | Tested | Looked at | Playtest |
| --- | --- | --- | --- |
| Path, garden, forest, mountains, night sky | yes | yes | |
| Mimi's House sign | | yes | |
| Cottage rooms, doors, attic stairs and reading nook | yes | yes | |
| Library patio, game room, dining terrace | yes | yes | |
| Walking, running, jumping, stairs, seats, lamps | yes | | feel |
| Swimming, diving, climbing out | yes | | feel |
| Slide ride into the pool | yes | yes | comfort |
| Pool waves, currents, foam, reflections, light on the floor | partly: sources, stability, player's wake | yes | speed, motion |
| Waterfall, slide water, spray | partly: spray lands in the pool | yes | speed, motion |
| Hot tub jets and steam | partly: getting in and out | yes | speed, motion |
| Pause menu, settings, key remapping | yes | yes | |
| Touch controls | yes | yes | on an iPhone |
| Sound | files load | | listen to all of it |
| Graphics presets and benchmark | | yes | frame rate |
| iPhone export | | Mobile renderer only | everything |

## How the water works

- **Waves** are simulated on the graphics card, 60 steps a second, on a grid shaped like the real pool (about 2.75 cm per cell). They bounce off the walls and pass through each other. The waterfall, slide, jets, swimmer and falling drops all push on the same surface. The hot tub has its own. See `scripts/world/water_sim.gd` and `shaders/water/`.
- **Currents** were solved in advance for each basin (`tools/pipeline/waterfields.py`). They carry the foam and small ripples, so the waterfall and slide each drive a slow swirl.
- **Light on the pool floor** is worked out from the actual waves each frame, so it matches the surface above.
- **Waterfall and slide exit** follow the real path of falling water, so the pattern speeds up and tears as it drops.
- **Slide water** has a speed from the slope and climbs the outside of each bend.
- **Steam and mist** are true volumes you can walk through, not flat cards.

Without a graphics card (the automatic tests), the simulation switches itself off and the water stays calm.

## Key features taken from the reference

Steep stone cottage gable with a small hooded porch and rose climbers; three-level annex on the right with library, game room and terrace; string lights and umbrella; raised round stone tub spilling into a curved turquoise pool; spiral slide from the game room; lantern path with lavender; large tree framing the left; dark firs, misty mountains and a full moon.

## Container numbers (not M1 numbers)

@@NUMBERS@@

The container draws on the processor, so its frame rate says nothing about your Mac.

## Known issues

- Speed is unmeasured on real hardware. The new water is the heaviest part when you stand close to it; if it's slow, lower **Water detail** first.
- Steam can look slightly grainy up close on the lower water settings.
- Small bright reflections can break up at the edge of the screen, because reflections only know what's in view.
- Sounds are synthesised, not recorded.

## Installed in the container, and why

- **Godot 4.8 stable**: the engine.
- **mesa-vulkan-drivers, vulkan-tools, Xvfb**: draw pictures without a graphics card or screen.
- **Python: bpy, numpy, scipy, pillow, opencv-python-headless, shapely, mapbox_earcut, trimesh**: build the models, textures and sounds. You only need these to rebuild assets, not to play.
