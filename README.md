# Abandoned

> *You don't win against loneliness. You keep the fire lit.*

One playable 3D scene: a man, a wrecked cabin, a guard dog, rain. Design notes in
[`ABANDONED.md`](ABANDONED.md). Needs Godot 4.7.

```sh
/Applications/Godot.app/Contents/MacOS/Godot --path .
```

| Key | Does |
|---|---|
| WASD or arrows | Walk |
| E | Door, rock, wood, hearth, bed: whatever is at hand |
| Left click | Throw the rock where you click |
| F | Lighter on or off |
| C | Follow camera or the whole painting |

You can walk anywhere; only solid things stop you. When something hides the man, his
outline shows through it. In its yard the dog keeps a few steps off, barking; leave the
yard and it stops at the edge, then goes home.
A rock landing near it makes it hang further back for a while.

To get a fire: take wood from the porch, lay it in the hearth, take out the lighter, light it.

## Files

| File | What it does |
|---|---|
| `blender/lib.py` | Camera maths, textures cut from `ref/`, mesh builder |
| `blender/world.py` | Everything that is not a character, placed by pixel on `ref/chapter1.png` |
| `blender/characters.py` | Man and dog: mesh, skeleton, `idle`, `walk` and (dog) `run`; painted from `ref/man.jpeg` and `ref/dog.png`; strides must match `main.gd` |
| `main.gd` | Camera, light, weather, sound, controls, where you can walk |
| `house.gd`, `blender/room.py` | The door, the floors, see-through walls; the furniture |
| `dog_brain.gd` | The dog's behaviour |
| `items.gd` | Rocks and the lighter |
| `fire.gd`, `logs.gd` | The hearth fire and the firewood |
| `audio/` | Sounds and their credits |
| `actor.gd` | Walking and animation |
| `*.gdshader` | Wind in the leaves, ground flecks, outlines, mist and colour grade, the characters' painted skins |

## After editing a model

```sh
blender -b -P blender/world.py
blender -b -P blender/characters.py
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import
```

`shot.gd` renders the painting above the scene, for comparing:

```sh
/Applications/Godot.app/Contents/MacOS/Godot --path . --script res://shot.gd -- /full/path/out.png
```

The camera values in `main.gd` and `blender/lib.py` must stay the same.
