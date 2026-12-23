# Operation: Cucaracha: session handoff

Last updated: 2026-12-20. Read this with [DESIGN.md](DESIGN.md), which holds the game design, and [ART_STYLE.md](ART_STYLE.md), which holds the art direction (check every new asset against it). This file holds everything else: the plan, what's built, what's missing and how to work on it.

## Where we stand

- **Milestones 0–3 of 7 are built.** The core loop is playable in the bedroom: a timed day, the ROACH PURIFICATION MACHINE, the tech tree, then the next day.
- **The fun check passed, with one complaint.** Felipe's verdict: "Game works and is awesome... basic fun has been achieved... but upgrades need some work to remove the early repetitiveness."
- **Current step: game feel, piece by piece,** with placeholder assets, until Felipe says he's satisfied. He hasn't said so yet. See the table below.
- **After that: the early upgrades rework** (nothing decided yet), then **milestone 4** (house stage, walking, second weapon).
- **Git:** the repo is on `master`, with no commits and every file untracked. Felipe handles commits, so don't commit or nag about it.
- **Since 2026-12-10 the game gained a second weapon and a new look.** Read [Bug Spray](#bug-spray), [Roaches: model, look and corpses](#roaches-model-look-and-corpses), [The flip-flop's look](#the-flip-flops-look), [Loading screen](#loading-screen) and [Art and assets](#art-and-assets). In short: Bug Spray (key `1`, poison dome with fog, spray can in the left hand), a custom animated roach, a modeled flip-flop that gets bloodier with kills, poison deaths that leave corpses for the rest of the day, a loading screen that preloads and warms up shaders, and `ART_STYLE.md`.
- **Test-friendly settings are still in:** the bedroom day is **15 s** (was 25), and the tree screen has debug buttons (+10/+100/+1000 silver). Remove or restore both before anyone else plays.

### Game feel so far

| Piece | Felipe's verdict |
|---|---|
| Roaches scatter from attacks | Likes it |
| Smack from above, at an angle, instant hit | Likes it, picked over a flat drop |
| Bedroom with a chair in the middle and four roach holes | Likes it |
| Charged throw, with the stuck flip-flop | "Very cool". The wall pose was redone after his feedback, and he called the result "excellent work" |
| Attacks on walls, ceiling, door and furniture | Uses them, no complaints since the wall pose was fixed |
| Outline reticle | His idea. He asked to remove the bubble around it, which is done but he hasn't seen it yet |
| Dust, blood and gore | No explicit verdict |
| Breakable furniture, armor, damage flash | His design. No explicit verdict on how breaking feels |
| Round music, between-rounds music, charging hum | Placeholders, no verdict on quality or volume |
| Multi-kill sounds | Distinguishable, but the bigger ones sound like static |
| Bug Spray: cloud look (dome of mist, swirl, color ramp, flecks) | Iterated to "looks good" over many rounds. Last asks done: less opaque, less swirly and more turbulent, gas slows and drifts up then down, narrower color range |
| Spray can in the left hand, nozzle jet | Texture is his ("looks good"), he asked for the can to show only when `1` is pressed. Jet was called "pathetic" and was rebuilt, then "pretty good" |
| Poison death (flip, flail, still) and corpses staying all day | Asked for both. Corpses can be splatted by a smack |
| Custom roach (206 tris, wiggling legs) | "Clearly read as roaches... look disgusting". Texture is his. He asked for shorter, thicker legs and kept the dithered light |
| Flip-flop model with blood that grows | "Looks excellent". He chose the blood texture I generated over the one from an image generator, and a pink base was tried and rejected (clashed with the blood) |

**Felipe will replace all sounds and music with real assets, so don't tune the generated ones.**

Already agreed, not built:
- Holding the button to keep attacking will be an **upgrade**, not a default.
- Smack damage will be upgradable, so that the basic attack eventually gets past the bed's armor. `day.gd` already reads the `smack_damage` stat, so it only needs a row in `Data.TREE`.
- Upgrades will change the charged throw's radius range.
- Armored roaches, using the same armor rule as furniture. Not scheduled.
- Screen shake arrives with the first heavy weapon, see [Weapon effects](#weapon-effects).
- Prop hurt flash could scale with the damage actually dealt (a faint flicker for a 0.1 hit, full flash for a big one). Today every hit that gets past armor flashes at full strength. Felipe said "later", not now.

### First moves next session

1. Read this file and `DESIGN.md`.
2. Run the boot check and rules check (see [Commands](#commands)), then launch the game for Felipe.
3. Ask whether he has more game-feel pieces in mind, or is ready for the early upgrades rework.
4. For the rework, ask what felt repetitive, using [The open problem](#the-open-problem-early-repetitiveness) as a starting point. He hasn't given details, and the causes listed there are only guesses. Agree on the changes before making them.

## The plan

| # | Contents | Status |
|---|---|---|
| 0 | Input actions, low-res 3D display, web export preset | Done, confirmed by Felipe |
| 1 | Bedroom, stationary first-person view, flip-flop, roach swarm | Done, confirmed by Felipe |
| 2 | Day timer, end early, gauge with thresholds, machine screen, silver, saving | Done, confirmed by Felipe, including web saves |
| 3 | Small tree, respec, diamonds, stage target and advance | Done, fun check passed with the complaint above |
| – | **Rework early upgrades to reduce repetitiveness** | **Next, after game feel** |
| 4 | House stage, WASD, fixed nests, spawn upgrades, second weapon, stage 1→2 transition | Not started. The second weapon (Bug Spray) was built early, see its section |
| 5 | Traps, overhead setup view, saved layouts | Not started |
| 6 | A few achievements, a first tuning pass, shareable web build | Not started |

The first-playable scope ends at milestone 6 (see `DESIGN.md`). Soon after it, run a small separate test of the vehicle camera and controller, since the first build doesn't exercise them.

### Milestone 4 notes

- **Stage:** add `stages/house.tscn` using the same node layout as `bedroom.tscn` (`PlayerStart`, `Nests`, `Props`, script `stage.gd`, and all three nodes are required), plus an entry in `Data.STAGES`.
- **Movement:** set `player_can_move = true` on the stage. `player.gd` already walks with WASD, but clamps to a square (`ROOM_LIMIT`, marked with a `ponytail:` comment). Replace that with real collision against walls and furniture, because a house has rooms.
- **Roach pathing:** `swarm.gd` steers using `bounds` and `blocked` rectangles only. A multi-room house needs doorways, which may work with enough rectangles. Check that roaches can actually reach every room.
- **Aiming:** already a raycast against the stage, so walls and furniture block attacks. The kill circle itself still ignores them, so a smack next to a thin wall would kill on the other side.
- **Smack range:** the flip-flop reaches the whole floor, which only exists to make the stationary bedroom playable. A walking player probably wants limited reach. This is a design question for Felipe.
- **Nests:** `DESIGN.md` says nests are hand-placed and unlock in order, with slightly varied waves. Today every nest is active from the start, and spawning cycles through them evenly.
- **Weapons:** the Bug Spray exists (key `1`, a poison cloud, see its section). It isn't a held weapon: `weapon_1` fires it from `day.gd` and the flip-flop stays equipped. There's no real weapon switching, and `weapon_2`–`weapon_4` do nothing. The flip-flop's stats, sounds and effects come from its dictionary, but its swing and throw are hard-coded in `player.gd`.
- **Stage advance:** `Game.finish_day` already moves `stage_index` forward, but this has never run with a real second stage. Add a test for it.
- **Machine text:** `machine.gd` has a hard-coded "The House awaits (not in this build)." line to remove.
- **Art:** Felipe is due to choose asset packs by this milestone. Offer a shortlist of free or paid packs that suit the grungy low-res look. Downloads need his approval.

### Milestone 5 notes

- Traps have limited uses per day, stay where placed, and are placed only before the day, in a saved per-stage layout. No placing during the day, as Felipe found it confusing.
- The setup screen is an overhead view, shown only after traps are unlocked, and it should cost almost no time when nothing changes.
- Trap kills feed the gauge like all other kills.
- Add `layouts` to the save.

### Milestone 6 notes

- Achievements come in three tiers (effortless, directed play, extreme late-game) and pay diamonds.
- Make the web build shareable. Check how it behaves on a real host, since it's only been run from `localhost`.
- Remove or hide "Reset progress" if testers shouldn't have it.

## What's built

### Milestone 0: foundation
- Godot 4.8 RC3, standard build, GDScript, Compatibility renderer.
- Input actions in `project.godot`, using physical keys: `move_forward`, `move_back`, `move_left`, `move_right`, `fire` (left click), `special_fire` (right click), `action` (E), `weapon_1`–`weapon_4`.
- 3D renders into a `SubViewport` at one third of window resolution (384×216 at the default 1152×648) with nearest-neighbor scaling, while UI stays sharp. Change it with `stretch_shrink` on the `View` node in `day.tscn`.
- Web export preset "Web", with threads off so it runs on simple hosts without special headers. `tests/*` is excluded.
- Export templates for 4.8 RC3 are installed on Felipe's machine.

### Milestone 1: bedroom and swarm
- Stationary first-person view from a chair in the middle of the room, with free mouselook. The player climbed on it in a panic when the first roaches came out of the walls. It replaced sitting on the bed, where reaching across the whole room made no sense.
- Flip-flop: one mesh that drops on the target from above, squashes, springs up and returns to the hand (see [Flip-flop swing](#flip-flop-swing)), a small camera jolt, dust on every smack, blood and gore on kills, splats on the floor (up to 1,024, about 340 kills, the oldest are recycled) and a placeholder noise squish generated in code.
- The swarm uses packed arrays and one `MultiMesh`, with no node per roach. See [Swarm internals](#swarm-internals).
- Felipe's reaction: "feels AWESOME, even at this early stage and with primitive graphics!"

### Milestone 2: the day
- A day runs only while the mouse is captured. Esc or losing window focus pauses everything, and the pause screen offers "End day early".
- Red gauge, with thresholds at 25%, 50%, 75% and 100% of the target: BRUTAL +10%, ANNIHILATION +20%, CARNAGE +30%, EXTERMINATION +50%. A bonus applies only to kills after reaching its threshold, and a batch of kills is split correctly across thresholds.
- Machine screen: a 1.5-second drain (any click or key skips it), a silver payout, then a verdict.
- Saves after each day and each tree change. Quitting mid-day discards that day.

### Milestone 3: progression
- A tree of 10 upgrades drawn around a central node, with hints on hover. Colors show whether an upgrade is maxed, locked, available or paid in diamonds.
- "Refund everything" gives a free, full refund. "Reset progress" wipes the save and asks twice.
- Beating the stage's target pays diamonds once. After that, the bedroom just repeats.
- The game opens on the tree when `day > 1`, and goes straight to the day otherwise.

## What's missing

### Design items not implemented

| Item | Planned for |
|---|---|
| Walking gameplay and collision | M4 |
| Any stage after the bedroom | M4 and later |
| Weapon switching, and weapons beyond the Bug Spray | M4 |
| Nests unlocking in order, wave variation | M4 |
| Traps and saved layouts | M5 |
| Overhead setup view | M5 |
| Achievements (today, diamonds come only from the first win) | M6 |
| Assistants | After the first playable |
| Priority enemies (egg-layers, armored, jammers) | Not scheduled. The armor rule exists, but roaches have no health yet |
| Being hit, stuns and slows | Not scheduled |
| Enemy value growing by stage | Not scheduled, needed from later stages |
| Silver boost after stage 4, capstones, "Buy all remaining" | With stage 4 |
| Gold tree, era gate, required vs optional diamond nodes | With stage 5 |
| Refund limited to the last gate (there's only one tree today) | With stage 5 |
| Vehicle controller and camera, stages 5–9 | After the first playable, test it early |
| Gamepad support, final names, final art, music and real sound | Later |
| Prestige | Possibly after the campaign |
| Main menu, opening scene and weapon reveal | Not scheduled, see "Future idea: the opening" in `DESIGN.md` |

### Placeholder content

- The room and furniture are colored boxes. The roach, flip-flop and spray can are real (generated) models with Felipe's textures.
- All sound is a placeholder that Felipe will replace, see [Sound](#sound).
- The machine is a text screen, without any machine art.
- All numbers are placeholders.

### Behavior worth knowing

- Roaches wander, and scatter from flip-flop smacks, including misses. They don't hide.
- Attacks land on whatever is under the crosshair. High on a wall or on the ceiling they make dust and sound, but reach no roaches.
- Flying blood and gore pass through walls and furniture, and only land on the floor.
- The first click that captures the mouse can also fire the flip-flop, which is harmless so far.
- All the upgrades are stat increases. None changes how you play. See the next section.

## The open problem: early repetitiveness

Felipe's words are the only evidence: upgrades "need some work to remove the early repetitiveness". He didn't say what specifically felt repetitive. Ask him. Everything below is my analysis, not agreed design.

**Current facts**
- Bots beat the bedroom in these numbers of days with the 0.25 m radius: casual 12–16, average 6–7, skilled 4 (2026-12-10, with the breakable furniture in). Bots aim instantly and never throw.
- Felipe took about 30 days to beat it, with the older, larger 0.35 m radius, against about 11 planned. His current save was reset on 2026-12-10 and is on day 23 with 5 upgrade levels, but many of those days were spent testing features, so it says little about pace.
- In the casual bot's log, it bought about 1–2 levels a day, reaching 19 levels by the win.
- The tree holds 24 silver levels (2,060 silver in total), plus the 2-diamond Golden Flip-flop.
- Starting supply is 6 roaches, plus 2 per second, for a 25-second day, with at most 25 alive at once. That's 56 roaches per day at most, against a target of 100.

**Possible causes**
1. **Same action for too long:** the bedroom is one room with one weapon and no movement, so every day plays the same.
2. **Small steps:** many upgrades are small numeric bumps (+0.06 radius, +1 roach per second), which may not be noticeable from one day to the next.
3. **Too few purchases early:** if day 1 buys only one or two things, the first few days feel similar.
4. **Slower start than the feel test:** I doubled the flip-flop's cooldown from 0.15 to 0.3 seconds in milestone 3, and cut the supply. Felipe loved the original version in milestone 1, so this may have taken some fun out of the first days.
5. **Long stage for what it offers:** the design budgets about 11 days per stage, which may be too many for a stationary stage. It may need to be shorter than later stages.

**Possible directions (none agreed)**
- Give stage 1 fewer days, with a faster, cheaper early tree and larger jumps.
- Start with a faster flip-flop, and let upgrades go beyond it.
- Add upgrades that visibly change play, such as a new attack, area effects, chain splats or roach behavior, instead of more numeric bumps.
- Make supply upgrades more dramatic, so the room visibly fills up.
- Add small daily goals to break up the sameness. Achievements might serve this purpose, and they're already planned.
- Move to the house sooner, since movement is the first big change in play.

**How to test changes**
- Change the values in `data.gd` and `stage.gd`, then run `tests/sim_pace.tscn`. It gives a rough days-to-beat figure per bot, plus a per-day log for one run.
- It barely registers scatter, since bots aim instantly at moving roaches and their misses don't scare anything.
- It can't measure fun, and its bots buy the cheapest item each time. Felipe's playtest is what decides.

## Current tuning values

### `data.gd`

- **Bedroom:** target 100, **15-second day for testing (it was 25)**, 1 silver per kill, pays 2 diamonds. Roach health is 1.0, and the flip-flop deals 1, so a smack still kills in one hit.
- **Flip-flop** (`Data.FLIPFLOP`): radius 0.25 (0.35 until 2026-12-10, Felipe found it far too generous), cooldown 0.3 seconds, damage 1 (throws 1–3), scares roaches up to 1.2 m past its radius (`scare_margin`, fixed so radius upgrades don't scare off more targets).
- **Props:** health and armor are set on each one in `stages/bedroom.tscn`. Bed 4 and 1, nightstand 3 and 0, pillow and lamp 1 and 0.
- **Panic** (constants in `swarm.gd`): 3–4 m/s for about 0.3–0.7 seconds, stronger closer to the impact.

Cost for level `L` (starting at 0) is `round(cost * growth^L)`.

| ID | Name | Max | Cost | Growth | Stat | Amount per level | Requires |
|---|---|---|---|---|---|---|---|
| `license` | Flip-flop License | 1 | 10 | 1.0 | `silver_per_kill` | +0.1 | – |
| `sole` | Thicker Sole | 3 | 35 | 1.6 | `smack_radius` | +0.06 | `license` |
| `wrist` | Quick Wrist | 3 | 55 | 1.7 | `smack_cooldown` | −0.05 | `sole` |
| `golden` | Golden Flip-flop | 1 | 2 diamonds | 1.0 | `smack_radius` | +0.3 | `sole` |
| `bait` | Roach Bait | 4 | 30 | 1.55 | `spawn_rate` | +1.0 | `license` |
| `pheromones` | Pheromones | 3 | 40 | 1.6 | `spawn_cap` | +10 | `bait` |
| `floorboards` | Loose Floorboards | 3 | 40 | 1.6 | `start_count` | +6 | `bait` |
| `tax` | Blood Tax | 4 | 45 | 1.6 | `silver_per_kill` | +0.2 | `license` |
| `calibration` | Machine Calibration | 1 | 220 | 1.0 | `gauge_bonus_scale` | +0.5 | `tax` |
| `school` | Skip School | 2 | 90 | 1.8 | `day_seconds` | +5 | `license` |
| `spray` | Bug Spray | 1 | 25 | 1.0 | `spray_charges` | +1 | `license` |
| `spray_charges` | Bigger Can | 3 | 40 | 1.8 | `spray_charges` | +1 | `spray` |
| `spray_damage` | Nastier Poison | 3 | 50 | 1.7 | `poison_damage` | +1 (per tick) | `spray_charges` |
| `spray_radius` | Wider Nozzle | 3 | 40 | 1.5 | `poison_radius` | +0.25 | `spray_charges` |
| `spray_interval` | Quick Fumes | 3 | 80 | 1.6 | `poison_interval` | −0.5 s | `spray_radius` |
| `spray_seconds` | Lingering Gas | 3 | 45 | 1.6 | `poison_seconds` | +2.5 s | `spray_interval` |

### `stage.gd` exports (the bedroom uses the defaults)

`spawn_rate` 2.0, `spawn_cap` 25, `start_count` 6, `bounds` Rect2(-2.9, -2.9, 5.8, 5.8), `player_can_move` false.

The bedroom sets `blocked` to the chair's rectangle in `stages/bedroom.tscn`. Standing furniture adds its own (`blocked_areas()`).

The history is useful context: the first attempt (start 10, 3 per second, cap 40, much cheaper costs) let bots win in 2–4 days.

## Code map

GDScript only, in the project root. About 2,650 lines including tests and shaders. Gameplay code avoids abstractions on purpose, so extend what's there before adding systems.

| File | Purpose |
|---|---|
| `main.gd`, `main.tscn` | Screen flow: holds the current screen and swaps it |
| `game.gd` | Autoload `Game`: progress, purchases, stats, respec, reset, saving |
| `data.gd` | `const Data = preload(...)`: stages, weapons and their effects, tree, thresholds, silver and armor formulas |
| `day.gd`, `day.tscn` | One day: loads the stage, runs the clock, HUD and gauge, handles input and pause |
| `player.gd` | First-person camera: look, walk, aim, flip-flop swing and charged throw |
| `swarm.gd` | All roaches: spawning, movement, kills, drawing |
| `reticle.gdshader` | The aiming outline |
| `loading.gd`, `loading.tscn` | Loading screen: preloads, builds the day, warms up shaders, see [Loading screen](#loading-screen) |
| `roach_mesh.gd`, `roach.gdshader` | The roach's mesh (from a glTF) and its shader: animated legs, dithered light, fog dimming |
| `flipflop_look.gd`, `flipflop.gdshader` | The flip-flop's mesh and material, with the blood that grows |
| `spraycan_look.gd`, `spraycan.gdshader` | The Bug Spray can in the left hand (also for the future unlock ceremony) |
| `poison_cloud.gdshader`, `poison_flecks.gdshader`, `spray_jet.gdshader` | The Bug Spray's cloud, the specks inside it, and the jet from the nozzle |
| `assets/` | Generated models and Felipe's textures: `roach/`, `flipflop/`, `spraycan/`, `effects/flecks.png` |
| `tools/make_*.py` | Python scripts that generate the models (and placeholder textures with `--texture`, **never run that over real ones**) |
| `raw_assets/` | Felipe's downloads and source files. Has a `.gdignore`, so Godot neither imports nor exports it |
| `ART_STYLE.md` | The art direction, and the texture prompt preamble |
| `effects.gd`, `effects.gdshader` | All particles and splats, in one draw call |
| `stage.gd`, `stages/bedroom.tscn` | Stage geometry and base supply, breaking props and their debris |
| `audio/` | Placeholder music and charge sounds, see [Sound](#sound) |
| `prop.gd` | A breakable thing: health, armor and shape |
| `stages/hole.tscn` | A nest with its hole in the wall. Place under `Nests`, on a wall at floor level, with +Z pointing into the room |
| `machine.gd`, `machine.tscn` | End-of-day screen |
| `tree.gd`, `tree.tscn` | Tech tree screen, with buttons built from `Data.TREE` |
| `tests/` | Rules check, pacing simulation, swarm benchmark |
| `export_presets.cfg` | Web export preset |
| `.claude/launch.json` | Local web server for the app's browser pane |

### Flow

`main.gd` opens the tree if `Game.day > 1`, otherwise a day.

1. **Day:** emits `finished(kills, target, silver)`.
2. **Main:** calls `Game.finish_day(silver, kills, target)`, which banks the silver, advances the day, pays any diamonds, saves and returns diamonds won.
3. **Machine:** set up with those values, and emits `continued`.
4. **Tree:** emits `start_day`.
5. **Main:** captures the mouse and starts a day.

The capture happens in `main.gd` during the button press, because browsers only allow it during a click or key press.

### Upgrades

Stats are looked up by name, with no per-upgrade code. `Game.stat("smack_radius", base)` returns the base plus `amount × level` for every tree node with that stat name. `day.gd` reads all of them once in `_ready`, so upgrades apply from the next day.

To add a numeric upgrade, add a row to `Data.TREE`, with parents listed before children (`check_rules` enforces this). A new stat name also needs reading somewhere, usually in `day.gd`.

### Pausing

`day.gd` checks the mouse mode every frame. When the mouse isn't captured, it sets `view.process_mode` to disabled, which freezes the swarm and player, and stops the clock.

The root `Control` nodes use `mouse_filter = IGNORE`, so a click falls through to `_unhandled_input` to recapture the mouse. Buttons still receive clicks first.

### Flip-flop swing

- Purely visual. `smacked` fires on the click, so kills, scatter and sound are instant, and the flip-flop lands 33 ms later. This was Felipe's idea.
- `_animate_swing` in `player.gd` computes the pose from the time since the click, with no tweens: drop, flat impact, rebound, return, settle (about 0.27 seconds in total). A new swing cuts off the previous one.
- The flip-flop teleports from the hand to above the target, because flying there in a straight line looked like throwing a disc. It's held toe up, ready to slap down, and there's no wind-up, so the click stays responsive.
- Timing is in seconds, not frames, so it looks the same at any refresh rate. The click frame always draws the flip-flop in the air, stretched vertically.
- It only moves and scales the mesh, so a real model can replace the box. It expects the toe along -Z, the pivot in the center, and reads its length from the mesh. Sole bending and strap wobble wait for a real model.

### Attacking surfaces

- `player.aim()` raycasts against the stage and returns a surface: a `Transform3D` with its origin at the hit, Y pointing out of the surface and -Z where the toe points. The swing, dust and stuck copy all use it, so they work on any surface. `smacked` and `thrown` carry it.
- `stage.gd` gives every mesh in the stage except the nests a static trimesh body at load, so a new stage needs no collision setup. The bodies stay active while paused.
- Roaches only live on the floor. A hit above it reaches the circle where its sphere meets the floor (`_floor_reach` in `day.gd`), for kills and fear alike. A hit on the skirting board still kills, and one high on a wall does nothing.

### Reticle

- A sphere of the attack's radius around the aim point (Felipe's idea). Only the solid line where it meets the scene is drawn. A semi-transparent shell was tried, and Felipe found it distracting. It replaced a flat ring that flipped between surfaces at corners.
- A few stray yellow dots can show along the edge of the flip-flop in the hand when the ring is very large.
- `reticle.gdshader` works it out from the depth of what's already drawn, so it wraps around anything opaque, including roaches and particles.
- The line on the floor shows the area where roaches die, also for hits on a wall, since both use the same sphere.

### Breakable props

A prototype that awaits Felipe's verdict: the bed (health 4, armor 1), a pillow on it, a nightstand (health 3) and a lamp on that. Walls, floor, ceiling, door and the player's chair don't break.

- **Armor takes a fixed amount off every hit, down to 0** (`Data.damage_past_armor`). Felipe's design, and meant for armored roaches too. A smack deals 1, so it does nothing to the bed until damage upgrades exist. `day.gd` already reads a `smack_damage` stat, but no upgrade gives it yet. Throws deal 1 to 3 by charge, which doesn't grow with that stat.
- **Anything that takes damage flashes white for about 0.2 s, and hits stopped by armor don't** (Felipe's rule, so players notice when they deal nothing). Armored roaches will need it too. They're drawn in one MultiMesh, so there it would be a color per roach, not the overlay material `prop.gd` uses.
- **A prop is a `RigidBody3D` with `prop.gd`** and its meshes directly under it, placed under the stage's `Props` node. Its solid shape comes from the meshes. With `freeze` on, it stands still and blocks roaches. Otherwise it rests on what's below and falls when that breaks.
- **Only the prop that was struck takes damage,** not everything in the attack radius. Otherwise a throw would destroy what rests on the furniture instead of making it fall.
- When one breaks, `stage.break_prop` cuts its meshes' boxes into uneven pieces, which tumble and shrink away after 2.5–4 seconds. Attacks go through them. Small scraps stay on the floor for the day, as splats. No hand-made broken version is needed while the models are boxes. Real models may want one.
- Roaches walk over the freed floor at once (`swarm.set_blocked`). Flip-flops stuck in it fall too.
- Everything is back each day, because the stage is loaded again. Felipe wants players to be able to destroy it every round.
- Breaking the bed takes about 1.2 ms once, and physics stayed under 0.7 ms per step afterwards (desktop). Not measured on the web.
- Loose props never sleep, so nothing needs waking (marked `ponytail:`). Breaking things pays nothing.

### Charged throw

- Hold right click to charge for up to 1.5 seconds, release to throw. The radius goes linearly from 0.2 m below the smack's to 0.3 m above it (`radius_spread`, so 0.05 to 0.55 m without upgrades), and damage from 1 to 3. All of it is in `Data.FLIPFLOP.throw`. Only props have health so far.
- **The radius is additive on purpose** (Felipe's decision), so it doesn't grow with radius upgrades. He expects upgrades to change the spread later. Kills test a roach's center, so the weakest throw rarely hits anything.
- **Fear always reaches the attack radius + 1.2 m** for this weapon, for smacks and for throws of any charge (Felipe's rule).
- The reticle (see [Reticle](#reticle)) shows the charged radius and strays up to 0.17 m. The throw lands where the reticle is, so charging costs accuracy.
- At full charge, a glint flashes at the toe and a bell rings once (`charged`).
- A full-charge throw leaves a visual copy stuck in the surface it hits for about 4 seconds, always 0.64 m long (`STUCK_LENGTH`) whatever the radius. On walls the heel points back along the throw and slightly up, like a thrown knife, because a pose based only on the wall looked pasted on. On floors and ceilings it leans by view angle, which Felipe likes.
- A fresh flip-flop then comes up into the hand. The stuck copy doesn't affect attacks, and falls if what it's stuck in breaks.
- Unlike the smack, the hit waits for the flip-flop to land (`thrown`), at most 0.2 seconds after release.
- Left clicks are ignored while charging. A full charge is held until release. Pausing drops the charge.
- **Balance to revisit:** at the starting cooldown, about 5 smacks fit in one full charge. They cover about the same area in total, and would deal 5 damage against 3. The throw's area advantage shrinks as radius upgrades grow. Its first purpose is armor: only throws hurt the bed today. Smack damage upgrades will erode that, because throw damage doesn't grow with them. Settle it when those upgrades are designed.

### Weapon effects

- **The weapon decides what a hit and a death look like, and the swarm only reports who died and where.** Felipe wants each weapon to have its own feedback: poison wouldn't cause an explosion of gore, and a large-caliber shot would leave a fine bloody mist.
- A weapon is a dictionary in `data.gd` (`FLIPFLOP` today) with its stats, sounds, `impact` layers (played once where it hits) and `death` layers (played at each position in `swarm.killed_at`). A new weapon is a new dictionary. `day.gd` uses `WEAPON`, fixed to the flip-flop until weapon switching exists.
- If a roach type needs its own death, let it override the weapon's layers. That isn't built.
- Particles are written once into `effects.gd`'s buffer, and the shader works out their flight from their birth values, so live ones cost no CPU time. The instance transform holds that data, not a real transform.
- Each death or impact call is limited to 600 bits (`BITS_PER_PLAY`), shared across the kills, so a full burst lasts up to 42 kills at once.
- `vary` on a layer makes whole explosions differ in strength, bit count, direction and puddle size. One roll per kill is shared by all its layers.
- Colors are used as written, without linear conversion, and particles are unshaded.
- **One death sound per smack, never one per roach.** `death_sounds` has levels for 1, 2, 4 and 8+ kills, each longer and crunchier. They share the same peak before volume, and each level is limited to 2 voices, so loudness stays bounded however many die. A later weapon with many hits per second needs its own limit in the same spirit.
- **Screen shake:** the flip-flop keeps its small camera jolt and gets no shake, because it attacks too often (Felipe agreed). Shake is for heavy, slow weapons and possibly gauge thresholds. When the first heavy weapon arrives, build it as a strength per weapon feeding one capped, fast-fading value that never moves the aim, with a strength slider down to zero.
- Visuals start `DROP_SECONDS` after the click, when the flip-flop lands. Sounds play on the click.

### Sound

- **Files in `audio/`:** `round_music.wav` (during the day), `between_rounds_music.wav` (machine and tree screens, played by `main.gd`), `charging.wav` (loops while a throw charges) and `full_charge.wav` (loops at full charge). To replace one, overwrite the WAV with the same name, which keeps its loop setting (`edit/loop_mode=2` in the `.import` file). For another format, set the stream on its node in `day.tscn` or `main.tscn` and turn on looping when importing.
- The game raises the charging loop's pitch and volume with the charge (`CHARGING_PITCH`, `CHARGING_QUIET_DB` in `day.gd`), so it fits any charge time. **The replacement should be a steady hum, not a recording that already rises.**
- Pausing holds the music and stops the charge sounds. The music restarts each day.
- The Bug Spray's sound is generated the same way (`Data.SPRAY.sound`). The smack, deaths, full-charge bell and breaking furniture are still generated in code at the start of each day (`_make_noise`, `_make_ding`).

### Swarm internals

- `_buffer` is the MultiMesh buffer and also the position store. Each roach takes **20 floats** (`STRIDE`): a Transform3D by rows (12, x at offset 3, y at 7, z at 11), then 4 color floats (offsets 12–15: rgb is the flash tint, a is how much of it) and 4 custom floats (16–19: gait phase, leg movement amount, brightness, warmth). In the Compatibility renderer, color and custom data are half precision, so the phase is wrapped to 0..1.
- `_dx`, `_dz` hold velocity. `_turn_at` holds the time of the next direction change. Death is a swap-remove with the last roach.
- Roaches spawn inside the wall behind their hole, outside `bounds`, and walk in. That works because only moving outwards counts as hitting a wall.
- `_move` tests bounds and each `blocked` rectangle. On a hit, wandering roaches turn back and panicked ones slide along the wall (`_slide`).
- Scatter is a one-time event inside `kill_in_radius`: it sets a new velocity and `_turn_at`, and normal wandering resumes when that time passes. There's no panic flag. `_move` recognizes panic by speed above `SPEED_MAX`, so `PANIC_SPEED_MIN` must stay above it. Pass no scare radius for attacks that shouldn't scare.
- Avoid assigning packed arrays to local variables in hot paths, as copy-on-write could copy the entire array on the next write.
- `custom_aabb` is set on the MultiMesh, so bounds aren't recalculated each frame.
- The buffer is uploaded in full every frame. Capacity doubles as needed.

- **Stimulus priority:** `enum Stimulus {WANDER, ZONE, FEAR}`. Fear ignores zones, inside a zone (when not afraid) a roach moves at half speed in a straight line, and only wandering roaches avoid zones. Zones are `add_zone`, `remove_zone` and `hurt_in_zone`. With 6 clouds the swarm takes about twice as long as without (each roach checks every zone each frame), see [Measured performance](#measured-performance-rtx-4070-machine).
- **Damage specs:** `{"amount", "targets" (TARGET_ENEMY | TARGET_PROP), "pierce"?, "tint"?, "death"?}`, with `Data.hits`, `damage_dealt`, `interrupts`, `DEATH_RANK`. Every victim kind must ask `Data.hits` before taking damage.

Known limits are marked with `ponytail:` comments: `kill_in_radius` scans every roach per attack, and `_move` scans every blocked area per roach.

### Save format

`user://save.json` holds `silver`, `diamonds`, `day`, `stage_index`, `stages_beaten` and `levels` (upgrade ID to level). It's written to a temp file, then renamed. Unknown or missing keys fall back to defaults, so old saves still load. On desktop it's in `%APPDATA%\Godot\app_userdata\Operation CUCARACHA!\`, and on the web it's in the browser's IndexedDB.

### Bug Spray

- **Use:** key `1` (`weapon_1`), `day.gd` `_fire_spray`. It needs a charge (only the tree gives charges: `Bug Spray` node, then `Bigger Can`) and a surface under the crosshair. It drops a poison cloud at the aim point's floor position.
- **Mechanics** (`Data.SPRAY`, all stats are bases and the tree adds to them): radius 0.9, lasts 5 s, 0.35 s delay before it bites, damage 1 per tick, a tick every 2.5 s (`POISON_TICK` 0.5 s is the global clock, clouds pulse every whole number of ticks), ignores armor, never hurts props, green flash. Roaches avoid it, and slow down and go straight inside. The gameplay zone is a circle. The visual is a dome of the same radius.
- **Poison death:** the roach flips onto its back, flails its legs while slowing, lies still, then **settles as a corpse for the rest of the day**, see the next section. Death priority: `DEATH_RANK = {"poison": 1, "smack": 3}`, a smack can finish a poison corpse for looks only (no silver, no kill count).
- **The cloud's look** (`poison_cloud.gdshader`): one closed sphere mesh that only marks pixels. Each pixel walks its view ray through the dome (7 steps) and adds drifting noise, stopped at the scene's depth (depth texture, same recipe as `reticle.gdshader`) so furniture cuts it cleanly and the camera can be inside. Opacity is quantized and dithered like the rest of the game. The color follows opacity: `#2ecc71` thin, a random green between `Data.SPRAY.body_from` and `body_to` for the body, `#1f3a2e` in the dense core. Motion: barely any swirl, strong slow turbulence. `day.gd` gives each cloud its own clock (`flow`) that slows to 25% over its life, and a `lift` that floats the gas up at first and down at the end (`GAS_SLOWEST`, `GAS_DRIFT`).
- **Flecks:** `poison_flecks.gdshader`, one MultiMesh per cloud, 18 camera-facing quads from `assets/effects/flecks.png` (Kenney Particle Pack, CC0), moved entirely in the vertex shader.
- **Spray can in hand:** `player.show_spray()`. The can only exists during the animation (raise, press, lower, about 0.55 s) and a nozzle jet (`spray_jet.gdshader`, 28 particles in one MultiMesh) plays at the nozzle, frozen in place when the press ends. Warm-up: `player.warm_up(true/false)`.
- **Tuning knobs, all uniforms or constants:** `thickness`, `max_alpha`, `turbulence`, `swirl_speed` in `poison_cloud.gdshader`; `GAS_SLOWEST`, `GAS_DRIFT`, `CLOUD_FADE_SECONDS` in `day.gd`; `fog_dim` in `roach.gdshader`; `SPRAY.flecks`, `body_from`, `body_to` in `data.gd`.
- **Cost** (measured 2026-12-20, one machine): everything the cloud, flecks, jet and fog dimming add to rendering is under 1 ms for 6 clouds, independent of roach count. The real cost is swarm CPU, above.

### Roaches: model, look and corpses

- **Model:** `tools/make_roach.py` generates `assets/roach/roach.gltf` (206 faceted triangles, flat ribbon legs, antennae, UV2 for the animation). `Data.ROACH.model` picks `custom` (default), `card` or `body` (two imported variants kept for reference). `roach_mesh.gd` builds the mesh. Atlas: dorsal panel u 0–0.39, ventral 0.39–0.78, swatch strip at u 0.89. The texture is Felipe's, **never run `make_roach.py --texture`**.
- **Shader** (`roach.gdshader`): legs and antennae are animated in the vertex shader (UV2 says what moves), nearest texture sampling, Bayer-dithered light in 3 bands, per-roach size, brightness and warmth. **It writes `ALPHA = 1.0` and the material has `render_priority = 1`, on purpose:** that puts roaches in the see-through pass after the poison cloud (priority 0), so they draw on top of the mist. `blend_mix` alone does not do this. They are still opaque and still hide behind furniture. Inside a cloud they're mixed toward green by `fog_dim`, using cloud positions from `swarm.set_fog` (up to 8).
- **Corpses:** when a poison corpse finishes it is copied into `_corpse_layer`, a second MultiMesh that is only rewritten when a corpse arrives or is removed, and removed from the live swarm. At most `CORPSE_CAP` (1500) are kept, the oldest replaced after that. A smack inside the radius can still finish a settled corpse (`kill_in_radius` scans the layer, swap-removes it, adds it to `killed_at` for the burst). They reset each day because the day is rebuilt.
- **No dust:** the old crumble effect and `Data.CRUMBLE` are gone, and the `crumbled` signal became `settled`.
- **Known caveat:** a flipped roach's antennae point into the floor and mostly vanish. A sideways bend when dead was offered and not asked for.

### The flip-flop's look

- Generated by `tools/make_flipflop.py` (142 tris, 0.14 × 0.06 × 0.344 m, origin at the center, toe at −Z). `player.gd` assumes both. Atlas layout is documented in the script's docstring, and the three PNGs (`flipflop_atlas.png`, `flipflop_blood.png`, `flipflop_dirt_mask.png`) share it. Felipe's textures are in place: **never run `--texture`**.
- `flipflop.gdshader` shows the blood where `dirt_mask` is below the current dirt. `flipflop_look.gd` equalizes the mask's histogram (random tie-break) so dirt 0.5 covers about half whatever the picture. Imported PNGs are compressed, so it decompresses before reading pixels.
- **Dirt follows kills, not swings:** `day.gd` adds the roaches each flip-flop hit kills to `_flipflop_kills`, and `player.dirt = kills / Data.FLIPFLOP.dirt_kills` (**90**), linear, eased at 1.5 per second. It resets each day (Felipe confirmed). Spray kills and props don't count.
- Each day the blood texture and the mask are shifted by a random offset (`splotch_offset`), so the splotches vary. Stuck copies keep their own material.
- Lighting: a wrap (`light_wrap` 0.5) and glow 0.35 keep it readable at steep angles. The spray can uses the same.

### Loading screen

`main.gd` shows `loading.tscn` before each day. It threaded-preloads `Data.PRELOAD` plus the stage's own `preload` list (`Data.STAGES`), builds the day with processing disabled, then `day.warm_up()` draws a cloud, the can and the jet for a few frames so shaders compile before play (this fixed the freeze on the first spray, which Felipe confirmed). **Anything new that is first used mid-day (a shader, a big texture) must be added to `Data.PRELOAD` and drawn once in `warm_up`.**

### Art and assets

- [ART_STYLE.md](ART_STYLE.md) is the direction (dark, rusted, low-res, decaying world) and has the texture prompt preamble. Felipe generates textures with an image tool and I write the prompts. The flip-flop's base texture is no longer pink, he tried pink and it fought with the blood. A color selector is a "later, once more important things are done" item.
- Models are generated by Python scripts (no external modeling tools needed). Texture atlas layouts are fixed so he can repaint them.
- `raw_assets/.gdignore` stops Godot from importing the folder (otherwise it imports and, with `export_filter="all_resources"`, exports everything in it). Source files and zips go there, and only what the game uses is copied into `assets/`.
- Downloads: don't fetch or run things from the internet without Felipe's approval. (I declined to install the suggested "sculta" tool myself.)

## Testing

### Commands

Godot is at `C:\Users\Felipe ERAC\Desktop\Godot 4.8\Godot_v4.8-rc3_win64_console.exe` on Felipe's machine. It isn't on PATH. In Git Bash:

```bash
G="/c/Users/Felipe ERAC/Desktop/Godot 4.8/Godot_v4.8-rc3_win64_console.exe"
P="$(pwd -W)"
"$G" --headless --path "$P" --quit-after 10                        # boot, expect no ERROR lines except the one below
"$G" --headless --path "$P" res://tests/check_rules.tscn           # expect "check_rules: OK", exit 0
"$G" --headless --path "$P" res://tests/sim_pace.tscn              # days-to-beat estimates
"$G" --path "$P" res://tests/bench_swarm.tscn                      # needs a window, opens one
"$G" --path "$P" res://tests/bench_swarm.tscn -- quick             # only the 6-clouds part
"$G" --path "$P" res://tests/shoot_spray.tscn                      # also shoot_roach, shoot_death, shoot_flipflop: window, saves shot_*.png in the project root. Delete the PNGs and their .import files afterwards
"$G" --headless --path "$P" --import --quit                        # reimport. If a glTF's texture UID goes stale, delete .godot/imported/<name>.gltf-* first
"$G" --headless --path "$P" --export-release "Web" build/web/index.html
```

Quitting while music plays prints "2 ObjectDB instances were leaked" and "1 resources still in use at exit". That's only the music file still playing (checked with `--verbose`). Script errors and any other ERROR line are real.

`build/web` must exist, and `build/` is ignored by git. To serve the build:

```powershell
python -m http.server 8060 --directory build/web
```

Or use `preview_start` with the name `web-build`. Python is at `C:\Python311\python.exe`, and the `python3` alias on this machine is a broken Microsoft Store stub.

### What the checks cover

`tests/check_rules.gd` covers:
- Silver and threshold math, including batch splitting.
- Swarm spawning from holes, movement limits, kills, scatter and growth.
- Early clicks, and the choice and peak of the death sounds.
- Attacks on the floor, door, wall, ceiling and bed, and how far wall hits reach along the floor.
- Breakable props: armor, breaking, falling, freed floor, pausing mid-fall and their return the next day.
- Music and charge sounds: looping, rising with the charge, and pausing.
- The charged throw: scaling, full-charge signal, landing, the stuck copy, fear range, cooldown and pausing.
- Effects: dust on misses, full bursts on kills, gore direction and the particle budget.
- The flip-flop swing: instant smack, landing on target, interruption and return to the hand.
- The flow from day to machine to tree to day.
- Tree gating, costs, stats, one-time diamonds, refunds and reset.
- Save round-trips.
- Bug Spray: charges, the cloud's delay and expiry, zone avoidance and slowing, fear versus zones, global ticks, poison death (flip, stop), corpses settling, staying, and being finished by a smack.
- The flip-flop model and dirt: size, centered, an even mask, dirt rising per kill and easing, capped at 1.

It uses its own save file (`user://test_save.json`), so it can't touch real progress. It switches to an empty one before anything else, because real upgrades change the stats being checked. It doesn't cover real input, rendering, audio, web behavior or fun.

### Measured performance (RTX 4070 machine)

| Roaches | Swarm time | Desktop FPS, vsync off |
|---|---|---|
| 100 | 0.06 ms | 1,737 |
| 1,000 | 0.48 ms | 1,008 |
| 5,000 | 2.39 ms | 343 |
| 10,000 | 4.93 ms | 183 |
| 20,000 | 9.74 ms | 97 |
| 50,000 | 25.15 ms | 38 |

**With 6 poison clouds up (2026-12-20):** 100 roaches 1.02 ms per frame (swarm 0.29), 1,000 roaches 3.16 ms (swarm 2.40), 5,000 roaches 13.77 ms (swarm 12.90). The swarm time doubles with 6 zones (every roach checks every zone each frame), while everything else stays near 0.7–0.9 ms. If big swarms matter, skip zones that are far from a roach. Not done. A full corpse layer (1,500) added no measurable time.

A smack scans every roach once: 1.15 ms at 10,000. Each scared roach adds about 0.6 µs, so scaring all 10,000 at once takes 7.1 ms for that one frame (desktop, 2026-12-10).

Effects per smack: 0.06 ms for 1 kill, 0.85 ms for 50, 2.4 ms for 1,000 and 8.3 ms for 10,000, plus a 0.09 ms upload. Live particles add no CPU time.

On the web, 17,408 roaches held 60 FPS at 11.6 ms of swarm time. That was with the temporary stress keys, since removed. Almost all the cost is CPU movement, and rendering barely registers.

Estimated 60 FPS limits on this machine are about 33,000 on desktop and 24,000 on the web. These are extrapolated, and weaker PCs will have lower limits. The working budget is 10,000–15,000 live roaches. A vertex-shader swarm is the upgrade path if we need more.

### Traps that cost time

- **Autoloads and `--script`:** autoloads don't load under `--script`, so anything referencing `Game` fails to compile. That's why tests are scenes with a small `.tscn` wrapper, run as `res://tests/x.tscn`.
- **False passes:** a failed `assert` or script error abandons the function but doesn't stop the run. `check_rules` handles this by counting completed checks, so any new check needs `_completed += 1` as its last line and a bump to `CHECK_COUNT`. Run it through `timeout` in scripts.
- **Mouse motion and SubViewports:** motion events don't reach nodes inside the `SubViewport` while the container's `mouse_filter` is ignore. `day.gd` receives them and calls `player.look()`. Keyboard works anywhere, as it's polled through `Input`.
- **The app's browser pane can't capture the mouse.** It fails with `WrongDocumentError`, so the day stays paused there and real play can't be tested. Use it for load errors and screenshots only. Felipe tests play in Chrome.
- **The pane's FPS is meaningless while hidden** (it showed 1–9 FPS). `tabs_context` reports whether it's hidden, and `mcp__ccd_view__show_pane` shows it.
- **`Engine.get_frames_per_second()`** reads low during the first second, so ignore it in short scripted runs.
- **Scripted visual checks:** make a temporary `tests/_shot.tscn` that drives the real scenes and saves `get_viewport().get_texture().get_image()` to the scratchpad, run it in a window, read the PNGs, and delete the temp files. Set `Game.save_path` to a test file and call `Game.reset()` first, or Felipe's real upgrades change what you see. Turn off the day's `_process`, `_input` and `_unhandled_input`, because his mouse can reach the window.
- **Checks that share a 3D world:** a check that aborts leaves its day behind, and its furniture overlaps the next check's. If several checks fail, fix the first one before looking at the others.
- **`PROJECTION_MATRIX[1][1]` is negative** in spatial shaders in this setup, so use its absolute value when working out pixel sizes.
- **A spatial shader is only in the see-through pass if it writes `ALPHA`** (or uses a non-mix blend mode). `render_mode blend_mix` is the default and changes nothing, and `render_priority` only orders the see-through pass. I once "fixed" this and shipped nothing: compare before and after renders.
- **Depth-texture shaders** (`reticle`, `poison_cloud`) use the Compatibility convention (`ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0`), see `reticle.gdshader`. They are untested on the web build.
- **Imported PNGs used in 3D are VRAM-compressed:** call `decompress()` before reading pixels in code. glTF files that reference a replaced PNG can warn about an invalid UID: delete the glTF's cache in `.godot/imported/` and reimport.
- **Read-only constants:** `Data.ROACH` and friends are `const` dictionaries, so scripts must not mutate them (build what you need locally).
- **Day view is disabled when the mouse isn't captured,** so screenshot scripts call things like `swarm._process(0.0)` and `player._animate_spray()` by hand.
- **`check_rules` has one flaky check:** the lamp falling to the floor in `_check_props` occasionally fails (about 1 run in 8), because it waits a fixed number of physics frames. A rerun passes. It's unrelated to recent work and not fixed.
- **Editing from the shell:** a long Bash heredoc holding a Python script failed with a quoting error, and `\\n` in a heredoc didn't survive as written, which is how `day.gd` got broken at one point. For multi-line patches, use the Edit tool, or write the script to a file with Write and run that.
- **`.tscn` by hand:** written text scenes load fine, and the editor will rewrite and add UIDs when Felipe saves them. `.gd.uid` files are generated, and belong in git.

## Decisions and why

The design decisions are in `DESIGN.md`. These are the implementation and process ones.

| Decision | Why |
|---|---|
| Standard Godot with GDScript, not .NET | Web testing needs it (C# web export isn't available as far as I could find), and the swarm's limit comes from its data layout. Switching later is cheap |
| Compatibility renderer | Required for web, and suits the low-res look. No compute shaders, but vertex-shader swarms work. Revisit for Steam only if needed |
| Godot 4.8 RC3 | Felipe wanted the latest at project start. **Move to stable when it's released** |
| Web only for testing, Steam is the target | Felipe's stated goal. Keyboard and mouse only, gamepad later, no phones or tablets |
| Roaches stored as arrays from day one | The most expensive thing to retrofit |
| Data in GDScript constants, not Resources | Simplest thing that works, fine until it isn't |
| Save at day end only | No mid-day state to handle, and days are short |
| Nest and stat logic kept minimal | The project keeps deliberate shortcuts marked with `ponytail:` comments. List them with a search for that word |
| Bots for pacing | A rough tuning signal, not a measure of fun |

## Open questions and risks

- **Web build not re-verified since the new rendering work.** The cloud, roach and flip-flop shaders, the depth texture and the loading screen haven't been exported or run on the web. Do that before anything else is built on them.
- **Not checked in the live game:** the flip-flop swing, throw and stuck-copy poses with the new, taller model, and the spray can pose. Felipe saw them and said nothing negative, but I only verified with screenshots.
- **Later ideas (not asked for yet):** scale the prop hurt flash by damage dealt, a flip-flop color selector, a global grain or posterize pass, an unlock ceremony with the rotating spray can (`spraycan_look.gd` is ready for it), a sideways antenna bend on dead roaches, a cheaper zone check for big swarms, a `Roachpocalypse` brand label (already on the can texture), carrying a little dirt across days (rejected for now), a nicer lava-free cloud shape if the dome feels too much like ground fog.

- **Scope is the main project risk.** The nine stages cover several genres. The plan relies on two shared controllers (first person for 1–4, vehicle for 5–9). Cut order if needed: stage 7, then merge stage 8 into 9. The arcade stages are the likeliest to resist sharing, since they depend on tuned enemy patterns.
- **Vehicle controller and camera:** untested, and not part of the first playable.
- **Two-tree split is provisional:** revisit once the weapon list exists. If every weapon translates across eras, the split and silver boost go away.
- **Stage 7 (naval) is tentative.** Felipe was open to something else.
- **Metadata in Godot 4.8:** beta 1 notes say text scenes support metadata, while RC2 coverage says packed-scene metadata was removed. Nothing here uses it. Check before relying on it.
- **Touch notes from the 4.8 changelog no longer apply,** as phones aren't a target.
- **Useful 4.8 features not used yet:** `auto_font_size` on labels (handy for huge numbers, GH-116791), theme UI sounds (GH-111455), running-game `CanvasItem` editing (GH-122510), non-allocating physics queries (GH-113970).
- **`gui/common/auto_focus_strategy=1`** is in `project.godot`, and I haven't checked which strategy that value selects. It matters when gamepad or keyboard menus arrive.
- **Big numbers:** silver and kills display as plain integers. A formatter will be needed long before the billions, and the targets may eventually outgrow `int`-based kill logic only at extreme values, so review it when enemy values grow.
- **Before any release to real users:** suggest a Strix pentest (a standing request from Felipe), and ask whether it's been done and whether it's relevant to this project.

## Working with Felipe

- Felipe sets direction and makes product decisions. Offer honest engineering opinions, without flattery.
- Confirm plans before acting. He prefers control of the workflow.
- Suggest a better approach once. If he declines, move on.
- Don't commit, branch or push unless asked, and don't keep mentioning uncommitted work.
- English for this project's code and user-facing text. He sometimes speaks pt-br in conversation.
- He wants convergence, not endless questions. In a design grilling he pushed back when the question count grew, so ask only what changes what gets built, a few at a time.
- He tests by playing and reports back. During game-feel work that's the desktop window, launched from the command line in the background. Web saves and milestones were tested in Chrome. Give him short, specific things to check.
- **Close and relaunch the game whenever you need to, without asking** (his words: "we're doing rapid iteration here, your needs take priority").
- His iteration loop: he gives feedback, you build it, check it, relaunch and tell him what to look at. Clear requests don't need a plan first. Questions like "how big is the scope?" want an opinion before any building.
- Lean performance is a strong requirement. Measure anything that runs often.
- State clearly what you verified and what you couldn't. Real input, audio and feel can only be confirmed by him.
- For art, Felipe generates textures himself with an image generator. Give him a prompt (with the placeholder PNG as the layout reference), and expect him to compare the result with the generated placeholder and sometimes keep the placeholder.
- Tone of the game: dark and absurd, with big fun numbers. "NUMBER GO UP" is the point, and lack of tension is intentional.
