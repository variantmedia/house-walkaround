# Project: Moonlit Cottage

Act as a senior game developer, professional 3D environment artist, architectural visualization specialist and technical game designer with deep Godot 4 experience.

Build a beautiful, realistic, fully interactive first-person exploration game based on the reference image at `reference/house-reference.png` in this repository. It should feel like a polished, immersive video game, not an architectural walkthrough or a collection of primitive shapes.

Work autonomously and keep implementing until the acceptance criteria are met. Do not stop at a plan, a placeholder scene or a code skeleton.

## 0. Repository and workflow

- This repository already holds `README.md`, a Godot `.gitignore`, `.gitattributes` and the reference image. Create the Godot project at the repository root (`project.godot` next to the README).
- Work on a branch named `moonlit-cottage`. Commit after every milestone in section 12 with a clear message, and push.
- Keep the repository lean: prefer 1K to 2K textures, compress where Godot allows, and check whether `git lfs` is installed before relying on it. If it is, track large binaries (textures, models, audio) with LFS.
- Keep `docs/PROGRESS.md` up to date: what is done and tested, what is done but needs manual checking, what is not started, and known issues.
- Keep `docs/ASSETS.md` listing every external asset with its source URL and license. Only use assets you have actually downloaded and verified on disk. Prefer CC0 sources such as Poly Haven and ambientCG for textures, HDRIs and models, and freesound.org CC0 for audio.

## 1. Development environment

You are working in a Linux cloud container, not on my computer. I will open, play and judge the game on my Apple Silicon M1 MacBook Pro, and later on an iPhone.

- Engine: Godot 4, the latest stable 4.x release. Download the official Linux x86_64 build (the standard one, not .NET) from the Godot project's GitHub releases page into a tools folder outside the repository, and verify it against the release's published SHA512 checksum before running it. Write the exact version at the top of `README.md` so I install the same one on my Mac. Don't commit the engine.
- Language: typed GDScript throughout (static types on variables, parameters and returns).
- Secondary target: iPhone, later.
- Genre: single-player, first-person, open exploration. No combat, enemies, missions, scores or survival mechanics.

Check what the container offers before planning visual checks: CPU, memory, whether a GPU exists, and whether you can render with a virtual display (for example Xvfb with Mesa's software Vulkan or OpenGL). Install only well-known system packages from the distribution's official repositories for this, and note in `docs/PROGRESS.md` what you installed and why.

Renderer: set the project up for Forward+ on desktop, which on my Mac runs on Metal or Vulkan through MoltenVK. Keep the Mobile renderer working as the iPhone path. In the container you may need the Compatibility renderer or software rendering to take screenshots; treat those as layout and composition checks, not as the final look, and never commit a renderer change made only to suit the container.

## 2. Creative direction

A small, secluded hilltop stone cottage at dusk, under a full moon, above a misty forested mountain valley. The mood is peaceful, cozy and whimsical. The reference image is the source of truth for layout, proportions, materials, landscaping and lighting. Study it closely before modelling and write down its key features in `docs/PROGRESS.md`.

What the reference shows, from left to right:
- A large old tree framing the left side, with roses and lavender in the foreground.
- The cottage: rough honey-coloured stone walls, a steep dark shingle roof with a front gable, a stone chimney with a metal cap, warm string lights along the eaves, a timber-framed upper gable window into a lit attic reading nook, a wooden front door with a small shingled awning and a hanging lantern, and two multi-pane windows with flower boxes of pink roses on either side. Climbing roses grow up the walls.
- A stone path with low warm lanterns curving from the foreground to a few stone steps at the front door, past two poolside loungers with a small table and lantern.
- To the right, a three-level timber and stone annex: a covered library patio at ground level, a game room with a pool table and TV in the middle, and an open dining terrace with a market umbrella, flower boxes and string lights on top. All levels have timber railings.
- A white spiral waterslide that starts from the game room level, curves out from the right side of the annex and drops into the right end of the pool.
- A free-form pool with stone coping and glowing underwater lights, and a raised round stone hot tub whose waterfall spills into the pool.
- Pines, boulders and grass around the property, layered blue mountains, valley mist and a dusky sky with soft clouds.

It must look realistic. Avoid low-poly or cartoon looks, over-saturation, box-shaped buildings and placeholder furniture in the finished game. The house is intimate, not grand.

## 3. Environment and architecture

### Mountain setting
- Layered mountain ranges and distant valleys (a far backdrop of meshes or impostors is fine).
- Dense pine forest using MultiMesh instancing.
- Natural sculpted terrain with rocks, grass, wildflowers and shrubs.
- A visible moon, soft clouds and a late-evening sky.
- Subtle valley mist (volumetric fog where the preset allows, layered fog cards otherwise).
- A gently winding stone path lit by warm lanterns.

The player spawns on the wooded path and approaches the cottage, seeing it first from roughly the reference image's viewpoint.

### Main cottage
- Accessible front door with a small awning, and two windows flanking it with roses beneath.
- Golden string lights across the exterior and warm light inside.
- A furnished living area, a small kitchen and a dining nook.
- Interior stairs to the attic.

### Attic reading nook
Small and intimate: a reading chair with a throw, a small coffee table, bookshelves, a coffee maker, warm reading lamps, a gable window facing the mountains and exposed timber roof beams.

### Three-level annex
Connected to the right of the cottage. Every level is reached on foot by stairs. No teleporting between floors.
- Ground, library patio: covered patio, beanbags or armchairs, coffee table, tall bookshelves, warm light, views of the pool.
- Middle, game room: couches, entertainment centre with a TV, pool table, small bar, and the slide entrance.
- Upper, dining terrace: small dining table and chairs, market umbrella, string lights, flowering planters, panoramic views.

## 4. Pool, hot tub and waterslide

### Pool
A modest, clear pool with real depth and usable underwater space, not a solid mesh with a water texture on top.
- Animated water surface shader with reflections, refraction and depth-based colour.
- Tiled pool floor and walls, underwater lights, caustics where performance allows.
- Shallow entry steps, a deeper swim area and a slide landing zone.
- Poolside loungers.

### Swimming
- Walk, run or jump into the pool, with automatic switching between walking, falling and swimming based on water volume and head height.
- Surface swimming, diving, free 3D underwater movement and surfacing.
- Climb out by the steps or by pressing E at the edge.
- Entry splashes, an underwater tint and fog, and muffled underwater audio.
- Buoyancy, drag and swim speeds tuned to feel smooth, never like flying through glass.

### Waterslide
- Built from one Path3D/Curve3D that drives both the visible tube geometry (generated along the curve) and the ride, so they always line up.
- Realistic width, banking, slope and support posts, with animated flowing water inside.
- Entered from the game room by walking in or pressing E.
- Speed builds with the slope. Keep the camera comfortable: limit roll, smooth the look direction along the curve, and let the player look around a little.
- Hands the player into swimming with a big splash when it reaches the pool.

### Hot tub
Raised round stone tub. The player can step in, press E to sit and relax, and leave. Bubbling water, light steam, ambient audio, and a continuous waterfall into the pool.

## 5. First-person controller
Native CharacterBody3D with a clear state machine: Walking, Running, Falling, SurfaceSwimming, Underwater, SlideRiding, Seated.
- Walk, run, jump, gravity, solid collision and smooth stair stepping.
- Mouse look with adjustable sensitivity and optional invert.
- Head bob and footsteps that can be turned off.
- Context interactions through a raycast: doors that open, chairs and beanbags to sit in, the hot tub, the slide, and lamps to switch on and off.

Desktop controls: WASD move, mouse look, Shift run, Space jump or swim up, Ctrl swim down or crouch, E interact, Escape pause. Define them all in the InputMap and allow remapping in settings. Add gamepad bindings too.

## 6. Visuals and assets
- PBR materials with albedo, normal, roughness and AO maps (metallic where needed) for stone, aged timber, shingles, glass, fabric, foliage and water.
- Real architectural detail: window frames and mullions, door frames, roof overhangs, gutters, beams, railings and trim.
- Build architecture with modular scenes. CSG is fine for blocking out, but convert finished pieces to meshes with proper UVs.
- Lighting contrasts cool moonlight with warm golden interiors. Use an HDRI or a procedural sky, a moon directional light, and warm omni and spot lights for lanterns and lamps.
- WorldEnvironment with tonemapping (Filmic or AgX), tasteful bloom on lights, SSAO, SSR, SDFGI or baked LightmapGI as the preset allows, volumetric fog and colour grading.
- If earlier GLB or glTF cottage models are in this repository or a folder I point you to, inspect them and reuse suitable geometry as a starting point, not as the target quality.
- Use detailed assets, not only primitives: CC0 models, procedural geometry or original assets. Record every external source in `docs/ASSETS.md`.

## 7. Sound
A subtle, spatial soundscape: wind in the pines, evening crickets and birds, waterfall, pool lapping, hot tub bubbles, slide water, footsteps that change on stone, wood, grass and tile, splashes and muffled underwater audio. Use AudioStreamPlayer3D, audio buses and an underwater low-pass effect. No intrusive music.

## 8. Performance
Target a smooth 60 FPS on the Balanced preset on my M1 MacBook Pro, with a steady 30 FPS option for High Quality if needed. You can't measure the M1 from the container, so build the tools for me to measure it, and keep the budgets conservative until I report numbers.
- Three presets: Performance, Balanced and High Quality, covering shadows, GI, SSR, fog, render scale and vegetation density.
- Use LOD, MultiMesh vegetation, visibility ranges, occlusion culling, sensible texture sizes, baked light where it helps, and efficient shadows.
- Add a debug overlay (F3) showing FPS, frame time and draw calls.
- Add a benchmark mode (a `--benchmark` command-line flag) that flies a fixed camera route past the path, the cottage interior and the pool for each preset and writes average FPS, 1% low FPS and frame times to `user://benchmark.txt`. Explain in `README.md` how I run it on my Mac.
- Record CPU-side numbers you can measure in the container (draw calls, object counts, script time) in `docs/PROGRESS.md`, clearly labelled as container numbers, not M1 numbers.

Don't lower visual quality before measuring.

## 9. Interface
Minimal and immersive: a small centre dot, context prompts such as "E: Sit" or "E: Ride slide", and a pause menu with Resume, Graphics, Audio, Controls (sensitivity and remapping), Reset position, Fullscreen and Quit. Save settings to `user://settings.cfg`. No health bars, minimaps or other HUD clutter.

## 10. Future iPhone support
Keep gameplay independent of input devices so iOS needs no rewrite. Route all input through an input abstraction, and add (hidden on desktop) a left-thumb virtual stick, right-thumb look area and touch buttons for jump, swim and interact. Plan for landscape orientation, a mobile quality preset and safe areas. Desktop comes first.

## 11. Project structure
Organize into folders along the lines of `scenes/`, `scripts/`, `shaders/`, `materials/`, `models/`, `textures/`, `audio/`, `ui/` and `tests/`, with separate scenes for the player and its states, terrain, the cottage, the annex, props, lighting and atmosphere, water, swimming, the slide, interactions, audio, UI, settings and input. Use editable native Godot scenes and resources. The project must open, edit and play directly in the Godot editor with the main scene set.

## 12. Milestones
Get a rough, playable version early, then raise the quality in passes.

1. Inspect the environment, the Godot version and the reference image. Write the plan and the feature list from the image into `docs/PROGRESS.md`.
2. Create the project, renderer settings, input map and an empty playable scene.
3. Build and test the controller and state machine on a test course with stairs, ramps and a water volume.
4. Block out terrain, the path, the cottage, the annex with all stairs, the pool and the slide curve. Check the layout against the reference image from the spawn view.
5. Make the pool, swimming, diving, climbing out, the hot tub and the slide ride fully work.
6. Replace the blockout with detailed architecture, furniture and realistic materials.
7. Add lighting, sky, moon, mist and the full soundscape.
8. Add settings, presets, the benchmark mode and performance work.
9. Test, debug and polish the whole experience.
10. Write `README.md` sections on how to run, edit and later export to iOS.

After every milestone:
- Run `godot --headless --path . --quit` and a short headless run of the main scene to catch parse errors, missing resources and runtime errors, and fix them all.
- Add GDScript tests for the controller states and swim and slide transitions (a small custom test runner is fine, or GUT if you add it), and run them headless.
- Where the container can render, run the game under a virtual display, capture screenshots from fixed camera points (spawn, front door, attic, each annex level, pool, mid-slide, underwater) into `docs/screenshots/`, look at them, and compare against the reference image. Fix anything that looks wrong.
- Commit and push.

Push each milestone so I can pull it and play it on my Mac between milestones.

Never report a feature as complete unless it is implemented. Mark each feature in `docs/PROGRESS.md` as tested automatically, checked visually in the container, or still needing a manual playtest on my Mac. Keep a short list there of what I should try when I play each milestone.

## 13. Acceptance criteria
I can:
- Walk through the forest along the lantern path to the cottage.
- Enter and explore the cottage, and walk up to the attic reading nook.
- Walk up all three levels of the annex.
- Ride the slide from the game room into the pool.
- Jump into the pool from the deck, then swim, dive, surface and climb out.
- Get into the hot tub, sit and relax, and get out.
- Explore everywhere without falling through the world or walking through solid objects.
- See convincing lighting, realistic materials and mountain scenery, and hear atmospheric sound.
- Change graphics settings to suit my computer.

The deliverable is a working Godot project in this repository with the main scene set, full source, the needed assets, `docs/ASSETS.md`, `docs/PROGRESS.md` and clear launch instructions.

Above all, prioritize the feeling of being at a beautiful, believable mountain cottage. The quality of the environment and the fun of exploring it matter equally.
