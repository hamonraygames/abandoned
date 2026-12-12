# Abandoned

> *You don't win against loneliness. You keep the fire lit.*

[![Watch the trailer](media/thumbnail.png)](media/trailer.mp4)

One playable 3D scene: a man, a wrecked cabin, a guard dog, rain and a lonely song.
It is a mood study, not a full game. Design notes are in [`ABANDONED.md`](ABANDONED.md).

## Play

Install [Godot 4.7](https://godotengine.org/download) (the standard build), then:

```sh
git clone https://github.com/hamonraygames/abandoned.git
cd abandoned
godot --path .                                        # if godot is on your PATH
/Applications/Godot.app/Contents/MacOS/Godot --path . # macOS
```

Or open Godot, choose Import, pick this folder's `project.godot`, and press F5.

| Key | Does |
|---|---|
| WASD or arrows | Walk |
| E | Whatever is at hand; the prompt at the bottom says what |
| Left click | Throw the rock he is holding |
| F | Lighter on or off |
| C | Close camera or the whole painting |

## Things to do

- **Go inside.** Climb the porch steps and open the door. The roof and walls turn
  see-through, and it is dark until you take out the lighter.
- **Light the fire.** Face the wood on the porch and take an armful, carry it to the
  hearth at the back right, lay it, take out the lighter and light it. The chimney only
  smokes once the fire is burning. With his arms full he sets the wood down to use the door.
- **Chop wood.** Take the axe from the block by the woodpile. Then any tree can be cut:
  E to chop it down (it falls away from you), E again to trim the branches, E again to
  cut it into logs. Carry the logs to the pile in front of the house, or lay them in the
  hearth. A felled tree stays felled, even after you quit.
- **Sleep** in the bed at the back left. E again to get up.
- **Throw rocks.** Pick one up and click where it should land.
- **The dog** guards its yard: it keeps a few steps off, barking, stops at the edge when
  you leave, and goes home. A rock landing near it makes it keep further away for a while.

Footsteps change with what is underfoot (boards, stone, dirt, grass), and no step or
door sounds quite the same twice.

You can walk anywhere; only solid things stop you. When something hides the man, his
outline shows through it.

## Files

| File | What it does |
|---|---|
| `main.gd` | Camera, light, weather, sound, controls, what E does, where you can walk |
| `actor.gd` | Walking, turning and animation, for both the man and the dog |
| `arms.gd` | Aims the man's arms so a hand lands exactly on a rock, log, handle or his bag |
| `house.gd` | The door, floor heights, see-through walls |
| `dog_brain.gd` | The dog's behaviour |
| `items.gd` | Rocks, the armful of wood and the lighter |
| `chopping.gd` | The axe, felling, trimming, cutting into logs, the log pile, and what is saved |
| `fire.gd`, `logs.gd` | The hearth fire and the firewood, the axe and the chopping block |
| `*.gdshader` | Wind in the leaves, ground flecks, outlines, mist and colour grade, painted skins |
| `blender/world.py`, `blender/room.py` | Everything that is not a character, placed by pixel on `ref/chapter1.png`; writes `models/solids.json`, what you cannot walk through |
| `blender/characters.py` | Man and dog: mesh, skeleton, paint from `ref/man.jpeg` and `ref/dog.png`, the dog's animations |
| `blender/mocap.py` | Puts the animation library clips (`ref/anim/`) onto the man |
| `blender/lib.py` | Camera maths, textures cut from `ref/`, mesh builder |

## After editing a model

```sh
blender -b -P blender/world.py
blender -b -P blender/characters.py
godot --headless --path . --import
```

The camera values in `main.gd` and `blender/lib.py` must stay the same, and the man's
stride in `main.gd` must match his walk clip. `shot.gd` renders the reference painting
above the scene, for comparing:

```sh
godot --path . --script res://shot.gd -- /full/path/out.png
```

## Credits

All third-party material is CC0.

- Man's animations: Universal Animation Library 1 and 2 by
  [Quaternius](https://quaternius.com) (`ref/anim/`).
- Sounds and music: listed in [`audio/CREDITS.md`](audio/CREDITS.md).

## Known gaps

- The dog's animations are hand-written and look it.
- His hands have no fingers, so held things sit at the hand rather than in a grip.
- A rock can land where it cannot be picked up again (behind the table, by the door jamb).
- The kitchen corner is hard to see through the faded front wall.
