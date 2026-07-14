# Asset sources — fixing the vibe

The problem isn't that the current assets are bad; it's that LPC reads as
"generic RPG Maker village," which is the opposite of this game's register.
The design doc already names what the art must do: muted palette, fewer
things on screen, larger sprites whose posture carries story, light and
sound doing the narration. Everything below was checked (July 2026) to be
downloadable, free, and legal for commercial use.

**Recommended direction: the Mana Seed free tier.** One artist (Seliel the
Shaper), one palette discipline, SNES *Secret of Mana* mood — painterly,
autumnal, quiet. The free samples across their packs are style-coherent
with each other, so the slice stops looking stitched together. Bonus: the
game's leaning is a single autumn→winter arc, and the seasonal forest sets
are literally that.

---

## 1. Art — replace the LPC set

| Need | Asset | License | Link |
|---|---|---|---|
| The man | **Mana Seed "Character Base" — free demo** (2.0). Full first page of movement animations in 4 directions, 4 outfits, 2 hairstyles, 10 skin tones. Explicitly free for commercial use. | Mana Seed User License, no per-product limit on free files | https://seliel-the-shaper.itch.io/character-base |
| The man (alt) | **Mana Seed "Farmer Sprite System" — free sample** (248 kB). Same base, farming-sim verbs (carry, sit, tool use) — closer to this game's actions. Pick one; the two bases aren't interchangeable. | Same | https://seliel-the-shaper.itch.io/farmer-base |
| Ground, trees, cliffs, water | **Seasonal Forest free samples — Autumn + Winter**. 16×16, "moody fall forests" is the pack's own description. Includes bare-tree variants (the old fruit tree, late-game). | Same | https://seliel-the-shaper.itch.io/autumn-forest · https://seliel-the-shaper.itch.io/winter-forest |
| The wrecked house | **Abandoned House Builder** (YvLong). Modular dilapidated walls/floors/furniture, 16×16, made precisely for "rebuild it piece by piece." Fully free. | Free, commercial OK, credit optional, no resale of raw files | https://yvlong.itch.io/abandonedhouse |
| The dog | Option A: keep Shepardskin's CC0 dog you already have but **recolor to the new palette** (it's the cheapest way to make it belong). Option B: **Dog Spritesheets** by Jason of GDN — CC0, idle/walk/run, side-profile (fine for a dog in ¾ top-down). | CC0 | https://opengameart.org/content/dog-spritesheets |

### Unlocked by staying non-commercial

Since this game won't be sold, non-commercial licenses are fair game too:

| Need | Asset | License | Link |
|---|---|---|---|
| Whole-world alternative: dark, misty forest | **Mystic Woods** (Game Endeavor) — 16×16, one of the moodiest top-down packs on itch. Free version covers tiles, props, animated character. The single strongest "vibe in one download" option. | Free version: non-commercial only, no redistribution | https://game-endeavor.itch.io/mystic-woods |

Scale check: viewport is 480×270 → 30×17 tiles at 16 px. Mana Seed
characters stand ~2 tiles tall, which lands exactly in the doc's
"larger than Stardew, 32–48 px" requirement without changing the camera.

If the slice proves the style and you want the full packs later: Autumn
Forest is $19.99, Forest of Seasons bundle $39.95, Farmer Sprite $29.99.
The free samples are real working subsets, not screenshots — the slice
can ship on them.

## 2. Audio — the actual narrator

| Need | Source | License | Link |
|---|---|---|---|
| Pro-grade rain, wind, fire, weather beds | **Sonniss GDC Game Audio Bundles** — 2026 edition ~7.5 GB, archive of all years 200+ GB. Professional libraries, royalty-free, no attribution, unlimited projects. This is the single best free audio source in games. | Sonniss GDC license (very permissive) | https://gdc.sonniss.com · https://sonniss.com/gameaudiogdc |
| Specific layers: rain-on-roof vs rain-on-ground, wind through gaps, distant dog barks, collar jingle | **Freesound with the CC0 filter**. Search terms that map to your world-state flags: "rain roof interior loop", "wind gap whistle", "dog bark distant", "collar jingle". | Filter to CC0 per sound | https://freesound.org/search/?license=cc0 |
| Sparse post-midpoint score | **Contemplative Fantasy Vol. 1** (YannZ) — solitary piano building outward, on-theme. **Dark Ambient Piano** (Rusted Music Studio) — 10 slow introspective pieces. **Free Ambient Music Pack** (LonePeakMusic). | Check each page — free packs, most want credit | https://yannz41.itch.io/contemplative-fantasy-music-pack · https://rustedstudio.itch.io/free-music-dark-ambient-piano · https://lonepeakmusic.itch.io/free-ambient-music |
| CC0 music fallback | **itch.io CC0 music tag** | CC0 | https://itch.io/game-assets/tag-cc0/tag-music |

Remember the design rule: the roof-repair beat is *the same rain, new
surface*. That's two Sonniss layers crossfaded on a world-state flag —
you already have the audio.gd bus for it.

## 3. Light & weather — "the vibe engine"

| Need | Source | License | Link |
|---|---|---|---|
| Drifting fog overlay | **2D fog overlay** on Godot Shaders — noise-scrolled fog, drop-in CanvasItem shader | CC0 | https://godotshaders.com/shader/2d-fog-overlay-2/ |
| More fog / rain shaders | Godot Shaders fog type + rain tag (most entries CC0, check each) | Mostly CC0 | https://godotshaders.com/shader-type/fog/ · https://godotshaders.com/shader-tag/rain/ |
| Rain splash / dust / ember particles | **Kenney Particle Pack** — everything Kenney ships is CC0 | CC0 | https://kenney.nl/assets/particle-pack |

The doc calls light the fourth character: warm window + blue dusk is a
`CanvasModulate` (deep blue, like your existing clear color) + Godot 2D
`PointLight2D` in warm amber at the window — no asset needed, just the
two colors fighting each other. The shaders above are the fog/rain layer
on top.

## 4. License bookkeeping

- Everything above is free for commercial use; only the LPC assets you'd
  be *removing* carry CC-BY-SA share-alike. Dropping them actually
  un-encumbers your derivative art.
- Mana Seed files: don't redistribute raw sheets; credit "Seliel the
  Shaper" (appreciated, and required reading: their user license —
  https://selieltheshaper.weebly.com/user-license.html).
- Update `assets/CREDITS.md` as things land; same format as now.

## 5. If stock still feels wrong — the paid & custom routes

Name the real problem first: stock packs are built to be generic — bright,
broad-appeal, "asset pack look." A desaturated rainy melancholy vignette
is almost nothing's target market. Vibe games get their identity from
**art direction applied on top** (one palette, lighting, restraint), or
from **custom art**. Money buys you position on that ladder:

### Tier A — premium packs (~$5–40)

| Option | Why | Caveat | Link |
|---|---|---|---|
| **GuttyKreum — The Japan Collection** (esp. *Overgrown Backstreets*, *Forest Graveyard*, Rural Japan bundle). 32×32, and the most atmospheric stock pixel art on itch, full stop. Free City pack to test style fit. | Overgrown, quiet, abandoned-places mood is his entire brand | It's Japan-themed. But consider: an abandoned *akiya* farmhouse, an old persimmon tree, a stray dog — arguably MORE on-theme than a European cottage. Re-theming the setting is a real option. | https://guttykreum.itch.io · https://guttykreum.itch.io/the-japan-collection-overgrown-backstreets |
| **Seliel full packs** — Forest of Seasons bundle $39.95; **Iconic Homestead** has official *ruined/run-down house variants* — literally your repair states as drawn tiles | The full packs are much richer than the samples that underwhelmed you; ruins→repaired is your core loop in tile form | Still "SNES pretty" until you do a palette/light pass | https://itch.io/s/33657/-forest-of-seasons-bundle · https://seliel-the-shaper.itch.io/iconic-homestead |
| **shubibubi — Cozy series** (Cozy Farm is pay-what-you-want, commercial OK; 100 Winter Things, etc.) | Muted, soft, calm — closest stock palette to "meditation" | Cozy ≠ melancholy; needs the light/fog layer to turn lonely | https://shubibubi.itch.io/cozy-farm |

### Tier B — hybrid: stock filler + commissioned hero art (~$300–800)

The eye only lingers on a few things in this game: the man, the dog, the
house, the tree. Commission exactly those four from one artist (matched
to whatever ground tileset you use) and let stock carry grass and rocks.
Character sprites with animations run **$20–70+ each**; a scoped set of
hero pieces from a mid-rate artist ($15–35/hr) lands in the hundreds,
not thousands. This is the best vibe-per-dollar on this list.

### Tier C — full custom slice (~$1,000–3,000)

Full comprehensive tilesets run $9–18k, but you don't need one — the
game is ONE location. One screen's worth of tiles + 1 character + 1 dog
+ house repair states is roughly 40–80 artist-hours. That's the price
of "looks like nothing else," and it's affordable *because* the design
doc kept scope to a single place.

Where to hire: itch.io Help Wanted board (https://itch.io/board/10100/help-wanted-or-offered),
OpenGameArt open commissions (https://opengameart.org/taxonomy/term/87),
r/gameDevClassifieds. Seliel also takes commissions for Mana Seed-style
work (https://selieltheshaper.weebly.com/commissions.html) — matched
hero pieces over their tiles would look native.

### Tier D — costs nothing, multiplies everything above

*A Short Hike* is simple geometry + a ruthless palette + post-processing.
In Godot that's: quantize the whole screen to one 16–32 color palette
(CC0 shader: https://godotshaders.com/shader/angled-pixelation-with-color-palette-quantization-and-fog/),
CanvasModulate for time-of-day, warm PointLight2D against cold ambient,
fog layer. Do this FIRST — it's the difference between "asset pack" and
"a game with a look," and it changes how every pack above reads. Any
tileset shoved through your palette becomes your tileset.

## 6. The 3D pivot — low-poly models + pixel-art shader

Validation first: **A Short Hike — already a reference in the design
doc — is a 3D low-poly game with a pixelation filter.** And the moods
you're chasing (Firewatch, The Last of Us) are *lighting* moods: dusk
against a warm window, god-rays through a broken roof, long shadows.
In 3D, Godot gives you all of that for free — DirectionalLight3D,
volumetric fog, real shadows — instead of you faking it with 2D shaders.
"Light is the fourth character" is an argument FOR this pivot.

### Models — all free, all game-ready

| Need | Source | License | Link |
|---|---|---|---|
| Everything: trees, rocks, cabin parts, furniture, campfire | **Kenney** — Nature Kit, Survival Kit, Furniture Kit, and ~40 more kits. The default first stop. | CC0 | https://kenney.nl/assets (filter: 3D) |
| Nature, buildings, characters, and **an animated dog** | **Quaternius** — 70+ packs, 2500+ models, rigged and animated, FBX/GLTF (Godot-ready) | CC0 | https://quaternius.com · dog: https://poly.pizza/m/2kUk0QqpCg |
| Character kits (stylized people, modular) | **KayKit** by Kay Lousberg — character + environment kits | CC0 (check per pack) | https://kaylousberg.itch.io |
| Search everything at once | **Poly Pizza** — aggregator of CC0/CC-BY low-poly (Kenney, Quaternius, Google Poly archive) | Per-model, filterable | https://poly.pizza |
| Anything missing | Sketchfab, downloadable + CC0/CC-BY filters | Per-model | https://sketchfab.com/search?features=downloadable&licenses=322a749bcfa841b29dff1e8a1bb74b0b&type=models |

### Animation — this solves your "posture carries narrative" problem

**Mixamo** (Adobe): free, commercial use in games allowed, no credit
required, only restriction is no raw-file redistribution. Auto-rigs any
humanoid model, then gives you a searchable library including *sad idle,
tired walk, sitting, kneeling, hammering* — the slumped→upright arc the
design doc wants is literally browsable clips. https://www.mixamo.com

### The pixel-art shader in Godot 4

The core trick is embarrassingly small: render the 3D world into a
**SubViewport at 480×270** (your existing resolution!) with nearest-
neighbor upscale. That alone is the A Short Hike look. Layers on top,
in order of effort:

1. SubViewport at 480×270 + nearest filter — the look, day one.
   Setup guide: https://www.gdquest.com/library/pixel_art_setup_godot4/
2. Palette quantization + dither post-shader (godotshaders.com, CC0) —
   locks every model, whatever its source, into YOUR palette. Same
   Tier D logic as 2D: this is what makes mixed asset packs cohere.
3. Toon/cel shading on materials — flattens low-poly into "drawn."
4. The full t3ssel8r treatment (texel-snapped camera so pixels don't
   swim, pixel-perfect outlines, per-object resolution) — complete
   Godot 4 writeup: https://www.davidhol.land/articles/3d-pixel-art-rendering/
   Ready-made pack with live demo: https://nojoule.itch.io/pixel-art-shaders
5. PSX-style vertex snap + fog shaders (godotshaders.com "psx" tag) —
   an alternative retro-3D mood, arguably even lonelier.

### What survives the pivot

Everything that matters: the design doc, the 480×270 identity, the
audio system and buses (sound was always the narrator — unchanged), the
world-state flag architecture in blackboard.gd. What gets rebuilt: the
world scene, in 3D. The 2D slice becomes the storyboard.

## 7. Order of operations (vibe per hour of work)

1. Sonniss rain + wind layers into the existing audio buses — biggest
   vibe jump, zero art risk.
2. Fog shader + CanvasModulate dusk pass over the current scene — second
   biggest, still zero art risk.
3. Swap ground/trees to Autumn Forest sample.
4. Swap the man to the Mana Seed base.
5. House to Abandoned House Builder pieces; recolor the dog last.

Steps 1–2 will tell you how much of "assets feel like shit" was actually
"scene has no atmosphere layer." Possibly most of it.
