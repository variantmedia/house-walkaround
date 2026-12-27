# Two versions of her

Balanced and High Quality draw a finer version of her. Performance and Mobile draw the one there was before, with its own files, untouched. The two share one skeleton, one set of movements and the same part names, so changing the graphics preset changes her on the spot, and only the version in use is kept in memory.

| | Plain (Performance, Mobile) | Finer (Balanced, High Quality) |
| --- | --- | --- |
| Model | `models/person/person.glb` | `models/person/person_fine.glb` |
| Unseen shape that casts her shadow | `models/person/shadow.res` | `models/person/shadow_fine.res` |
| Materials | `materials/person_*.tres` | the ones ending in `fine`, and `person_strands` |
| Shaders | `shaders/person/skin`, `eye`, `hair` | `skin_fine`, `eye_fine`, `hair_fine`, `strands`, `fine_light` |
| Built by | `body.py`, `face.py`, `hair.py`, `build.py` | `fine.py`, `fine_skin.py`, `fine_hair.py`, `build_fine.py` |
| Triangles close to | 0.28 M | 0.55 M |
| Mesh and textures in memory | about 15 and 21 MB | about 34 and 31 MB |

She is chosen by **Pause > Graphics > Person detail** (Full is the finer one), so nothing new decides it. `scripts/person/person_look.gd` makes the change.

## What differs

![Before and after, on Balanced and High Quality](screenshots/person_before_after.jpg)

- **Eyes**: the opening is 32 by 12 mm instead of 29 by 9. The lids were opened along the line they close on, so a blink still shuts them. The iris lies behind a clear cornea and shifts as you move round her; the pupil is drawn by the shader and widens in the dark. There are lashes above and below. The points of light in her eyes are reflections of the lamps and fires that are there; none is painted on.
- **Where she looks**: both eyes turn in for near things, rest longer on what they look at, and the lids follow them up and down.
- **Face**: softer cheeks, fuller lips and brows, light freckles, and colour that varies over the skin.
- **Hair**: a lower, softer hairline, loose hairs at the temples, a fuller ponytail that hangs in waves, and some 80,000 triangles of single hairs over the locks.
- **Clothes**: the jumper and jeans are draped again by the cloth simulation, cut closer. The jumper has less slack at the waist and in the sleeves.
- **Light**: a third of the orange is taken out of lamplight on her alone, as eyes used to a warm room would see her. The room's own light is as it was.

## What you can adjust

| What | Where | Now |
| --- | --- | --- |
| How orange lamplight leaves her | `used_to` in `shaders/person/fine_light.gdshaderinc` | 0.34 (0 is as before) |
| Size of the eye opening | the blink share in `sculpt()` in `fine.py` | 0.135 above, 0.05 below |
| Shape of the face and body | `MORE` in `fine.py` | |
| How closely the clothes fit | `CLOSE` in `clothes.py` | 12.5 mm of ease at the waist |
| Hair colour, root and tip | `shaders/person/hair_fine.gdshader` and `strands.gdshader` | |
| When single hairs are drawn | `STRANDS` in `person_look.gd` | while her head is over 46 dots tall, until it is under 38 |
| When her hair keeps its full shape | `CLOSE` in `person_look.gd` | over 150 dots, until under 125 |
| Soft background: strength | `SEATED`, `STANDING`, `CLOSE_UP` in `scripts/player/focus.gd` | 0.040, 0.022, 0.10 |
| Soft background: what stays sharp | `SHARP` and `SOFTENS` in `focus.gd` | 0.9 m behind her, then softening over 3.2 m |
| Soft background: how it comes and goes | `WAIT`, `COMES`, `GOES` in `focus.gd` | after 2.5 s without input |

The first four need `python3 build_fine.py` in `tools/pipeline/person` (after `clothes.py` and `outfit.py` if the clothes changed), an import and `godot --headless --path . res://tools/bake_shadows.tscn`.

## The soft background

`focus.gd` keeps her eyes sharp and softens only what is well behind them, only indoors, and only once she is at rest and nothing has been touched for a moment. Any input clears it. Nothing in front of her is ever blurred, and out of doors everything is sharp. It is on for Balanced and High Quality, and **Pause > Graphics > Soft background** turns it off. It is there for looks: blurring costs some time and saves none.

## Going back

- **All of it**: delete `models/person/person_fine.glb`. She is then the plain one on every preset.
- **The colour of light on her**: set `used_to` to 0.
- **The soft background**: turn the setting off, or change its default in `scripts/core/settings.gd`. The fireside close-up then stays sharp too.
- **Single hairs**: raise both numbers of `STRANDS`.
- **The closer clothes**: in `outfit.py`, build the finer version from the `PLAIN` cut.
