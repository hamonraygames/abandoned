# ABANDONED
### A Game Design Blueprint

*A quiet game about rebuilding a sense of belonging out of discarded things.*

---

## 1. Pitch

A man abandoned by his village wanders the wild until he reaches a wrecked house, an old fruit tree, and a stray dog that barks and keeps its distance. He decides to stay. The player repairs the house, tends the land, earns the dog's trust, and — if they choose — leaves the door open to the world again.

**One line:** You don't win against loneliness. You keep the fire lit.

**Genre:** Narrative survival vignette / contemplative crafting
**Perspective:** Top-down 2.5D pixel art
**Length:** 2–4 hours, one location, open-ended after the arc completes
**Comparables:** *A Short Hike* (scope & warmth), *Firewatch* (emotional arc), *Eastward* (2.5D pixel depth) — but the loop is closer to a stripped-down, solitary Stardew with story where the dialogue would be

---

## 2. Theme & Design Pillar

Everything in the game is abandoned: the man, the dog, the house, the objects you scavenge. The core loop is not "survive" — it is **rebuild belonging from discarded things**.

**The one design rule:** every mechanic must express loneliness or the slow repair of it. Anything that is just genre-standard survival furniture (hunger meters, tech trees, combat) is cut unless it justifies itself against this rule.

---

## 3. Story

### The man
Why he was abandoned is never stated outright — but it is *specific*, and partly his fault. After a loss, he withdrew, grew prickly, pushed people away until leaving and being left became indistinguishable. Rebuilding the house is rebuilding the part of himself that let things fall apart.

**Delivery:** no cutscenes, little or no text. Fragments only — a muttered line while hammering, a memory triggered by a found object in the wreckage (a child's toy, a letter too water-damaged to read). The player assembles the backstory the way they assemble the farm.

### The dog
An abandoned dog barking at an abandoned man — the story's mirror. Trust is a slow mechanic, never instant:

1. Barks from a distance, flees when approached
2. Player leaves food out; dog eats only after the player walks away
3. Distance shrinks over days
4. First hand-feeding — **the emotional midpoint of the game**, bigger than any crafting milestone
5. Dog sleeps by the fire; barking is replaced by the jingle of it trotting behind you

The dog teaches the game's lesson: trust is built by leaving the door open, not by chasing.

### The tree
An old fruit tree that keeps giving despite being abandoned — the quiet counterpoint. It is the one thing there that never abandoned anything. It feeds the player early, responds to care (pruning, watering), and changes with the seasons. Whatever ending the player reaches: *the tree still fruits.*

### The traveler (the ending)
Late in the game, smoke appears on a distant ridge. Nothing happens if ignored. But the player *can* build something visible — a beacon, a repaired weathervane, a lit lantern on the gate. If they do, days later, a traveler passes on the road. They don't stay. They stop, trade a few words or a small gift, and move on.

The game is not about being rescued from solitude. It is about becoming the kind of place — and person — someone would stop at.

**Both endings are valid:**
- **The open door:** signal built, traveler stops. Warmth.
- **The quiet life:** no signal, no visitor. Not punished. Just quieter.

---

## 4. Structure: Concentric Circles of Repair

The world is open; the emotional gravity moves outward through five circles. Players roam freely between them.

| Circle | Focus | Example actions |
|---|---|---|
| **1. Self** | Eat, sleep, warmth | Fruit from the tree, dry corner to sleep in, first fire |
| **2. Home** | Roof, walls, hearth | Scavenge boards, patch the roof, repair windows, light the hearth |
| **3. Land** | Farm, tree, well | Clear plots, plant scavenged seeds, tend the tree, fix the well |
| **4. Bond** | The dog | Feed, wait, earn trust, companion |
| **5. The door** | The world | Build the signal (or don't); the traveler beat |

**"Open-ended" means the outer circles never close.** There is always another plot to plant, and whether the beacon gets built is forever the player's call.

---

## 5. Narrative System: Authored Beats, Player Timeline

The tension between *touching story* and *open-ended sandbox* is resolved by authoring the **beats** but not the **timeline**. The story is a set of thresholds crossed whenever the player crosses them:

- First night under a roof that doesn't leak
- First time the dog eats from your hand
- First harvest
- First time the man hums while working
- First warm window seen from the field at dusk

Every beat is triggered by player action, never by a calendar. The player feels they *caused* the story — because they did — but every beat is written.

---

## 6. No Death — Regression Instead

Traditional death would turn abandonment into a resource puzzle and cheapen the theme. Instead, bad stretches cause **regression**:

- A storm damages the roof
- The dog goes missing for two days
- The man stops whistling, walks slower, pauses in doorways

Damage is emotional and environmental. Recovery is doing the small things again — fixing, feeding, tending. The loop itself is the message.

**Fairness rules (from review):**
- Regression never destroys more than one session can restore. The storm damages *a section* of roof, not the roof.
- Repairing the second time is different from the first — faster, quieter, the man hums through it. Repetition with growth, not a treadmill.

---

## 7. Presentation

### Sound is the narrator
No dialogue, possibly no text at all. The world's emotional state lives in layered ambient audio toggled by world-state flags:

- Wind whistles *through* the broken roof → after repair, rain falls *on* the roof. Same weather, transformed meaning.
- Dog: distant barking → mid-distance → silence and collar-jingle behind you
- The man: silence → humming → whistling while he works
- Late-game test: a player should be able to close their eyes and *hear* how far they've come

### Pixel art
- Top-down 2.5D with Y-sorting for depth
- Sprites **larger than Stardew scale** (32–48px) — the man's posture and gait carry narrative weight (slumped/upright, slow/purposeful) that other games delegate to dialogue
- Fewer things on screen, stronger palette
- References: *Eastward* (2.5D depth), *A Short Hike* (low detail + palette + audio)

### Animation must be genuine
Every action is played from real captured motion (the Quaternius libraries), never a stand-in pose or a tween that only looks like it.

- What he holds follows his actual hand through the clip. A blow lands when the captured swing reaches its low point, so the sound, chips and notch fall on the real contact, not on a timer.
- Things that fall obey weight: a felled tree is a rod hinged at its foot. It creaks, leans slowly, gathers speed, lands and bounces, so a tall tree takes longer than a short one and always falls away from him.
- A new action needs a matching clip first. If the library has none, change the action rather than fake it.

### Wood
Every tree in the woods can be cut, and it stays cut, even after quitting. Nothing grows back.

1. Take the axe from the block by the woodpile (E).
2. Chop a tree. A thicker trunk takes more blows, a notch grows on his side, and it falls away from him.
3. Trim it: he walks the length of the trunk, taking the branches and needles off in stages.
4. Cut the trunk into logs, one blow sequence per cut. Each log drops to the ground.
5. Carry up to three logs at a time. Stack them in front of the house, or lay them on the hearth as fuel.

The pile is the stock for later building.

### Light is the fourth character
Build the lighting system early — it is the vibe engine. Long shadows from the old tree at dusk. The first repaired window glowing from inside while you walk back from the field.

**The thesis image** (poster, trailer thumbnail, emotional core in one frame): warm window, blue dusk, dog on the porch.

---

## 8. The First Five Minutes

Vibe games live or die on whether the opening *is* the thesis. The whole game in miniature:

> You arrive. It's raining. The dog barks and flees. The very first interaction is dragging one dry board over the one dry corner of the house and sitting under it — and the rain sound changes.

No tutorial text.

**→ This is the slice implemented in this repo.**

---

## 9. Scope & Production

**Deliberately small.** 2–4 hours, one location, perhaps one full season cycle.

**Reasoning:** the long farming-sim version competes with Stardew Valley and loses — that genre's joy is abundance and community, the opposite of this theme. The short version competes with nothing; a small, complete emotional arc *is* the product. It is also finishable by a small team or solo developer. A small game that resonates can always be expanded; a big one that sprawled cannot be rescued.

**Engine:** Godot — excellent 2D, built-in Y-sorting for 2.5D, tilemap and audio-bus tooling that fits exactly this game, fast iteration on light/sound/feel.

---

## 10. What This Game Is Not

- Not a survival game with hunger bars and death
- Not a combat game
- Not a content treadmill or tech tree
- Not a story *told to* the player — a story the player *does*

---

## 11. Open Questions & Working Decisions

- Backstory fragments: which found objects, which muttered lines *(open)*
- Season count: single autumn-into-winter arc *(leaning: single arc; first snowfall = ending image)*
- Whether the traveler can return *(leaning: passes once; the road wakes up ambiently after)*
- Music: diegetic-only until the hand-feeding midpoint, then sparse score enters *(leaning)*
- Text: no *readable* text, but wordless vocalization allowed — mutters, hums, sighs *(leaning)*
- Name of the dog: a player action gated behind trust; the "name" is a whistle-call composed of a few tones *(leaning)*

---

*Working title: **Abandoned***
