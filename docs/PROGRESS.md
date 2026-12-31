# Progress

This cottage is **Mimi's House**, the first of a planned neighborhood. The name and the sign's position are `HOUSE_NAME` in `tools/pipeline/props.py` and `SIGN` in `tools/pipeline/layout.py`.

Everything here was built and checked in a cloud container with no graphics card. On an M1 MacBook Pro, Performance is fine to play and Balanced was jumpy (December 2026). It has since been [made lighter and steadier](#balanced-on-a-macbook), which is not yet tried there; no benchmark has been run there yet, and nobody has tried an iPhone.

- **Tested**: covered by the automatic tests
- **Looked at**: checked in pictures rendered in the container
- **Playtest**: needs a person on real hardware

## What to try first

1. Run the benchmark (see the README) and send me `benchmark.txt`. It decides what gets tuned.
   Then try four things in **Escape → Graphics**, in the living room: **Smoothing** ("Steady and sharp" against "Edges only", turning the view slowly past the stair rail), **High Quality** against Balanced, **Lamp shadows** (4 against 2), and on High Quality **Light off nearby things** on and off.
2. Walk from the start to the front door, past the Mimi's House sign. You now watch the person you are playing. Does she feel like someone walking home, and is the view comfortable? The mouse wheel moves it nearer or further, and holding the right mouse button looks through her eyes.
3. Leave her standing for a minute, then by the fire for another. Then sit on the sofa, in an armchair, on a bar stool and in the hot tub, and get up again.
4. Stand by the hot tub and watch the steam, the jets and the overflow into the pool for a minute.
5. Stand at the fireplace in the living room for a minute with the sound on, then press E to stir it. Open and close the front door and watch the fire catch the draught.
6. Look around the redesigned rooms: sit on the daybed by the fire, walk through the panelled passage to the library, and climb to the sleeping loft.
7. Look at the woods from the front path and from the fire pit, then walk towards them. Are they light enough to read as trees and still night? Do any of them flicker, or change shape as you come near?
   Then sit by the fire pit over the valley for a minute with the sound on, press E at the pit to stir it, then follow the stepping stones from the front path through the kitchen garden and all the way round the house. Is anything too dark to find your way?
8. Ride the slide from the game room. Press E from beside the tub too: she should walk round to its step. Stand at the start tub first and listen to the jets. Is the camera comfortable? Does the splash feel right?
9. Swim: watch your wake reach the walls and bounce back, then dive and look up.
10. Sit in the hot tub (E), then get out.
11. Climb the cottage stairs slowly with a hand on the rail, then read a few spines in the attic.
12. Stand at the game room bar, then sit down to dinner on the terrace. Does the glass look like glass?
13. Stand still in the living room and watch the candles, the cocoa steam and the dust in the lamplight.
14. Walk slowly through the rose bed and the lavender by the front path, then stop and watch them settle. Press E on a few houseplants, set the hanging pothos in the kitchen swinging, and shake the old oak by the path.
15. Stand by the fire pit in a gust. Do the flames and the lavender lean the same way at about the same time?
16. Sit in the chair by the living-room fire, take your hands off the controls and wait ten seconds. Then do the same at the garden's fire pit. Does the close look come too soon? Does it go back quickly enough when you move the mouse?
17. Walk close along the kitchen worktop, the bookshelves and a wall, and straight into a few things: chairs, the bar, the banister. Do her hands go out in time, and does it ever look as if she is feeling her way in the dark? Then stop halfway up a stair and turn round on it.
    Leave her standing for a minute as well, and sit in an armchair and on the attic beanbag for another, and watch her hands: on her hips, round herself, in her lap and on each other. Do they look laid there, and do they ever hover or fidget?
18. Walk across the living-room rug and then the grass by the front path, and look back. Are the marks of her boots too faint, or too much?
19. Try **Escape → Graphics → Water detail**, **Fire detail**, **Plant detail** and **Person detail** on each setting. Can you see the difference between her Simple and Full versions from where you play?

## Features

| Feature | Tested | Looked at | Playtest |
| --- | --- | --- | --- |
| The person: walking, running, turning, stairs | planted feet don't slide, feet land on the stairs, length of step | yes, in still frames | movement: does she feel real? |
| The person: doors, lamps, plants, stirring the fire, shaking the oak | her hand is within 1 cm of the knob or lamp pull when the front door moves or the lamp switches; it closes within 1 cm on every knob, lamp pull, glass and bar she can stand near, with no finger inside; she warms her hands | yes, in still frames | timing |
| The person: how she stands and walks | weight on one leg, that knee nearly straight, hips and shoulders opposed, arms hanging; upright in stride, with little sway or bob; upright through the front door | yes, in still frames | does she look relaxed? |
| The person: her face | | yes, close up and in the house | up close, moving |
| The person: seats | sits in and gets up from every one, hips on the seat | most of them | |
| The person: what she can touch | every point is within 1 cm of a surface; every rail, doorknob, lamp, counter and reachable chair back has some | yes, drawn in the house | |
| The person: the stair rail | up and down the cottage and annex stairs, her palm stays within 1 cm of the rail for as long as it is beside her, and the view keeps her in sight | yes, in still frames | does it look natural moving? |
| The person: leaning | every edge and door frame she could lean on with room to stand, 435 leans: what touches is within about a centimetre (her sleeves may press in up to 2 cm, which is wool), and her feet stay put; she starts by herself, stops at once when you walk, and never does it by a fire or in the first-person view | yes, in still frames | how often? does it look natural? |
| The person: weight | stopping, turning, sitting on hard and soft seats and getting up each carry her a little too far and let her come back | in numbers and still frames | the best thing to judge by playing |
| The person: contact with what is around her | walking into things at 16 places, standing on two flights of stairs, sitting at tables and the bar, hands on worktops and walls, boot marks; the audit [below](#how-close-it-comes) | hands, seats, stairs, rugs and grass | walk along the worktop and the walls, sit everywhere |
| The house answers her | all 35 soft seats: the cloth lies within 2.5 cm of her, never dents further than its padding, and is its old self after a few minutes; the near curtain swings when she passes and the far one doesn't; each wet print is where that foot came down, fainter than the last, never on grass, and gone in two minutes; her hem goes down the wind, further in a gust | yes, in still frames | do the curtains and the hem move enough, or too much? |
| The person: things in her hand | every seat with a mug, glass or book beside it, 27 of 47: she picks it up, uses it and puts it back, watched frame by frame. It never moves more than 3 cm in a frame or changes its speed suddenly, her hand never leaves it by 1 cm, it clears the table and the chair arm, it meets her lips within 1.2 cm, her wrist never bends further than a wrist does, and it ends exactly where it stood; getting up with it puts it back first | yes, in still frames | does it look natural moving? do you find that E picks it up? |
| The person: the close look by the fire | at all nine seats a fire warms, the view comes round without a jump or a change of speed you could see, passes at least 5 cm from everything, keeps her eyes near the middle of the picture with nothing in front of them, and lights her face the same everywhere; anything you touch sends it back; the lamps come back up exactly; it can be switched off | yes, by firelight, lamplight and moonlight | does it come too soon, or in the way? |
| The person: detail and shadows | each of the four presets draws every part of her and the right version; her shadow is never more than 5.5 mm behind her (2 cm at her ponytail); the furniture's joined shadows match where the furniture stands | yes, on all four presets | speed |
| The person: the finer version | changing presets there and back puts on the right model, materials and shadow each time and lets go of the other; a blink still shuts her eyes; single hairs come and go without flicker; the background softens only when she is at rest and clears when she walks | in still frames | her eyes and hair in motion, and the speed |
| The person: swimming, slide, hot tub, wet and dry clothes | soaking, drying, no broken poses | yes, in still frames | movement |
| The person: what she does when left alone | several habits a minute, stops when you walk | yes, in still frames | too much or too little? |
| The view: over her shoulder, close look, camera distance | stays out of walls, keeps its distance as she sits down, no jump on the stairs, no fading behind the bar | yes | comfort |
| Light that suits where she is: lamp shadows, brightness | shadows go to the lamps near her; brightness settles without a jump; Performance and Mobile keep theirs | yes | is the change from garden to room comfortable? |
| Smoothing over time | | yes, FSR 2.2 only | MetalFX: trails, sharpness |
| Path, garden, forest, mountains, night sky | yes | yes | |
| Mimi's House sign | | yes | |
| Cottage rooms, doors, attic stairs and reading nook | yes | yes | |
| Interior design: layout, built-ins, furniture | walking routes, seats, lamps | yes | does it feel cozy? |
| Exterior design: paving, fire terrace, gardens, night lighting | walking routes, seats, fire pit collision | yes | does it feel inviting? |
| Library patio, game room, dining terrace | yes | yes | |
| Cottage stairs, balustrade and oak floors | full climb, smoothness, rails; every rail in the house clear of the walls, and nothing standing where any stairs come out | yes | feel |
| Books: 535 real titles | each has a title and author, none repeats in a room | yes, spines read up close | shimmer |
| Garden lamps behind the house | no dark gaps on the path | yes, also on the Mobile renderer | does it feel inviting? |
| Terrace table for ten | seats, collision, 0.9 m clearance | yes | does it fill the space well? |
| Room polish: flames, lampshades, curtains, steam, dust, small props | lampshades follow their lamps, props in place | yes | motion, and is the dust subtle enough? |
| Game room bar | walking behind it, stools | yes | glass, brass, mirror |
| Plants: wind, touch, petals, rustling | every plant has a place, wind travels, brushing, houseplants answer E, petals and leaves fall | yes, in still frames | motion, sound, is it too much or too little? |
| Walking, running, jumping, stairs, seats, lamps | yes | | feel |
| Swimming, diving, climbing out | yes | | feel |
| Slide start tub: jets, water, sound | on foot, with E, joins to deck and flume | yes | motion, sound |
| Slide ride into the pool | yes | yes | comfort |
| Pool waves, currents, foam, reflections, light on the floor | partly: sources, stability, player's wake | yes | speed, motion |
| Waterfall, slide water, spray | partly: spray lands in the pool | yes | speed, motion |
| Hot tub jets and steam | partly: getting in and out | yes | speed, motion |
| Fireplace: flames, smoke, embers, light | partly: size, crackling, stirring, collision | yes | speed, motion |
| Fire pit: flames in the wind, embers, smoke, sparks | partly: breeze, crackling, stirring, logs inside the pit | yes, also on the Mobile renderer | speed, motion, sound |
| Fireplace: pops, crackles and roar | they play when they should | | listen to them |
| Pause menu, settings, key remapping | yes | yes | |
| Touch controls | yes | yes | on an iPhone |
| Sound | files load | | listen to all of it |
| Graphics presets and benchmark | | yes | frame rate |
| Filming a recorded walk on High Quality | she ends within 5 cm of where she did, through the same door, over the same jump and in the same seat; the view turns evenly however roughly it was recorded | yes, three seconds on Performance at a small size; High needs a graphics card | the film itself, and how long it takes |
| iPhone export | | Mobile renderer only | everything |

## How she works

You play a woman in her early thirties with dark hair in a loose ponytail, a cream cable-knit jumper with a roll neck, blue jeans with turn-ups and brown lace-up boots. She has no name yet.

Nothing she does is a finished animation played from start to end. Each frame starts from a pose and is then fitted to the place she is in. The scripts are in `scripts/person/`.

- **Walking and running** come from real people: motion capture from Carnegie Mellon University, averaged over many strides and both sides (`motion_bank.gd`). Between a stroll and a run she blends from one to the next and chooses the length of her step. People being filmed walk with more swing than anyone does at home, so a walk keeps about half of what their hips do and two thirds of what their arms do; a run keeps more. `KEEPS` at the top of `person_gait.gd` says how much for each part of her: 1 is all of it.
- **Feet** are planted. Once a foot is down it stays exactly where it landed until it lifts, on whatever is under it: a flagstone, a slope or a stair (`person_gait.gd`). She feels ahead for stairs and takes them one at a time. The house's stairs are smooth ramps to walk on, so the build also tells her where the front of every tread is. The front steps and the library's side steps are made the same way. On sloping ground her steps are shorter, and the heel behind her comes up before her hips have to go down.
- **How she stands**: at ease. One leg carries her, nearly straight, and the other rests with its knee loose and foot turned out; her hips tip one way and her shoulders the other, and her arms hang. Every ten seconds or so her weight goes over to the other leg, sometimes with a small step. Now and then she folds her hands in front of her or holds one wrist. The captures came back with knees some 20 degrees more bent than people's are, so `ease` in `motion.py` straightens each stride where it is built, and `_stand_up` in `person_gait.gd` does it when she stands.
- **Her face** is painted by where things are on it: distance from the lids, the lips, the brow (`tools/pipeline/person/face.py`). Her head and hands have a sheet of their own that gives the front of her face about five dots to the millimetre, enough for pores, freckles and creases in the lips. Brows and lashes are single hairs that move with the skin. Her two sides don't quite match, and small thoughts cross her face when nothing is happening.
- **Hands** go to the thing itself. She walks up to a door if she isn't near enough, takes the latch, moves it, and steps back if it opens toward her. The same goes for lamps, houseplants, the poker and the old oak. The door, lamp or plant only reacts when her hand arrives. When a door swings away from her she lets go of the knob as soon as it would pull her over, and follows once there is room; you can press E and keep walking. No grip is a stored pose: `person_grip.gd` folds each finger until it touches the thing and brings the thumb round to the other side, so the same code holds a 5 cm rail, a doorknob or a lamp's small pull. She turns a knob before the door moves. If the thing is low or far she leans from the hips to it.
- **The stair rail**: her hand takes it as she starts to climb or go down. It holds one spot while her weight goes past, slides on to the next, and lets go at the end.
- **Seats** are measured. `tools/bake_seats.gd` feels each seat from the finished furniture: how high and deep it is, where the back is, how long the arms are. She walks round to it, sits, leans until her back meets the chair and puts her hands on its arms if it has any. Once down she makes herself comfortable: one foot further out, ankles crossed or one knee over the other, hands loose in her lap, and she changes it now and then.
- **Weight**: one damped spring on her hips, driven by how she really moves (`person_weight.gd`). Stop from a run and her hips go on for a few centimetres, come back a little too far and settle; turn sharply and her shoulders swing past. She lets go for the last of sitting down: a cushion sinks about 2 cm under her and comes back, a hard seat only rocks her. Getting up, she brings her chest over her feet and pushes off the arms of the chair or her thighs. `bake_seats.gd` records which seats are soft.
- **Leaning**: left alone beside something for a few seconds, three times in four she steps up and leans on it (`person_lean.gd`). How comes from how high it is and which way she already faces: forearms along a balcony rail, both hands on a counter or her back against it, one hand on a chair back or table, a shoulder against a door frame with her ankles crossed. No pose is stored: she bends until what should touch does, and goes along an edge until there's a clear place. She changes feet now and then, and any movement of yours ends it.
- **Cushions**: anything soft takes her shape (`cushions.gd`, `soft.gdshader`). She tells the seat each frame where her hips, thighs and back are, and the cloth lies against them, so the dent moves when she does and is different in every seat. It can't go deeper than the padding, which `tools/bake_seats.gd` measures. When she gets up, about a third springs back at once and the rest fills out over the next minute; a beanbag takes longer. `tools/bake_cushions.gd` cuts the cloth round each seat finely enough for this. That finer cloth is drawn only while there is a dent, so the rest of the time it costs nothing. You can sit on the edge of the bed now, so the quilt gives too.
- **Things in her hand**: sit down where there is a table in reach and E picks up the mug, glass or book there; E again puts it back, and walking off or jumping puts it back and gets her up (`person_things.gd`). The thing leads and she follows: it moves on one unbroken path from the table to her lap and to her lips, her hand is worked out from it each frame, her arm from her hand, and how far she leans from her arm. Nothing is ever handed from the table to her, so there is no moment when it could jump. Her elbow goes wherever her wrist is easiest.
- **Drinks** stay level when the cup tips, rock when it is moved and go down as she sips (`drink.gdshader`). With a mug her other hand comes under it. Cups are full again once you're 7 m away.
- **Books**: she opens it on her lap, her eyes go along the lines, and every minute or so she turns the page. The pages are the book's own opening, set in type by `tools/pipeline/things.py`: *The Wind in the Willows* by a beanbag in the library and *Pride and Prejudice* by the game room sofa, twelve pages of each. *The Enchanted April* is built too, but the side table meant for it is too small, so a mug stands there instead.
- **The close look by the fire** (`portrait.gd`): sit by the living-room fire or the garden's fire pit, touch nothing for ten seconds, and the view comes round to her face. It works out where to stand by itself: light from beyond her far cheek, a clear line, and a room that goes back a long way behind her. A light meter held to her face sets how bright the picture is, the lamps near her go down by half so that the fire is what lights her, and the room falls out of focus on the Balanced and High presets. It carries on from however the usual view was moving. She goes on sipping and watching the fire, and now and then looks up at you. **Pause > Controls > Fireside close-up** turns it off.
- **Her eyes** show the fire she is looking at, flickering as it does (`fire_glint.gdshaderinc`), and there is a wet line where the lower lid meets the eye (`tear.gdshader`). Up close her skin shows the fine creases between the pores, and single hairs soften the edge of her hair. These are our own; nothing is taken from the HumanShaders pack.
- **Where they stand** comes from the build: `tools/bake_things.gd` sits her in every seat, looks for a clear place on a table that she can reach, on the side of the hand that takes it, and measures what the cup has to be lifted over. Four tables, two beanbags and a deck chair were moved 9 to 26 cm to bring things within reach. The other 20 seats have no table near enough.
- **Her shadow** is cast by an unseen, plainer copy of her clothes and hair, 35,000 triangles instead of 245,000, and 45,000 instead of 437,000 for the finer version (`person_shadow.gd`). A lamp draws every shadow in its room again whenever anything that casts one moves, and she is never quite still. So the copy follows only once some part of her has moved 5 mm, or 2 cm for her ponytail: on every frame as she walks, and a few times a second while she sits. Until this was made, the lamps indoors cast no shadow of her at all, because they only looked at the furniture.
- **The furniture's shadows**: `tools/bake_shadows.gd` joins the furniture that never moves into 42 unseen shapes that cast for it, so a lamp has a few things to draw instead of hundreds. Points within 1.4 cm of each other become one, which is about one dot of a lamp's shadow. Doors, houseplants and lampshades still cast their own.
- **Two versions of her** share one skeleton (`person_look.gd`). Balanced and High Quality draw the finer one, `person_fine.glb`, with larger eyes behind a clear cornea, single hairs over fuller locks, and clothes draped closer; Performance and Mobile draw the one there was before. Changing the preset changes her on the spot, and only the version in use stays in memory. [PERSON.md](PERSON.md) has what differs, what can be adjusted and how to undo it.
- **How much of her is drawn** goes by how large her head is in the picture, in dots, so a longer lens counts as well as the distance. Single hairs and the full shape of her locks come and go at two sizes each, so they never flicker between.
- **The soft background** (`focus.gd`): on Balanced and High Quality the room behind her softens a little when she sits or stands at rest indoors and nothing has been touched for 2.5 s. The fireside close-up softens more. Nothing in front of her blurs, and out of doors everything stays sharp.
- **Person detail: Simple** takes plainer versions of her sooner, leaves out the wet line in her eyes and the light passing through her skin, and lays a soft patch of shade under each foot (`foot_shade.gd`). Performance and Mobile use it. On the Mobile renderer everything she wears works out its own light (`mobile_light.gdshaderinc`), because there it could lose the lamps and go black.
- **Curtains**: each of the four panels hangs on two springs, one for the cloth above its tieback and one for the tail (`curtains.gd`). The air she drags along sets them swinging, and so does the breeze when the front door is open.
- **Wet prints**: after the water, each footfall on stone, tile or wood leaves the mark of that boot, turned as the foot was (`wet_prints.gd`). They get fainter as her soles run out, faster on grass, and dry from the edges in: about a minute and a half on the boards for the wettest, sooner near a fire. Where she stands and drips there is a small pool. Rugs and grass soak it up and show nothing. There are never more than 128 marks, drawn together.
- **Her jumper**: the hem and the slack of each sleeve are small weights on springs, held back by the air and pushed by the garden's wind (`person_cloth.gd`). The cloth can only stand away from her, never go into her. Walls keep the wind out, except near an open door. Her ponytail feels the same wind, but the air near her goes along with her, so it hangs down her back at a walk.
- **Everything she can touch** is worked out by the build (`contacts.gd`, `models/person/contacts.res`). The Python that makes a rail, doorknob, lamp pull, bar or glass also says where a hand goes, and `tools/bake_contacts.gd` finds each copy in the finished house and checks the point against what you see. The furniture that was downloaded can't say, so its edges are found by feeling round the rooms from everywhere she can stand. There are 16 handrails, 59 things to take hold of, 451 places to lean or rest a hand and 20 sides of door frames. Press **F3** twice to see them. She uses the rails, knobs, pulls and poker. The glasses and cups that belong to the bar and shelves have a tested grip, but she only picks up the ones put beside her seat. For each edge the bake also measures its height from the floor, how far it is clear each way, the shape of its top, and what stands beside it.
- **She touches what is drawn**: a game bumps its people into plain boxes and lets arms and feet go through whatever is really there. Here the last thing that happens to every pose is that her body meets the house as you see it (`person_touch.gd`). The build keeps 871,000 triangles of the house, the garden and the slide for touch alone (`tools/bake_touch.gd`, `touch_world.gd`), on a physics layer of its own, and doors feel where they stand. Her trunk stands clear first, then each limb from the shoulder or hip out to the fingertips: a joint can never end up behind something the one before it is in front of. Each part is pushed out by its own thickness, and an elbow or a knee swings to where it would for a person. What a limb had to do is remembered and let go of slowly, so nothing trembles. Hard things she meets at once; cloth and flesh give a few millimetres, and the shaders of her clothes and skin lay them flat against what they press on.
- **Fingers** each find their own rest. Every joint of every finger folds or straightens until its pad lies on the thing, so a hand on a chair back, a book or the edge of a table looks different each time.
- **She feels herself** as well (`person_self.gd`). The build cuts her body, jumper and all, into 68 simple pieces that move with her bones (`tools/bake_body.gd`, `models/person/body.res`), in a space of their own that nothing in the house meets. Before an arm meets the house it finds the nearest place where it is clear of her chest, hips, lap and other arm, on the side it was coming from: the hand moves first, then the elbow swings round. When both hands lie together, the one on top lies on the other and comes up off it rather than out at the side. Then each finger folds or opens until it rests on her. Once a hand has found its place it stays there, and only shifts when she does.
- **Her soles** are felt at nine points (`person_soles.gd`), and whichever comes down first is what she stands on. Standing on stairs, among chair legs, or sitting at a low table, each foot looks for the nearest place where the whole boot is on one level with nothing in it or in the shin above, and turns out across the tread if that is what it takes. In the air a foot goes round what is in its way and lands where it had to go. Going up a stair it rises before it goes across, and going down it goes across first. If a leg still ends up against something, she feels it and moves that foot a little, as a person would, unless her hand is holding on to something.
- **On the slide** she lifts her feet over the rim as she gets in, and her legs lie in the curve of the chute.
- **Hands go out** to what she passes (`person_reach.gd`): along a worktop or a table they slide on a clear patch as wide as a hand and lift over what stands there, and when she comes up against a wall both palms meet it before she does.
- **She keeps clear** of what is drawn as she walks, not only of the plain shapes (`keep_clear` in `player.gd`), and her knees keep clear of low things such as a round table. In a seat she doesn't lean onto her knees if a table is there, and doesn't cross her legs or her ankles if there is no room for them.
- **Marks of her boots** stay in what is soft (`ground_marks.gd`): 16 seconds in a rug, 40 in grass, 90 in leaves, two and a half minutes in soil. Grass goes down under her real feet and leaves part round a hand held out to them. Her legs and hands ripple the water, and the air she drags along as she passes pulls at the fire.
- **The fire** warms her. Stand in front of it and after a few seconds she holds out her hands, turns them and rubs them together, and her cheeks flush.
- **Plants**: she trails a hand through whatever grows beside the path. The leaves part round her as they did before.
- **Water**: the jumper and jeans darken up to the line the water reached and drip. They dry in a few minutes, or in under one by a fire. Out of the water and still cold, she hugs herself and shivers.
- **The slide**: she leans into the bends and throws her hands up when it gets steep.
- **Left alone**, she looks at things nearby, fixes her hair, folds her arms, stretches or yawns.
- **Her head** turns late and settles, her eyes get there first, and she blinks. Hair, breath and shivering are worked out as she moves.
- **The view** sits over her shoulder, comes in when a wall is close and fades her out rather than showing the inside of her head (`scripts/player/player_camera.gd`).

She walks at 1.6 m a second and runs at 3.7, slower than the old first-person speeds of 2.6 and 5.2, because those are a jog and a sprint when you can see the legs doing it. Change `walk_speed` and `run_speed` on the player to taste.

What's simplified: clothes were draped once by a cloth simulation and then follow her body, so the jumper doesn't swing by itself. She can't carry anything away from her seat.

`scenes/person/person.tscn` is a scene of its own, so she can walk into the next house in the neighborhood. To change how she looks, edit `body.py`, `face.py`, `hair.py` or `paint.py` in `tools/pipeline/person/` and run `tools/build_all.sh`, which rebuilds her with everything else. After moving furniture, run `tools/bake_contacts.tscn`, `tools/bake_seats.tscn`, `tools/bake_touch.tscn` and then `tools/bake_things.tscn` and `tools/bake_cushions.tscn` again.

### How close it comes

`tests/touch_audit.tscn` walks, stands and sits her all over the house and measures how deep any of 16 parts of her goes into anything drawn. It can be run by itself:

```
Godot --headless --fixed-fps 60 --path . res://tests/touch_audit.tscn -- walk count=60      # walk, stand or seats
Godot --headless --fixed-fps 60 --path . res://tests/touch_audit.tscn -- stand where only=152   # one place by itself, and what she met there
```

| Moments with any part more than 5 mm inside something | Before | First version | Now |
| --- | --- | --- | --- |
| Walking into and along things | 79% | 11% | 6% |
| Standing close to things, stairs included | 35% | 11% | 6% |
| Every seat, every way she sits in it | 69% | 26% | 19% |

Feet and calves more than 2 cm inside something, against the version before the annex's steps, the slide and the beanbag were put right. Both walked the same 120 routes (`walk count=60 seed=5` and `seed=6`):

| Moments | Version before | Now |
| --- | --- | --- |
| Walking, of 4,560 | 72 | 19 |
| Standing, of 1,425 | 11 | 9 |
| Seats, of 469 | 10 | 1 |

Three things in the house were behind most of it, and not her legs:

- **The steps from the library up to the cottage's side door** had nothing solid under them: the slope that carries her folded over itself and was solid only from below. She sank through the treads and could not walk back up into the cottage. `world.test_library_to_cottage` and `world.test_every_stair_is_solid` watch over it.
- **The lower end of the slide** was not solid, so she walked into the chute. That one place was about half of the 72.
- **The beanbag in the attic** faced the coffee table with no floor for her feet between them. It is turned a little, so that the table is beside her.

Of the 19 walking, 8 are in the first moments after the audit puts her down. The rest are single moments, up to 5 cm, where a leg swings into something just as she is stopped by it: the iron at the hearth, a sideboard, the annex's stone wall. Those standing are nearly all in the first half second after she is dropped on a stair, and vary from 2 to 9 between runs. The one in a seat is the throw on the attic's armchair. In the slide her legs are 2.3 cm in at most. Asked to ride from beside the tub, she used to glide in through its side, up to 8 cm; now she walks round to the step first (`SlideEntry.way_in`), and from 27 places on the deck nothing of her is more than 2 cm in it. Sitting, her trunk, arms and palms go into nothing. It costs 0.3 to 1.2 ms more of the processor a frame in the container, most against a wall with both hands on it; it hasn't been measured on a Mac or an iPhone.

Her arms against her own body, looked at 797 times while she stands, moves, sits and uses what is beside her (`tests/self_look.gd`; `her_own_body` in the test suites watches over it):

| Looks with an arm, a hand or a finger in her | Before | Now |
| --- | --- | --- |
| More than 2 cm | 457 | 13 |
| More than 5 mm | 575 | 228 |

Most of what is left is a finger or two up to 1.5 cm in wool or flesh. The deepest, up to about 6 cm, last a moment while she reaches for the thing beside her or shifts in a seat. It costs 0.2 to 1 ms more a frame in the container, most while she hugs herself or folds her arms. To leave it out for comparison, add `skip=self` to `tests/person_film.tscn`.

To see her as she was, add `bare=1` to `tests/person_film.tscn`.

## How the water works

- **Waves** are simulated on the graphics card, 60 steps a second, on a grid shaped like the real pool (about 2.75 cm per cell). They bounce off the walls and pass through each other. The waterfall, slide, jets, swimmer and falling drops all push on the same surface. The hot tub has its own. See `scripts/world/water_sim.gd` and `shaders/water/`.
- **Currents** were solved in advance for each basin (`tools/pipeline/waterfields.py`). They carry the foam and small ripples, so the waterfall and slide each drive a slow swirl.
- **Light on the pool floor** is worked out from the actual waves each frame, so it matches the surface above.
- **Waterfall and slide exit** follow the real path of falling water, so the pattern speeds up and tears as it drops.
- **Slide water** has a speed from the slope and climbs the outside of each bend.
- **Steam and mist** are true volumes you can walk through, not flat cards.

The slide's path is one smooth curve with banked walls and a rolled rim, rather than the sharp angles in the original drawing.

Without a graphics card (the automatic tests), the simulation switches itself off and the water stays calm.

## How the fire works

The fire isn't a looped effect. The inside of the firebox is a grid of 2 to 4 cm cells, solved 60 times a second on the graphics card (`shaders/fire/combustion.glsl`, `scripts/world/fire_sim.gd`).

- **Gas, heat, oxygen and soot** are tracked in every cell. Hot wood gives off gas, and gas burns only where it's hot and has oxygen.
- **Shape**: flames usually reach about two thirds of the opening. Under the iron grate there is only spent charcoal under ash: it glows but gives off no gas, so nothing flames there. `grate`, `flame_top` and `fullness` on the scene set this.
- **Smoke pockets** are gas that couldn't burn yet. When air or a flame reaches one, it flares.
- **Air** gets in only through the front opening, pulled by the hot gas climbing the flue. Changing wind over the chimney, the front door and the poker all change that pull.
- **The wood** has its own surface heat, gas supply and ember glow. Moving air makes charcoal glow brighter, and spots run dry and recover, so the flames wander.
- **Seams**: small whirls form where two logs nearly touch, pulling in air and flame along the gap.
- **Pops**: pressure builds at 64 spots under the bark, faster where the wood is hotter. When one gives, it kicks the gas, throws sparks, flashes and plays its sound, then hisses for a moment.
- **Sparks and ash** ride the simulated air, cool as they fly and relight in a flame.
- **Firelight** in the room follows the height, position and strength of the actual flames.

What's simplified: logs never burn away, the gas chemistry is one fuel rather than many, and the pull of the chimney, the seam whirls and the pop timing are guided by the script rather than purely emergent. The fire pauses when you're far away or can't see it.

`scenes/world/hearth.tscn` is a scene of its own, so other houses in the neighborhood can have one.

## How the plants work

Every plant, about 18,000 outside and the houseplants inside, has its own spring, worked out on the graphics card 60 times a second (`shaders/plants/sway.glsl`, `scripts/world/greenery.gd`).

- **One wind**: `breeze.gd` makes a gust that crosses the garden at 5.5 m a second. Each plant feels it when it arrives, and the campfire reads the same wind. The house shelters what grows behind it.
- **Each kind moves its own way**: grass ripples, lavender nods, ferns bob, firs barely lean, and oaks sway from the trunk while each bough and leaf keeps its own time. The numbers for each kind are `SWAY` in `place.py`; houseplants have theirs in `HOUSE` in `botany.py`.
- **The player**: walking through pushes whole plants over, and a 10 m sheet of 4 cm cells around you parts the leaves you actually touch. They spring back, overshoot and settle. Leaves move whole around their stems, so nothing stretches.
- **Feet** flatten the grass, which takes some seconds to stand up again. Landing or splashing sends out a puff of air.
- **Indoors** the air is still, apart from draughts through open doors and the warmth above the fire. Press E to brush a houseplant. The hanging ones swing from their hooks with their pots.
- **Falling petals**: brushed roses drop petals and lavender drops florets; the oaks lose a leaf now and then in a gust. They rock as they fall, drift with the wind and lie where they land. Press E at the old oak to shake it.
- **Sound**: grass, leaves and big soft leaves rustle differently, louder the faster you go, and nearby trees hush as each gust reaches them.

What's simplified: plants don't push each other, branches don't bump into walls, and shaking a houseplant doesn't tip its pot. **Plant detail: Simple** steps the springs 30 times a second and drops no petals. Performance and Mobile use it. Without a graphics card the plants stand still.

## Interior design

The aim is an open, inviting plan: clear sightlines from the front door to the fire, one focal point in each room, and pools of low lamp light instead of bright ceilings. The palette is honey stone, oak, sage green, cream wool and small touches of rust.

- **Fireplace wall**: the fireplace stands 1.28 m into the room and used to leave a dead alley on one side and a deep gap on the other. The wall now comes out to meet it, with a cased, panelled passage to the library on the left and a log store and window daybed under bookshelves on the right. It's one model, `joinery()` in `tools/pipeline/cottage.py`.
- **Living room**: sofa, armchair, pouf and coffee table on one large wool rug, with a console table and lamp behind the sofa.
- **Dining corner**: a low sideboard replaced the tall dark dresser, with four chairs on a round jute rug.
- **Hall**: bench with hooks and cubbies, runner, mirror and lamp beside the front door.
- **Attic**: a sleeping loft with a patchwork quilt, a coffee table and chairs by the chimney, and a coffee bar. The reading nook in the gable window is as it was, because it shows in the reference view.
- **Library and game room**: a proper armchair group, rugs, prints, console tables and lamps.

Positions are in `cottage()` and `annex()` in `tools/pipeline/assemble.py`. The new furniture is at the end of `tools/pipeline/props.py`.

## Exterior design

The aim is the same as indoors: a clear way in, a few places worth walking to, and warm low light. The front of the house still follows the reference picture.

- **Paving**: random-coursed cut stone for the terraces, with a border of setts. The rustic path keeps its crazy paving but now has a stone edge.
- **Arrival**: a rose arbor with a lantern over the path, behind the reference camera. Two boulders that sat on the path were moved off it.
- **Fire terrace** (east): a round terrace over the valley with a stone fire pit, a curved seat wall and three Adirondack chairs. It runs the same fire simulation as the fireplace; see the next section.
- **Kitchen garden** (west): a picket fence, a rose arch, gravel, four raised beds and a potting bench. A garden swing and a birdbath stand on the lawn nearby.
- **Garden loop**: lit stepping stones from the front path, through the kitchen garden, behind the house and round the slide to the fire terrace. The firs that touched the back wall were moved back.
- **Planting**: borders along the walls, the pool and the fire terrace, with low plants in front, flowers behind and ferns on the shady side.
- **Lighting**: wall washers, two uplit oaks and lanterns. All of them fade out with distance to save work.

Positions are in the grounds section of `tools/pipeline/layout.py`; the stonework is built by `tools/pipeline/grounds.py`, the planting by `place.py`, and the furniture and lights by `grounds()` in `assemble.py`.

## The realism pass

What gave the picture away as a game, worst first, and what was done about it. "Fine" means Balanced and High Quality; Performance and Mobile keep the look they had, apart from the camera and her feet, which are the same for all.

1. **Rooms burnt out and flat.** The picture had one fixed brightness for the garden and for a room with six lamps, so her jumper and face went white. `eyes.gd` adds up the light where she stands and lets the picture settle to suit it, faster into light than into dark (fine). It works from the lamps themselves, so it costs no reading back of the picture. Table lamps also lost the white spot they burnt on the wall beside them.
2. **The view up against her on the stairs, and jumping.** Coming up through a floor the view jumped by 1.1 to 1.7 m in one frame. It now looks 0.7 s ahead of her, comes in early, stays low as she climbs, and steps round posts: no more than 9 cm in a frame. Where something only grazes it, such as a chair back as she sits, it rises instead of darting in; that was the seat that failed now and then. It trails her slightly and leads a little when she crosses it. Behind the bar, or with a wall at her back, it goes further to her side and opens up by up to 7 degrees. When it is so close beside her that she would leave the picture, it turns towards her a little. With an open door behind her it steps to her other side. Turned towards a wall or an open door, it now comes in before it gets there instead of when it is already in it, and an open door never comes between it and her head: over 64 full turns in doorways and rooms, she was hidden for 17 frames before and none now, and jumps of more than 0.3 m went from 51 to 4, the biggest from 1.9 to 0.7 m. What it looks ahead for has to be placed as the view itself is: as wide, as far to the side, and risen as far. The price is that she fades for about 5% more frames in the tightest spots.
3. **Nothing stood on the ground.** Only two fixed lamps cast shadows on Balanced. The same number now goes to the lamps nearest her, and they change over by fading (fine).
4. **Shadow sides that were one flat tint.** On High Quality the global illumination was switched on but had no effect indoors: each room's reflection probe painted its own flat light over it. Now the probes keep to reflections when it is on, and light also comes off nearby things (SSIL).
5. **Dotted panel grooves, hard hair, crawling rails.** The picture is smoothed over several frames (fine): MetalFX on a Mac, FSR 2.2 elsewhere. It is **Smoothing** in the graphics menu.
6. **Paint, plaster and wood without a mark.** `shaders/lived.gdshader` adds brush marks, uneven gloss, hollows in the plaster, rubbed corners and scuffs by the floor. `finish.gd` swaps it in (fine); it draws nothing twice. Window panes reflect a little unevenly.
7. **Feet dragged round in a sharp turn.** She used to slide a planted foot up to 37 cm when she turned about and 12 cm when she set off. Now she picks it up and puts it down again: 1.2 cm at most over starts, stops, turns, corners, curves and stairs. A slip of the thumb of up to four frames no longer makes her stumble.
8. **Black woods.** Far trees and hills take more of the colour of the sky (fine). The rest is in [The woods by moonlight](#the-woods-by-moonlight).
9. **Sound.** Steps are softer on rugs and hollow on stair treads, her clothes brush as she moves, and each room gives back its own small echo. There is none on Mobile.

![Before and after on Balanced](screenshots/realism_balanced.jpg)

![Before and after on High Quality](screenshots/realism_high.jpg)

Both are from the same cameras and moments, drawn in the container at 960×540. "Before" used 4x edge smoothing, because the container has no 2x; "after" is as the game ships, but with FSR 2.2 in place of a Mac's MetalFX. High Quality by the fire was drawn "after" with the garden hidden, to fit in memory; nothing of it shows there. [clips/walk_in.mp4](clips/walk_in.mp4) is the walk from the garden into the living room, made with `tests/walk_in.tscn` on Balanced. It was filmed in short parts and joined, so her ponytail moves a little at each join; that is the film, not the game.

### What it costs

Draws, triangles in millions, 960×540 in the container. No frame rate can be measured there.

| View | Balanced before | After | High before | After |
| --- | --- | --- | --- | --- |
| Outside | 1,570 / 2.07 | 1,730 / 3.04 | 1,979 / 2.74 | 2,061 / 2.74 |
| Living room | 2,037 / 4.55 | 1,891 / 4.27 | 1,693 / 3.19 | 1,718 / 3.20 |
| Stairs | 1,493 / 3.40 | 1,802 / 4.41 | 2,572 / 5.14 | 2,796 / 5.19 |
| By the fire | 1,420 / 2.66 | 1,664 / 3.88 | 2,602 / 6.60 | not comparable |
| Her face by a lamp | 1,594 / 3.49 | 1,872 / 4.83 | 2,173 / 4.68 | 2,196 / 4.68 |

Texture memory went from 981 to 992 MB on Balanced, and stayed at about 1,450 MB on High Quality. High Quality now draws at 85% of the window's size and gives four lamps a shadow instead of six, to make up for the bounced light. Balanced costs more triangles in most views, because the lamp nearest her now casts a shadow of her and the furniture. Performance and Mobile have the same draws, triangles and textures as before in the two views compared, and their pictures differ by 0.2 of 255 or less.

### What was compared

**Smoothing**, over a slow turn in the living room on Balanced at 640×360. "Flicker" is how much each dot changes from frame to frame beyond the steady change that the turn itself makes; lower is steadier.

| | Flicker, whole view | Her hair | Rails and lamps | Fine detail kept |
| --- | --- | --- | --- | --- |
| No smoothing | 9.9 | 10.5 | 21.1 | 7.7 |
| Edges only, 4x (MSAA) | 7.8 | 7.7 | 15.9 | 7.0 |
| Godot's TAA | 3.9 | 2.4 | 5.2 | 4.4 |
| FSR 2.2 | 5.4 | 3.2 | 8.2 | 5.6 |

TAA is the steadiest but blurs; FSR 2.2 keeps more. MetalFX can't run in the container, so it is untested.

**Bounced light**, in the living room:

- As shipped, global illumination (SDFGI) made no difference to any dot of the picture indoors.
- With the probes' flat light off it does, and it follows lamps that are switched. This is what High Quality uses, with SSIL.
- VoxelGI needs plain-coloured stand-ins for the floor and lampshades, whose own shaders it sees as black. It baked in seconds, but one picture took minutes on the software renderer and none was finished, so it was never judged.
- LightmapGI wasn't tried: the lamps here can be switched off, and it can't follow that.

**Small things of Godot 4.8**: multi-bounce occlusion is on; it changes the picture very little, and Performance by next to nothing. Contact shadows from the moon were tried and taken out: hardly visible, for 28 MB of video memory on every preset. Area lights were not tried. Her limbs still use the game's own solver, which already holds palms and feet to about a centimetre; Godot's new one was not compared with it.

## The woods by moonlight

The firs used to be near-black cut-outs, and every tree beyond about 60 m was the same picture on three crossed cards. On Balanced and High Quality `scripts/world/woods.gd` now changes them for finer ones; Performance and Mobile keep the old ones, and the finer ones are not even loaded there. It works from the trees it finds in the scene, so it needs nothing new for the next house in the neighborhood.

- **Near by**: a fuller model of each fir (`fir_fine()` in `foliage.py`). Boughs sag and lift at the tip, hang like a roof on either side, carry side sprays, and are uneven, with gaps and dead twigs below. Same places, heights, trunks and sway as before.
- **Light**: `moonlit.gdshaderinc` lets moonlight wrap round and through the needles, and draws a silver sheen where the moon stands behind them and can reach. Needles are paler and greyer, shade is counted once instead of twice, and the trees' dark side gets a little of the sky. Nothing else in the garden takes this light, so the lawn and house look as they did.
- **Far off**: four trees, one with a broken top, painted from eight sides each by `impostor.py`, with a second sheet that says which way every bough faces. One card turns to face the view and shows the right side, and the moon lights it (`fir_turn.gdshader`). Height, width, lean and shade differ from tree to tree.
- **The change-over**: a near fir gives way to a card of that very tree, dot by dot, over 39 to 46 m on Balanced and 46 to 54 m on High.
- **Mist**: thin banks where the firs stand thick (`_lay_mist()`), which clear within 9 m of the view.
- **Oaks and birches** keep their models; more of the light comes through their leaves.

![Before and after, Balanced](screenshots/woods_balanced.jpg)

![Before and after, High Quality](screenshots/woods_high.jpg)

Left is before, right is after, from the same cameras at 960×540 in the container. In the woods view the firs at the left edge went from 99% of dots nearly black to 61%; the house, lawn and path in the same pictures kept their brightness exactly.

What it costs, as draws and triangles in millions (same method as above, before and after drawn afresh):

| View | Balanced before | After | High before | After |
| --- | --- | --- | --- | --- |
| Outside | 1,580 / 2.07 | 1,617 / 2.16 | 2,061 / 2.74 | not drawn |
| Garden swing | 634 / 1.65 | 659 / 1.73 | | |
| Woods path | 1,548 / 2.10 | 1,575 / 2.15 | 2,071 / 2.92 | not drawn |
| Fire terrace | 467 / 1.43 | 486 / 1.47 | 511 / 1.61 | 526 / 1.67 |
| Valley | 343 / 1.32 | 360 / 1.36 | 386 / 1.39 | 398 / 1.45 |

Textures take 6 to 7 MB more. Performance and Mobile have the same draws and triangles as before and the same picture, to 0.02 of 255. "Not drawn": the container's software renderer runs out of memory drawing the whole house on High with four more shaders to compile, so High was compared only where the house is out of view, and checked by eye on the garden side with the house hidden. Walking 5 m backwards through the change-over showed no jump, and slightly less flicker than before (10.2 against 10.6).

To make the woods lighter or darker, change `brightness` for `fir_fine` and `fir_turn` in `tools/pipeline/materials.py`; the sheen and the sky's share are `silver` and `sky_amount` in `moonlit.gdshaderinc`. The mist's `density` is with `wood_mist`.

## Less to draw

`graphics_director.gd` does two things just before each picture is drawn. Neither is meant to be seen.

- **What never moves is drawn in a few large pieces** (`scripts/world/joined_up.gd`). `tools/bake_joined.gd` joins walls, paving and garden things by what they are made of, in `models/joined.res`: 404 surfaces become 101. The moon's and lamps' shadows of them become 56 surfaces in place of 476. From 8 m off, the furniture of a storey is drawn joined too, 105 surfaces for 196, and its points are at most 4 mm out of place. The scene keeps everything as it was, only not drawn, so what she touches is found as before. On the Mobile renderer only the shadows are joined, because it lights each piece with only eight lamps.
- **Furniture behind the cottage's walls is left out** (`scripts/world/sightlines.gd`): from outside, a thing is drawn only if a line of sight could reach it through a window or door. Godot's own occlusion test is too coarse for this. The openings are written down there and have to match `shell_mesh` in `tools/pipeline/assemble.py`. Reflections and lamp shadows still have everything in them.

**Run `tools/bake_joined.tscn` after moving, adding or changing anything that stands still**, or it is still drawn where it was; `test_detail.gd` fails until then. For another house, add its name to `PLACES` and its floors to `STOREYS` in the tool. Whatever has a script on it or above it is left alone.

Draw calls on Balanced before both and after, at 640×360 with simpler materials, so not comparable with the other tables here:

| View | Before | After |
| --- | --- | --- |
| Start of the path | 1,545 | 1,010 |
| Front, 16 m | 1,571 | 998 |
| Fire pit | 1,619 | 1,035 |
| Behind the cottage | 1,170 | 809 |
| Living room | 1,144 | 828 |

It takes 23 MB more video memory. In seven views at most 0.7% of the dots changed, along edges and on the smallest bulbs; the living room was the same to the dot. The joined pieces were also drawn alone in the real materials, with as little difference.

## Detail pass

- **Stairs and floors**: one balustrade runs from a newel at the foot, through the ceiling opening, to a landing newel and the attic guard rail. The flight has nosed treads, risers, strings and trim. The floors are laid board by board, so no pattern repeats, and wear follows the walking routes. See `tools/pipeline/cottage.py` and `boards.py`. In the annex, the top step of each flight is a board of its own, and you walk on the top of the ramp under the treads (it was built inside out until the hand rail work showed it). Climbing is even: the walk goes along the slope.
- **Back garden**: crook lamps, lanterns, wall brackets and low lights on plants, trees and stone, all in `grounds()` in `assemble.py`.
- **Books**: `books.txt` holds the titles, one per line. `library.py` draws the spines on one shared sheet and models each book. Close up you see the detailed version; further off a simple one takes over. To change the list, edit it, then run `library.py`, `props.py` and `cottage.py`.
- **Terrace**: a trestle table for ten with matching chairs, a larger umbrella and a small lounge corner. See `terrace.py`.
- **Slide start**: a moulded tub fed by two jets. The supply pipe climbs from the ground beside it. A grate at the threshold catches splashes. See `slidestart.py`.
- **Bar**: panelled counter, mirrored back bar, taps, sink and tools, in `bar.py`. The mirror shows a stored picture of the room, so it doesn't show you or anything you move. The pool table moved 35 cm and the console table behind the sofa is a little shorter, to leave room to walk past the stools.
- **Lamps on the Mobile preset**: that renderer uses at most eight lamps on each surface. `light_zones.gd` ties each lamp to its room and drops the faintest, and large floors and walls are cut into pieces.

### Room by room

A finishing layer over every room, made of small shared pieces. The props are in `touches.py`, and each shader below is used wherever its kind of thing appears.

- **Everywhere**: lampshades are linen with the bulb glowing through (`lampshade.gdshader`). Candle and lantern flames lean and flicker, each to its own time (`flame.gdshader`). Dust drifts in the lamplight (`motes.gdshader`): how brightly each mote is lit is worked out at build time, so a room of dust is one draw and no lights. Steam rises from the kettle, teapots and cocoa (`wisp.gdshader`).
- **Living room and kitchen**: copper pans and tools on a brass rail with a light above, bread, oil and wooden spoons, a tea towel on the sink, cocoa on the table and a basket of wool.
- **Hall and dining corner**: floor-length linen curtains on brass rings with tiebacks, which stir slightly. A hat, scarf, bag and boots on the bench. Supper laid for four. The round mirror now shows the room; like the bar mirror it holds a stored picture, so it doesn't show you.
- **Stairs and attic**: six new prints, fairy lights along the beams and slippers by the bed. Shingles no longer poke through the ceiling beside the window, and moonlight no longer leaks onto the rafters.
- **Library**: a rolling ladder on a brass rail.
- **Game room**: the television shows a drive through the hills. The dartboard has a cork surround, darts and a picture lamp, and there is chalk on the pool table.

## The outdoor fire pit

The pit uses the fireplace's simulation, opened to the sky. Everything in the fireplace section above applies: gas driven out of hot wood, flames only where there is heat and oxygen, smoke where there isn't, embers that glow with the airflow, air spiralling into the seams between logs, and pressure that builds under the bark until it pops. What is different:

- **Open air**: fresh air comes over the rim from every side (`RIM` in `combustion.glsl`), and there is no flue pulling the smoke away.
- **Wind**: a breeze swings about, gusts and drops. It leans and tears the flames, feeds the embers, and carries the smoke and sparks off. See `scripts/world/campfire.gd`, which extends `fireplace.gd`.
- **Strongest in the middle**: wood and coals give off less gas further out, flames there are cooled sooner, and the core draws air inwards and up through the coals. The rim is mostly ash and embers. Every so often a stretch of the edge catches and a brush of flame breaks out, then dies back (`heart` and `brush` in `combustion.glsl`, `spread` on the scene).
- **Rising embers**: above the simulated part, sparks ride a modelled column of hot air that widens, slows and bends with the wind.
- **Distance**: the simulation only runs within 13 m. Beyond that a cheap flame (`campfire.gdshader`) takes its place, and the living room fire slows down when nobody is near, so the two are never both working hard.

The flames in both fires were also made less pale, and they now take short steps through fire and long ones through clear air.

## Key features taken from the reference

Steep stone cottage gable with a small hooded porch and rose climbers; three-level annex on the right with library, game room and terrace; string lights and umbrella; raised round stone tub spilling into a curved turquoise pool; spiral slide from the game room; lantern path with lavender; large tree framing the left; dark firs, misty mountains and a full moon.

## Container numbers (not M1 numbers)

Balanced preset, before and after the detail pass and the room polish. Both versions were measured the same way, once the view had settled.

| View | Draw calls before | After | Triangles before | After |
| --- | --- | --- | --- | --- |
| Front of the house | 2,150 | 1,421 | 2.83 M | 1.14 M |
| Living room | 2,477 | 2,173 | 3.31 M | 1.79 M |
| Stairs from the side | 1,224 | 896 | 2.76 M | 1.41 M |
| Attic from the stairs | 2,475 | 1,955 | 3.72 M | 1.95 M |
| Path behind the house | 1,914 | 1,165 | 2.53 M | 0.80 M |
| Terrace | 2,299 | 1,548 | 2.17 M | 1.02 M |
| Start of the slide | 906 | 1,148 | 0.99 M | 0.81 M |
| Slide from the pool | 1,717 | 1,096 | 2.10 M | 0.80 M |
| Game room and bar | 2,696 | 2,210 | 2.95 M | 1.69 M |

The drop comes from shadows: small things no longer cast any, and the house and garden no longer draw into shadow maps where nobody can see the result. A shader that moves with the built-in `TIME` makes every lamp near it redraw its shadows on each frame, so use the global `game_time` instead.

Older figures, from before the detail pass: pool about 1,950 draws and 3.0 million triangles, rose arbor about 2,300 and 3.8 million, fire terrace about 460 and 0.8 million, hot tub about 1,700 and 3.0 million.

The hot tub needed about 3,300 draw calls on High Quality and 330 on Mobile, and the game's own logic took 0.6 ms a frame and physics 1.6 ms a tick; these were measured before the fireplace and the interior redesign. The screenshots of the rooms, terrace and slide start use Balanced. The full benchmark was too slow to finish here.

The container draws on the processor, so its frame rate says nothing about your Mac.

The plants (moving greenery, new trees, shrubs and roses), Balanced at 1600×900. "Before" is with the houseplants already in place.

| View | Draw calls before | After | Triangles before | After |
| --- | --- | --- | --- | --- |
| Front of the house | 1,460 | 1,444 | 1.66 M | 1.65 M |
| Garden gate | 1,151 | 1,136 | 1.24 M | 1.21 M |
| Kitchen garden | 1,268 | 1,259 | 1.69 M | 1.83 M |
| Under the old oak | 618 | 609 | 1.04 M | 1.10 M |

The houseplants took the living room from 2,267 to 2,376 draw calls and from 2.58 M to 2.80 M triangles, and the library from 1,301 to 1,343 and from 1.50 M to 1.55 M.

These don't show the cost of moving the plants, which runs on the graphics card and can only be timed on real hardware. They also can't be compared with the table above, which used a smaller picture and waited longer. Don't turn on alpha to coverage for the leaves: Godot then draws them with the transparent things, which added about 12% more draw calls.

The person, Balanced at 1280×720 (`--fixed-fps 60 … --audit only=person`), before and after her shadow and the furniture's were made lighter. "Moving" means that every lamp near her draws its shadows again on that frame, as when she walks.

| Whole view | Draw calls before | After | Triangles before | After |
| --- | --- | --- | --- | --- |
| By the front door, still | 1,336 | 1,332 | 1.85 M | 1.72 M |
| By the front door, moving | 1,814 | 1,524 | 2.31 M | 2.31 M |
| In the living room, still | 1,054 | 913 | 3.53 M | 2.34 M |
| In the living room, moving | 1,585 | 1,164 | 4.46 M | 3.40 M |

Since the finer version of her (Balanced, the same audit at 480×270, where less of the distant detail is drawn, so compare the rows with each other and not with the table above):

| Whole view | Draw calls | Triangles |
| --- | --- | --- |
| By the front door, without her | 1,307 | 1.32 M |
| By the front door, still | 1,324 | 1.68 M |
| By the front door, moving | 1,516 | 2.18 M |
| In the living room, without her | 874 | 1.81 M |
| In the living room, still | 919 | 2.50 M |
| In the living room, moving | 1,170 | 3.63 M |

The finer version is 11 to 15 draws, as before, and 0.31 to 0.47 M triangles in these views; the plainer one is 0.17 to 0.28 M. Sitting on the sofa she used to count as moving on every frame, because she breathes. Now the lamps draw again on a few frames in a second.

What the house pays to answer her, Balanced at 480×270 (`--audit only=answers`): a dent in the sofa adds 5 or 6 draws and 0.03 M triangles for as long as it lasts. When the finer cloth first comes in, the lamps that light it draw their shadows again once: 1,159 draws in all, over within a few frames. The mugs, glasses and books in view from the sofa add 12 draws and 0.008 M; no lamp draws their shadows and they aren't drawn beyond 13 m. All the wet prints together are one multimesh, so one draw at most; the audit could not tell it from noise.

The close look by the fire, Balanced at 480×270 (`--fixed-fps 60 … --audit only=portrait`): 1,277 draws and 4.37 M triangles, against 2,472 and 4.37 M for the usual view from the same chair. That was with the plainer version of her, 0.276 M triangles. With the finer one, in a later run, the close look was 994 draws and 3.39 M, against 1,330 and 2.82 M for the usual view; the usual view came out 1,100 draws lighter than in the first run with nothing in it removed, probably because fewer lamps were drawing their shadows again on the measured frame, so the two runs can't be compared. What the blur behind her costs a real graphics card is unmeasured.

Her logic is part of the 0.7 ms a frame that all the game's scripts take in the container.

## Balanced on a MacBook

What made Balanced jumpy on an M1 MacBook Pro, as far as the code and Godot's own source can tell, and what was done. None of it has been timed on a Mac.

- **Dots.** Godot draws a share of the window's real dots, and full screen on a 14-inch Retina screen has 5.9 million of them, against 1.4 million in the 1600×900 window the game was tuned in. At 0.8 that was 3.8 million dots a picture. `scripts/core/pace.gd` now starts from about 2 million whatever the window (0.59 on that screen), and MetalFX fills in the rest.
- **Evenness.** With no limit on a 120 Hz screen, some pictures stay up twice as long as others. Balanced now keeps to 60 there. Pace gives up some sharpness if over a tenth of the pictures in two seconds are late and the graphics chip is the reason, and takes it back after 20 easy seconds. It remembers what turned out to be too sharp, so it doesn't go up and down.
- **The fire's shadows.** The hearth's light moves with its flames, so its shadows are drawn on every frame, and it was the one lamp indoors that also drew what is outside: 312 things and 2.36 million triangles at full detail, most of them trees behind the walls. Now it is the room and its furniture: 86 things and 0.52 million. In a picture with everything but the flames held still, the old and new shadows differ by no more than two pictures of the old.
- **Slow frames.** The water, fires and plants used to make up for a slow frame with up to four steps in the next, which made that one slow too. Now it is two at most.
- **Unseen water.** The pool and the hot tub stand still while neither is in view. A wall doesn't always count as hiding them, so they still move for some views indoors.

`tests/test_pace.gd` plays Pace against a pretend graphics chip. The `light` and `world` tests hold the other two in place.

## Known issues

- Lamp shadows on a cushion don't follow the dent as it fills out, so for the first minute they can be a little off.
- The close look by the fire is only lit by moonlight as well at the garden's fire pit: no moon reaches the living-room hearth. The room behind her stays sharp on the Performance and Mobile presets, and the daybed behind the chimney has no close look, because no warmth reaches it.
- She can't take a book from a shelf, or walk about with a cup.
- In the first-person view she isn't drawn, and neither is a cup or book while she holds it. Her sleeves were tried there, but so close to the view they are cut open.
- Turning round just inside the open front door, the door's edge passes between the view and her for about a tenth of a second, and she fades for a moment.
- Not judged on a real Mac: MetalFX smoothing, how long the bounced light takes to follow a lamp that is switched, and the speed of any of it. If something moving leaves a trail, set **Smoothing** to "Edges only".
- The oaks and birches at the edge of the woods are still dark, coarse shapes against the sky: their leaves are few and large, and they have no finer model as the firs have. Where a far tree is seen against its own hillside it is still a painted card.
- Lamps and windows are still points of light, so their shadows are softened by guesswork rather than by the size of the lamp.
- Rugs show no wet prints. They soak the water up instead.
- She never puts her forearms on the bar: glasses, taps and stools leave no clear place wide enough. She rests one hand there.
- On the Mobile preset her skin is flatter, because that renderer has no light passing through skin.
- The `weight` test has failed now and then, a hair past its limit of 1 cm where her back meets a counter.
- Speed is unmeasured on real hardware. The water and the fire are the heaviest parts when you stand close to them. If it's slow, lower **Water detail**, **Fire detail**, **Plant detail** or **Person detail** first.
- Steam can look slightly grainy up close on the lower water settings.
- Small bright reflections can break up at the edge of the screen, because reflections only know what's in view.
- Sounds are synthesised, not recorded.
- The bar and hall mirrors hold a stored picture, so they don't reflect her. You notice this more now that you can see her.
- On the Mobile preset, a few accent lights are off.
- On the Mobile preset, a few dark strips show where lamplight should fall, such as the edging of the front path. It is the same fault that turned her clothes black there. It may only be the container's software renderer, so look for it on a real phone.
- On the Mobile preset, some surfaces look dark the first time you see a room, until their shaders finish compiling. In the container that took up to 100 frames; on a second visit they're right at once. How long it takes on an iPhone is unknown.

## Installed in the container, and why

- **Godot 4.8 stable**: the engine.
- **mesa-vulkan-drivers, vulkan-tools, Xvfb**: draw pictures without a graphics card or screen.
- **Python: bpy, numpy, scipy, pillow, opencv-python-headless, shapely, mapbox_earcut, trimesh, fonttools**: build the models, textures and sounds. You only need these to rebuild assets, not to play.
