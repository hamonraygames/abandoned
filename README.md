# Abandoned — vertical slice

> *You don't win against loneliness. You keep the fire lit.*

A quiet game about rebuilding a sense of belonging out of discarded things. This
repo is the **vertical slice**: the first five minutes, built to prove the three
riskiest bets before any farm plot exists — textless onboarding, sound as the
narrator, and patience as a mechanic.

The full design blueprint lives in [`ABANDONED.md`](ABANDONED.md) *(add it here)*.

## The slice, in one sentence

You arrive in the rain. The dog barks and flees. You drag the one dry board over
the one dry corner of the wrecked house and sit under it — and the rain **sound
changes** while a warm light grows around you. No tutorial text.

## Run it

Open the folder in **Godot 4.7+** and press Play, or from the command line:

```sh
# play
godot --path .

# headless logic tests (the shelter rule, the blackboard)
godot --headless --path . --script res://tests/run_tests.gd

# render a still to eyeball it (needs a real renderer, not --headless)
godot --path . --script res://tests/screenshot.gd -- out.png 70            # arrival
godot --path . --script res://tests/screenshot.gd -- out.png 160 sheltered # payoff
```

On macOS the binary is `/Applications/Godot.app/Contents/MacOS/Godot`.

## Controls

| Action | Key |
|---|---|
| Move | WASD / arrows |
| Pick up / place the board | E |
| Sit / shelter at the doorway | Space |

Drag the board to the doorstep, then sit — the rain muffles, a warm light grows,
and a little music starts. That is the whole beat.

## Architecture — why it's built this way

The design pillar is *every mechanic must express loneliness or the slow repair
of it*, and its corollary here is that **systems never read game objects to decide
how the world feels** — they read named flags off a central blackboard. That
indirection is what lets sound and light narrate.

```
scripts/
  blackboard.gd  Autoload singleton. The single source of truth. `sheltered` is
                 DERIVED from man_seated + board_placed; everything subscribes to
                 its `changed` signal. (Verified by tests/run_tests.gd.)
  audio.gd       Autoload. Sound is the narrator, using REAL recorded audio
                 (assets/audio, CC0). Exposed: rain in the open + a low weather
                 rumble through the gap. Sheltered: the rain muffles (low-pass),
                 the rumble drops, and an ambient piano fades in. Same weather,
                 transformed meaning — crossfaded when `sheltered` flips.
  art.gd         Loads and slices the crafted LPC art (character walk frames,
                 dog poses, house pieces, tree) and generates the two purely
                 atmospheric textures (warm glow, vignette).
  world.gd       Builds the one location and wires the entities together. The
                 sunny LPC art is carried to rainy dusk by a cool color-grade,
                 the rain overlay, the doorway glow, and a vignette.
  man.gd         Movement + the two verbs, on an LPC 4-direction walk cycle.
  dog.gd         LPC dog. Barks from a distance, flees when approached. Seeds
                 Circle 4: when the man settles, its resting spot drifts closer.
  rain.gd        Hand-rolled rain so density can thin under the intact roof.
  glow.gd        Light is the fourth character. A warm glow grows in the doorway
                 as the man settles — the seed of the thesis image.
```

Art is crafted LPC (CC-BY-SA) and audio is real recordings (CC0); the two purely
atmospheric textures (glow, vignette) are generated. See `assets/CREDITS.md` for
attribution — **required** for the CC-BY-SA art.

## What's deliberately NOT here yet

Per the blueprint's scope discipline, the slice stops at the first beat. Not built:
hand-feeding the dog (the emotional midpoint), the farm/tree tending loop, the
day/night clock, regression events, and the traveler ending. The blackboard and
audio-bus systems are structured so those attach as new flags and subscribers
rather than rewrites.

## Next steps (in priority order)

1. **Feel of the verbs.** The moment-to-moment game is dragging, hammering,
   feeding — give the board real weight, add the nail-and-settle sound, and let
   the hammer swing itself regress/recover with `man_ease`.
2. **The day.** Add the missing clock: short days, 2–3 meaningful acts each,
   daylight scarcity (not hunger) as the gentle pressure.
3. **One full dog-trust step.** Food left out, eaten only after you walk away —
   the first real test of patience-as-mechanic.
