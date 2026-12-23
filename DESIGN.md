# Operation: Cucaracha: Design

An incremental game about killing roaches. It starts with a few in your bedroom and ends with the destruction of the roach starfleet and planet Cucarachia.

All numbers are placeholders until playtesting.

## Pillars

- **Number go up.** The fun comes from absurd power growth and short, repeatable days. Lack of tension is intentional.
- **You can't lose or get stuck.** A bad day just means fewer kills. There's no game over and no softlock.
- **Mastery helps, but isn't required.** Learning a stage (spawns, geometry, kill order, trap placement) beats it 30–50% sooner. Speedrunning isn't a focus.
- **Dark and absurd tone.** For example, a purification machine that clearly purifies nothing, or a giant flip-flop on a van.

## Product

- **Length:** finite, 2–3 hours (4–5 for slower players), about 100 days in total.
- **Platform:** sold on Steam for keyboard and mouse. Web builds are only for early testing. Gamepad comes later. Phones and tablets aren't planned.
- **Time:** a "day" is an in-game session. No offline earnings or waiting timers.
- **Post-game:** a prestige layer may come after the campaign. It isn't designed yet.
- **Tech:** Godot 4.8, standard build, GDScript, Compatibility renderer.
- **Visuals:** grungy, intentionally low-res 3D built from free or paid asset packs. The direction is in [ART_STYLE.md](ART_STYLE.md).

## Core loop

1. **Setup:** adjust the saved trap layout or loadout, or just press start.
2. **Day:** kill roaches against the clock.
3. **Judgment:** the day's blood drains into the ROACH PURIFICATION MACHINE, which pays out coins and declares whether the infestation is cleansed. This sequence is short and skippable.
4. **Upgrade:** spend in the tech tree, then start the next day.

Day rules:

- Days start at 20–30 seconds and grow to about 2 minutes, through about two +5s upgrades per stage.
- The player can end a day early.
- Reaching the target shows a notification, and the day continues until the timer ends.
- Beating a stage moves the next day to the next stage. Beaten stages can be replayed, but never need to be unless an achievement requires it.

## Stages

Each stage has about 11 days of play. A stage's kill target should be out of reach at first, or only possible for hardcore players, and get easier through upgrades. Targets are tuned to pacing, not fixed at 10x (for example, 100 for the bedroom and 1,000 for the house).

| # | Stage | Player | Camera | Genre feel |
|---|---|---|---|---|
| 1 | Bedroom: a few annoying roaches | Standing on a chair mid-room, stationary | First person | Clicker |
| 2 | House | On foot | First person | Simple FPS |
| 3 | Neighborhood: neighbors flee and scream | On foot | First person | Simple FPS |
| 4 | Extermination company: clean a set of close-by houses | On foot | First person | Simple FPS |
| 5 | Extermination company: a swarm rampages through the city | Battle van | High angle | Driving combat |
| 6 | Government agents: swarms converge on a central point, with no tower placement | Van or tank | High angle | Driving combat |
| 7 | Naval battle against invading swarms (tentative) | Battleship | High angle | Ship combat |
| 8 | Roach moon base | Rocket | Arcade | Fixed-axis shooter |
| 9 | Roach starfleet, with planet Cucarachia as the final target | Spaceship | Arcade | Arcade space shooter |

## Controls

These stay the same across all stages, and their results vary by stage. Stage 1 has no movement.

| Input | Action |
|---|---|
| WASD | Move |
| Mouse | Aim |
| Left click | Fire the current weapon |
| Right click | Special fire, if any |
| 1, 2, 3, 4… | Select a weapon or use a special weapon |
| E | Special action, where relevant |

Use Godot input actions from the start, so gamepad support can come later.

**Camera:** the first-person stages show only the equipped weapon or tool. From stage 5, a fixed high-angle camera aims at a point on the play plane, and pulls further back as the scale grows. Trap setup uses its own overhead view.

## Combat

- **Player weapons:** the player's own attacks, and the main activity from the start.
- **Traps:** have limited uses per day and stay active where placed. They're placed only before the day, with no placement during it. Layouts are saved per stage. Loadout setup replaces map placement where the map moves.
- **Assistants:** hired helpers that wander and kill with their own weapons, about 1–5 by the time the player runs a company.
- **Enemy value:** visible units are worth more kills as stages grow, and look the part: a roach, then a humanoid mass of roaches, then an attack ship.
- **Spawners:** each stage has fixed, hand-placed nests that unlock in order. Wave timing varies slightly, and layouts stay learnable.
- **Armor:** takes a fixed amount off all damage an enemy or object receives, down to 0 but never below. Upgrading a weapon past it makes the growth obvious: the basic smack does nothing to the bed at first, and later it does. Enemies and objects flash briefly when they take damage, so a hit without a flash means the armor stopped it.
- **Breakable environment:** furniture and objects can be destroyed, and what rests on them falls. Everything is back the next day, so it can be destroyed every round.
- **Getting hit:** stuns or slows the player, with no health bar.
- **Priority enemies:** create problems such as laying eggs, armor or jamming traps. The cost is always fewer kills, never lost progress.

Traps and assistants change form with the stage. For example:

| Era | Main weapon | Traps | Assistants |
|---|---|---|---|
| On foot | Flip-flop, spray | Floor traps | Hired exterminators |
| Ground vehicles | Mounted guns, flamethrower | Roadblocks, turrets | Gunners, allied units |
| Ships | Main cannon | Mines, mine-laying ships at the screen edges | Automatic secondary guns |

## Economy

- **Silver:** earned in stages 1–4 and spent on the on-foot tree. Beating stage 4 grants a large silver boost (around 100x), so the tree can be finished in 1–2 days.
- **Gold:** earned in stages 5–9 and spent on the vehicle tree.
- **Diamonds:** shared across the whole game, from beating stages and from achievements. They pay for major unlocks such as new weapons. "Diamonds" is a working name.
- **Spawn upgrades:** bait, pheromones and extra nests are global and required for progression. They also raise coin income.

### Extermination gauge

The gauge replaces combos, and has these rules:

- It fills with blood from all kills, from any source, toward the stage target.
- It doesn't drain during a day.
- Thresholds set relative to the stage target (BRUTAL, ANNIHILATION, CARNAGE and so on) raise the coins earned on later kills.
- Enemy value should more than cover the lost bonus when a new stage starts with an empty gauge.

If we miss rewards for kill peaks, we can add kills-per-second callouts as visual flair, with no effect on the economy.

### Achievements

Achievements are the way to earn diamonds when stuck, and they ask for a specific goal, not mindless repeat days. They come in three tiers:

1. Almost effortless, earned through normal play.
2. Possible early with directed play, such as killing only with traps for a whole day.
3. Possible only late, with extreme upgrades.

Easy diamonds should be plentiful enough that a player is rarely blocked significantly by a shortage.

## Tech tree

- **Shape:** starts from one central point and branches out.
- **Contents:** coin gain, weapons, day length, spawn upgrades, gauge bonuses and more.
- **Two sections (provisional):** a silver on-foot tree, and a gold vehicle tree sprouting from it through a node such as "battle van". Revisit this once the weapon list exists. If every weapon translates across eras, the split and the silver boost both become unnecessary.
- **Era gate:** entering the vehicle tree requires beating stage 4 and buying all silver nodes plus any required diamond nodes. Optional diamond nodes can be skipped.
- **Capstones:** the last silver nodes are priced beyond normal income, so coins keep a purpose until the boost. A "Buy all remaining" button removes the clicking.
- **Carry-over:** non-weapon upgrades (day length, speed) keep working across eras. Weapons that don't translate stay in the old tree, and absurd translations (like the van's flip-flop) can be new vehicle nodes.
- **New era power:** vehicle weapons immediately outperform fully upgraded on-foot ones.
- **Respec:** free, with a full refund, at any time outside a day, back to the last gate.

## Scope

This is the main project risk: the stages cover several classic genres. To keep that manageable, they should be variations of a few shared systems, not separate games:

- **First-person controller:** stages 2–4, with stage 1 as the same controller with movement locked.
- **Vehicle controller:** stages 5–7 use one controller with different speed and handling per vehicle. Stages 8–9 use the same one, constrained to arcade movement with a scrolling or fixed view.
- **Shared by all stages:** day flow, gauge, machine, tree, enemies, spawners and weapons.

If we need to cut, stage 7 goes first, since it's already tentative. Then stage 8 could merge into stage 9. The ship weapons would move with it, so the vehicle tree stays intact.

## First playable

Stages 1–2 as a web build, using placeholder or asset-pack art. It answers one question: is the loop of a short day, the machine, upgrades and another day fun enough to keep repeating?

**In:** stationary and walking first person, a basic weapon set, traps with saved layouts and an overhead setup view, spawn upgrades, the gauge, the machine, a small silver tree, a few achievements and diamonds, and the stage 1→2 transition.

**Out:** assistants, vehicles, the gold tree and final art.

**Next risk after that:** the vehicle camera and controller, which the first build doesn't test. Run a small separate test soon after.

## Future idea: the opening

Felipe's idea, noted on 2026-12-10. Not scheduled, and not part of the first playable.

1. **Main menu:** a scene of the player's character sitting in their bedroom chair, calmly watching TV or scrolling through their phone.
2. **The scare:** on "Start game" or "New game", a roach visibly comes out of one of the holes in the wall and startles the character, who instinctively smashes it with their foot. This could be a short playable moment instead: a single foot attack on a stationary roach that looks up at them curiously. They don't have the flip-flop yet.
3. **The voice:** they hear the machine inside their head: "Beautiful. Elegant. Sublime. You have potential, chosen one. Here, receive my blessing."
4. **The first coin:** they receive their first silver coin. The upgrade tree opens showing a single node, which costs 1 silver.
5. **LA CHANCLA:** buying it unlocks the flip-flop, with a weapon reveal.
6. **Stage 1 starts for real.**

**Weapon reveal:** probably plays the first time any new weapon is unlocked. The weapon's name appears at the top of the screen, its low-res model spins below, a golden backlight fills the scene, and a dramatic reward stinger plays.

To settle when this is built (Claude's notes):

- **Respec:** refunding everything must not refund LA CHANCLA, or the player would have no weapon.
- **First node:** the tree starts with "Flip-flop License" (10 silver, a little more silver per kill). LA CHANCLA could replace it as the central node.

## Parked until there's something playable

- Weapon roster, and whether weapons translate across eras
- Tree layout and node count
- Achievement list
- Final names, including "diamonds"
- Balance numbers
- Silver boost victory lap (a nice-to-have: one day of absurd numbers)
- Gamepad support
- Prestige

## Build status

Tuning values are in `data.gd` (tree, targets, thresholds) and `stage.gd` (roach supply).

| Milestone | Contents | Status |
|---|---|---|
| 0 | Input actions, low-res 3D display, web export | Done |
| 1 | Bedroom, first-person view, flip-flop, roach swarm | Done |
| 2 | Day timer, gauge, machine, silver, saving | Done |
| 3 | Small tree, respec, diamonds, beating a stage | Done, fun check passed, early upgrades feel repetitive |
| – | Rework early upgrades | Next, see `HANDOFF.md` |
| 4 | House stage, WASD, collision, second weapon | |
| 5 | Traps, overhead setup view, saved layouts | |
| 6 | Achievements, a first tuning pass, shareable web build | |

Beating the bedroom already pays diamonds, and `Game.finish_day` moves on to the next stage once one exists in `Data.STAGES`.

### Commands

Run these from the project folder, with `godot` as the 4.8 console executable:

- Boot check: `godot --headless --path . --quit-after 10`
- Rules check: `godot --headless --path . res://tests/check_rules.tscn`
- Pacing simulation: `godot --headless --path . res://tests/sim_pace.tscn`
- Swarm benchmark, in a window: `godot --path . res://tests/bench_swarm.tscn`
- Web export: `godot --headless --path . --export-release "Web" build/web/index.html`
