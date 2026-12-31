# Moonlit Cottage

**Godot 4.8 stable** (`4.8.stable.official.6b1d9928d`, standard build, not .NET). Install this same version on your Mac.

A third-person walk around Mimi's House, a stone cottage in a mountain forest at dusk. It's the first of a planned neighborhood. Follow the lantern path, read in the attic, sit by a roaring fire, browse shelves of real books, pull up a stool at the game room bar, ride the slide into the pool and warm up in the hot tub. There are no enemies, missions or scores.

The house follows `reference/house-reference.png`. What's finished, what still needs a playtest and what to try first are in [docs/PROGRESS.md](docs/PROGRESS.md). Asset sources and licences are in [docs/ASSETS.md](docs/ASSETS.md).

![The cottage, pool and annex at dusk](docs/screenshots/reference_view.jpg)

![Sitting by the fire pit over the valley](docs/screenshots/person_fire_pit.jpg)

## Run it

Textures, models and sounds are stored with Git LFS, so install that before you pull. Without it the game opens with errors and no textures.

```sh
brew install git-lfs
git lfs install
git clone https://github.com/variantmedia/house-walkaround.git
```

If you already have a clone, run `git switch main`, `git pull` and then `git lfs pull`.

1. Open Godot 4.8, choose **Import** and pick `project.godot`.
2. Wait for the first import to finish. It takes a few minutes and only happens once.
3. Press **F5**, or Cmd+B on a Mac.

The first minute can stutter while the Mac compiles shaders. Later runs start clean.

### Controls

| Action | Keyboard and mouse | Gamepad |
| --- | --- | --- |
| Move | W A S D | Left stick |
| Look round her | Mouse | Right stick |
| Look closely, through her eyes | Hold right mouse | Hold left trigger |
| Bring the view nearer or further | Mouse wheel | D-pad up and down |
| Run | Shift | Left stick press |
| Jump, swim up | Space | A / Cross |
| Crouch, swim down | Ctrl | B / Circle |
| Use, sit, ride the slide, jump in, climb out, take the ladder | E | X / Square |
| Sitting down: pick up what is beside her, put it back | E | X / Square |
| Get up | Move, or Space | Left stick, or A / Cross |
| On a ladder: faster, turn round, let go | Forward or Shift, E or back, Space | Left stick, use button, A / Cross |
| See her up close | Sit by a fire and touch nothing for ten seconds | The same |
| Pause | Escape | Start |
| Debug overlay | F3 | |
| Fullscreen | F11 | |
| Record a walk to film, and stop | R | |

You can change the movement and action keys under **Pause > Controls**. **Camera distance** there goes all the way down to a first-person view. When she does something by herself, such as going down the slide or climbing out of the pool, the view comes round to show it; look about and it is yours again, or switch it off with **Guided camera**. Settings are saved in `user://settings.cfg`.

### Graphics presets

**Pause > Graphics** has Performance, Balanced (the default), High Quality and Mobile. High Quality adds global illumination, screen reflections and volumetric fog; if it doesn't hold 60 FPS, set **Frame limit** to 30.

Balanced keeps to an even 60 pictures a second (**Keep an even 60**). It chooses how sharply to draw from the size of the window, because a Retina screen has four or five times the dots of the window the game opens in, then draws a little softer if the graphics chip falls behind and sharper again when there is room. **Render scale** is the sharpest it goes. F3 shows the scale it is using and how long the graphics chip and the processor take over a picture.

Each part can also be set by itself there. **Person detail** is Full on Balanced and High Quality, which draw finer firs in the woods and a finer version of her: larger, clearer eyes, fuller hair with single strands, softer skin and closer clothes. Simple, which Performance and Mobile use, draws a plainer version with fewer triangles further off, leaves out what only shows close to, and puts a soft patch of shade under each foot, because those two have no lamp shadows. **Soft background** lets the room behind her go a little out of focus when she is at rest indoors; touching anything clears it. **Smoothing** steadies thin rails, panel grooves and hair while the view moves: "Steady and sharp" uses Apple's MetalFX on a Mac; if you see trails behind moving things, choose "Edges only". **Light off nearby things** and **Global illumination** are the first to switch off if High Quality is slow. [docs/PERSON.md](docs/PERSON.md) lists what can be adjusted and how to undo each part.

![Her in four views at each picture setting](docs/screenshots/person_quality.jpg)

## Measure it on your Mac

```sh
cd house-walkaround
/Applications/Godot.app/Contents/MacOS/Godot --path . -- --benchmark
```

The two dashes on their own are needed: they pass `--benchmark` to the game rather than to Godot.

The camera flies past the path, through the cottage and over the pool once for each of the three desktop presets, then the game quits. It takes about two minutes and fills the screen, as when you play; add `windowed` after `--benchmark` for the small window. Plug the Mac in, close other apps and leave the game in front.

The report has average FPS, 1% low FPS, frame times, and how much of each the graphics chip (`chip ms`) and the processor (`cpu ms`) spent drawing. A chip time of 0 means that the Mac doesn't say. It's printed in the terminal and saved to:

```
~/Library/Application Support/Godot/app_userdata/Moonlit Cottage/benchmark.txt
```

## Edit it

| Folder | Contents |
| --- | --- |
| `scenes/main.tscn` | The game: sky, moon, player, menus and the world scenes |
| `scenes/world/` | `cottage`, `hearth` (the fireplace), `annex`, `pool`, `garden` and the baked `vegetation` |
| `scenes/player/`, `scenes/ui/` | The player with its states, and the interface |
| `scripts/` | Typed GDScript: `core`, `player`, `ui`, `world` |
| `materials/`, `shaders/` | Shared materials, and the water, fire, plant, terrain and sky shaders |
| `models/`, `textures/`, `audio/` | Assets |
| `tests/` | Automated tests, the screenshot tour and the draw call audit |
| `tools/pipeline/` | Python scripts that generated the models, textures, sounds and world scenes |

She has her own scene, `scenes/person/person.tscn`, and her own scripts in `scripts/person/`. How she works is in [docs/PROGRESS.md](docs/PROGRESS.md#how-she-works). If you move or add furniture, run `godot --headless --path . res://tools/bake_contacts.tscn` and then `bake_seats.tscn`, `bake_things.tscn`, `bake_shadows.tscn`, `bake_joined.tscn` and `bake_cushions.tscn` in the same folder the same way, so that she can fit herself to it, find what to hold and have her mug within reach, and so that it and its shadow are drawn where it is. **F3** shows the frame rate; press it again to see everything she can touch.

Everything is an ordinary Godot scene, so you can open `scenes/world/cottage.tscn` and move furniture, change lamps or add props in the editor.

**Choose one way to edit the world scenes.** `tools/pipeline/assemble.py` writes `scenes/main.tscn` and the five scenes in `scenes/world/` from scratch. If you change them in the editor and then run that script, your changes are lost. You don't need the scripts to run or edit the game, so the editor is the simpler choice.

To rebuild from the scripts instead, see the notes at the top of `tools/build_all.sh`.

### Tests

```sh
Godot --headless --fixed-fps 60 --path . res://tests/test_runner.tscn              # all suites
tools/check_scripts.sh                                                            # every script, for the warnings the editor would show
Godot --headless --fixed-fps 60 --path . res://tests/test_runner.tscn -- world     # controller, person, weight, house, things, steps, portrait, view, acts, light, detail, woods, world, interface, film or pace; world.test_name runs one
```

To save the fixed screenshot views, run `Godot --path . -- --shots out=/tmp/shots preset=1`. Presets are 0 Performance, 1 Balanced, 2 High Quality and 3 Mobile.

## Export to iPhone later

The iPhone groundwork is in place: touch controls, landscape orientation, safe areas, a Mobile preset that's chosen automatically on a phone, and the Mobile renderer. It hasn't run on a real iPhone yet.

1. Install Xcode, and join the Apple Developer Program or use a free personal team.
2. In Godot, open **Editor > Manage Export Templates** and install the templates for 4.8.
3. Open **Project > Export**, add **iOS**, and fill in your App Store Team ID and a bundle identifier.
4. Export to a folder outside this repository. `export_presets.cfg` is ignored by Git because it can hold signing details.
5. Open the exported Xcode project, choose your iPhone and press Run.

To try the touch controls on the Mac, open `scenes/main.tscn`, turn on **Force Visible** on the `TouchControls` node, and turn on **Emulate Touch From Mouse** in Project Settings.

## Film your own walk

A film doesn't have to be made as fast as it is watched. Walk about on Performance, where it runs smoothly, and the game does the same walk again on High Quality, a picture at a time, however long each one takes. The film plays at a steady 60 pictures a second.

1. Once: `brew install ffmpeg`.
2. Play on **Performance**. Press **R** (standing up), walk about, and press **R** again.
3. Quit the game, then:

```sh
tools/film_walk.sh                          # films the last walk in 2560x1440 at 60 frames a second, with sound, as walk.mp4
tools/film_walk.sh 1920x1080 30 test.mp4    # smaller and rougher, to try it out
```

Leave the game's window open and in front while it films; it takes longer than the walk did. She goes where you went, opens the same doors and sits in the same seats, and the view turns the way you turned it, with the jerks of the mouse evened out. Add `smooth=0.3` for slower, softer turns or `smooth=0` for none, and `walk=NAME.walk` for an older walk. Walks are kept in `~/Library/Application Support/Godot/app_userdata/Moonlit Cottage/walks/`. Little things she does by herself, such as blinking or shifting her weight, differ each time.

## Drone fly-through

One continuous flight through the whole property: over the woods, through the front door, up to the attic, out of the gable window, round the garden, through the game room, down the slide, across the pool, through the library and round the fire pit.

```sh
/Applications/Godot.app/Contents/MacOS/Godot --path . -- --fly --no-intro    # watch it live
tools/film_flythrough.sh                      # film it in 4K at 60 frames a second, with sound
tools/film_flythrough.sh 1920x1080 30         # or at another size and rate
```

Filming runs slower than real time and writes `flythrough.mp4`. On the way there it needs room for a much larger `flythrough.avi`, which it deletes; without `ffmpeg` that is all you get, and QuickTime can't open it. macOS may cap the picture at your screen's size.

The route is a list of waypoints in `tools/pipeline/flight.py`; run that file after changing them, then Godot with `--headless --path . -- --fly --check` to list anything the drone would touch. The glass of the gable window is the only thing it should name.
