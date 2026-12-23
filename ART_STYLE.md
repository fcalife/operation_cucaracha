# Operation: Cucaracha: art style

Read this with [DESIGN.md](DESIGN.md). Every asset, texture prompt and shader tweak should answer to this file. It is Felipe's direction, written down by Claude from his references, so edit it when the direction moves.

## In one line

Everything is dark, rotten and still in use. The world was never built well, nobody maintains it, and the roach invasion is making it fall apart faster every day.

## References, and what we take from them

**White Knuckle** (concrete, brick and steel interiors):
- Near-black rooms with a few pools of warm orange light and the odd red hazard glow.
- Textures with big, visible texels and ordered dithering. Nothing is smooth.
- Brick, rust, soot and stains on every surface, with stenciled, bureaucratic signage ("SB17 HABITATION YELLOW").
- The player's hands are chunky pixel-art sprites, white-gloved and dithered, not realistic arms.

**Iron Lung** (a cramped, rusted submarine):
- A murky oxblood and brown palette, with rust bleeding over everything.
- Very low-resolution, smeared textures: pipes and walls are suggestions of pipes and walls, not detailed ones.
- One hot light, plus small green phosphor gauges and text readouts as the only clean-looking things.
- Claustrophobic, damp, oppressive.

## Principles

1. **Dark first.** Rooms are dark, with light in pools and the rest falling off to near-black. The one hard limit is gameplay: roaches and the flip-flop must always read against the floor. The floor stays a mid-dark value, and the roaches get warm highlights and a pale belly against it. Mood never wins over being able to see what you're killing.
2. **No clean surface.** Every texture is layered with wear: edge scuffs, grime in the corners, water streaks running down from the top, rust that bleeds from fasteners, stains, mold, tape and crooked repairs. If a texture looks like it just came out of a factory, it's wrong.
3. **Palette.** Rust orange, oxblood, soot brown-black, nicotine yellow, and mildew grey-green. Accents are sickly phosphor green (gauges, gas, the Purification Machine), hazard yellow-and-black stripes and emergency red. No clean white, no pure saturated colors, no pastel. The flip-flop was tried in bright pink, to pop against the dark world, but it clashed with the blood, so it is a plain worn tan. A color selector is a later idea.
4. **Decay is the story.** The roaches rot the world. Later days and stages look worse: more peeling, holes, burst pipes, stains, collapsed ceilings. The same room should be able to look sicker on day 40 than on day 1.
5. **Chunky and low-res, on purpose.**
   - The 3D view renders at a third of the window, with nearest-neighbor scaling.
   - Textures are authored small (64 to 128 px for props, up to 256 for big surfaces) and sampled with nearest filtering and mipmaps, so they stay crisp without shimmering.
   - Light is in 3 dithered bands. Props are flat-shaded, so facets show. The dither pattern is the grain, so skip other film-grain effects.
   - Anything smaller than about 3 screen pixels at real distance is wasted, except dark lines (legs, antennae), which survive well.
6. **Crooked geometry.** Low-poly and slightly wrong: off-square, sagging, warped, patched. Props stay under about 500 triangles, the swarm's roach stays under about 300, and fine detail lives in textures. Thin parts are flat ribbons that read from above.
7. **Light.** A few strong sources: warm bulbs and candles, red emergency lamps, a flickering cold fluorescent. Large dark areas are fine, as long as roaches and the player's weapon are never lost.
8. **Interface.** Terminal and stencil styling: monospaced type, phosphor green or amber on black, bureaucratic copy, dithered fills, nothing glossy. The Purification Machine is the cleanest-looking object in the game, and it's lying.
9. **Gore.** Dark and thick: oxblood and dried brown, plus yellow-green gut. Chunky pixel particles, not splashes of bright red. Blood stays (floor splats last the whole day, and the flip-flop gets filthier with every kill). Poison is a sickly yellow-green gas.
10. **Tone.** Dark absurd: a bleak, shabby world with deadpan humor in the signage and copy (see the design pillars).

## Never

- Smooth gradients, glossy or plastic surfaces, bloom, or anything that looks "polished".
- Clean white or saturated primary colors, except on warning signs.
- Textures with detail finer than the render resolution can show.
- Texture filtering that blurs (the roach and flip-flop already use nearest sampling).
- Extra post-processing over the whole screen without checking its cost on the web build.

## Already built in this style

- **Roach:** [tools/make_roach.py](tools/make_roach.py), [roach.gdshader](roach.gdshader). 206 faceted triangles, flat ribbon legs and antennae, tripod-gait legs animated in the shader, banded dithered light, per-roach size and shade, a photo-free grimy texture, and a poison death that flips it onto its back.
- **Flip-flop:** [tools/make_flipflop.py](tools/make_flipflop.py), [flipflop.gdshader](flipflop.gdshader). A thin faceted slab with a simplified thong, a worn dark sole, and a mask-driven blood layer that covers more of it with every kill in a day.
- **Placeholders still to replace:** the bedroom, props, floor and wall textures, the machine and tree screens, UI fonts, and all lighting.

## How to make a new asset

1. Model it in code or a modeling tool: faceted, crooked, under its triangle budget, one material if it's swarmed.
2. Use a UV atlas laid out in panels, and keep a placeholder PNG in the repo that shows the layout. Nano banana is given that placeholder as the reference image and asked to repaint it in place, so the layout survives.
3. Use the shared prompt preamble below, then the asset-specific part.
4. Check it in a screenshot at the game's real render size, with the other assets next to it, before moving on.

## Prompt preamble for textures

Start every texture prompt with this, then describe the asset:

> Hand-painted low-resolution game texture, 256×256, for a dark, decaying, poorly maintained world: grimy, rusted and neglected, like a dank industrial bunker or a squalid apartment taken over by pests. Chunky readable pixels with visible texels and slight dithering, a limited muted palette of rust orange, oxblood, soot brown-black, nicotine yellow and mildew grey-green, no clean white and no bright saturated colors. Everything is worn: scuffed edges, uneven stains, speckled dirt, grime collecting in crevices, water streaks, rust bleed. Flat even lighting with no baked shadows, highlights or reflections, no outlines, no text unless asked, no smooth gradients, no photographic realism. Keep the exact layout, shapes and positions of the reference image, and repaint it in place. PNG, same size.
