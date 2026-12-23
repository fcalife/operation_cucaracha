extends RefCounted
## Game content and rules. All numbers are placeholders until playtesting.

const STAGES: Array[Dictionary] = [
	{
		"name": "Bedroom",
		"scene": "res://stages/bedroom.tscn",
		"target": 100,
		"day_seconds": 15.0,
		"preload": ["res://stages/bedroom.tscn"],  # loaded behind the loading screen, see loading.gd
		"silver_per_kill": 1.0,
		"diamonds": 2,
	},
]

## Impact layers are sized for an attack with this radius, and scale with the real one.
const IMPACT_RADIUS := 0.35

## Each weapon carries its own feedback. "impact" plays once where it hits, "death" on every roach it kills.
## The fields of an effect layer are described in effects.gd.
const FLIPFLOP := {
	"radius": 0.25,
	"cooldown": 0.3,
	"damage": 1.0,
	"dirt_kills": 90,  # kills in a day that leave the flip-flop barely recognizable
	"scare_margin": 1.2,  # how far past the attack radius roaches panic, for smacks and throws of any charge
	"impact_sound": {"seconds": 0.06, "brightness": 0.8, "decay": 3.0, "cracks": 0},
	# One of these plays per smack, whichever has the most kills reached. Never one per roach.
	"death_sounds": [
		{"kills": 1, "volume_db": -6.0, "seconds": 0.09, "brightness": 0.35, "decay": 1.0, "cracks": 0},
		{"kills": 2, "volume_db": -5.0, "seconds": 0.12, "brightness": 0.3, "decay": 1.2, "cracks": 3},
		{"kills": 4, "volume_db": -4.0, "seconds": 0.17, "brightness": 0.22, "decay": 1.4, "cracks": 7},
		{"kills": 8, "volume_db": -2.5, "seconds": 0.24, "brightness": 0.2, "decay": 1.2, "cracks": 14},
	],
	"impact": [
		# Dust
		{"count": 22, "speed": Vector2(1.6, 3.0), "lift": Vector2(0.1, 0.7), "spread": PI, "offset": 0.25, "gravity": 0.0, "drag": 5.0, "life": Vector2(0.25, 0.45), "size": Vector3(0.12, 0.09, 0.12), "spin": 2.0, "color": Color(0.74, 0.64, 0.48)},
	],
	# The charged throw. Ranges go from no charge to full charge, and scale linearly in between.
	"throw": {
		"charge_seconds": 1.5,
		"radius_spread": Vector2(-0.2, 0.3),  # meters added to the smack radius, at no charge and full charge
		"charged_sound": {"seconds": 0.6, "pitch": 1865.0},
		"damage": Vector2(1.0, 3.0),  # only props have health so far
		"impact": [
			# A dust ring, a dust column and chips of floor
			{"count": 26, "speed": Vector2(2.0, 4.0), "lift": Vector2(0.1, 0.9), "spread": PI, "offset": 0.25, "gravity": 0.0, "drag": 5.0, "life": Vector2(0.3, 0.6), "size": Vector3(0.13, 0.1, 0.13), "spin": 2.0, "color": Color(0.74, 0.64, 0.48)},
			{"count": 16, "speed": Vector2(0.2, 1.2), "lift": Vector2(1.5, 5.0), "spread": PI, "offset": 0.05, "gravity": 0.0, "drag": 5.0, "life": Vector2(0.4, 0.8), "size": Vector3(0.14, 0.14, 0.14), "spin": 2.0, "color": Color(0.66, 0.56, 0.41)},
			{"count": 14, "speed": Vector2(0.8, 2.6), "lift": Vector2(1.5, 4.0), "spread": PI, "offset": 0.15, "gravity": 9.8, "drag": 0.0, "life": Vector2(0.8, 1.4), "size": Vector3(0.05, 0.025, 0.04), "spin": 16.0, "color": Color(0.36, 0.28, 0.17)},
		],
	},
	"death": [
		# Blood, guts, shell pieces and legs
		{"count": 8, "speed": Vector2(0.5, 2.2), "lift": Vector2(1.2, 3.2), "spread": 1.0, "vary": 0.4, "offset": 0.03, "gravity": 9.8, "drag": 0.0, "life": Vector2(0.7, 1.2), "size": Vector3(0.055, 0.055, 0.055), "spin": 4.0, "color": Color(0.52, 0.03, 0.03)},
		{"count": 2, "speed": Vector2(0.4, 1.6), "lift": Vector2(1.0, 2.6), "spread": 1.0, "vary": 0.4, "offset": 0.03, "gravity": 9.8, "drag": 0.0, "life": Vector2(1.4, 2.2), "size": Vector3(0.08, 0.05, 0.07), "spin": 8.0, "color": Color(0.6, 0.66, 0.16)},
		{"count": 2, "speed": Vector2(0.6, 2.0), "lift": Vector2(1.5, 3.5), "spread": 1.0, "vary": 0.4, "offset": 0.03, "gravity": 9.8, "drag": 0.0, "life": Vector2(1.4, 2.2), "size": Vector3(0.1, 0.025, 0.08), "spin": 16.0, "color": Color(0.2, 0.09, 0.05)},
		{"count": 2, "speed": Vector2(0.6, 2.4), "lift": Vector2(1.5, 3.5), "spread": 1.0, "vary": 0.4, "offset": 0.03, "gravity": 9.8, "drag": 0.0, "life": Vector2(1.4, 2.2), "size": Vector3(0.025, 0.025, 0.14), "spin": 20.0, "color": Color(0.14, 0.06, 0.03)},
		# Splats: one puddle and a few drops around it
		{"splat": true, "vary": 0.4, "count": 1, "offset": 0.0, "size": Vector3(0.32, 0.004, 0.32), "color": Color(0.36, 0.02, 0.02)},
		{"splat": true, "vary": 0.4, "count": 2, "offset": 0.35, "size": Vector3(0.1, 0.004, 0.1), "color": Color(0.36, 0.02, 0.02)},
	],
}

## What flies off a prop when it's hurt, and when it breaks. Layers without a color take the prop's.
const PROP_HURT: Array[Dictionary] = [
	{"count": 16, "speed": Vector2(0.8, 2.6), "lift": Vector2(1.0, 3.0), "spread": PI, "offset": 0.1, "gravity": 9.8, "drag": 0.0, "life": Vector2(0.8, 1.4), "size": Vector3(0.07, 0.03, 0.05), "spin": 16.0},
]
## Played at every piece it breaks into.
const PROP_BREAK: Array[Dictionary] = [
	{"count": 8, "speed": Vector2(0.8, 3.5), "lift": Vector2(1.5, 4.5), "spread": 1.2, "offset": 0.15, "gravity": 9.8, "drag": 0.0, "life": Vector2(0.9, 1.6), "size": Vector3(0.09, 0.03, 0.06), "spin": 16.0},
	{"count": 4, "speed": Vector2(0.5, 2.0), "lift": Vector2(0.3, 2.0), "spread": PI, "offset": 0.15, "gravity": 0.0, "drag": 4.0, "life": Vector2(0.4, 0.9), "size": Vector3(0.2, 0.16, 0.2), "spin": 2.0, "color": Color(0.74, 0.64, 0.48)},
	# Scraps that stay on the floor for the day
	{"splat": true, "count": 3, "offset": 0.5, "size": Vector3(0.09, 0.004, 0.05)},
]
const PROP_SOUND := {"seconds": 0.5, "brightness": 0.25, "decay": 2.0, "cracks": 22}

## What the swarm is made of. Armor works like furniture armor, see damage_dealt.
const ROACH := {
	"health": 1.0,
	"armor": 0.0,
	# Which of the imported model's meshes the swarm draws, see roach_mesh.gd. "scale" sizes the model.
	"model": "custom",
	"models": {
		"custom": {"file": "res://assets/roach/roach.gltf", "node": "roach", "scale": 1.0, "turn": false},  # tools/make_roach.py
		"card": {"file": "res://assets/roach/cockroach.gltf", "node": "single_triangle", "scale": 0.4},  # one textured triangle
		"body": {"file": "res://assets/roach/cockroach.gltf", "node": "high_poly", "scale": 0.35},  # 16 triangles
	},
}

## Loaded behind the loading screen before every day, on top of the stage's own "preload" list.
const PRELOAD: Array[String] = ["res://poison_cloud.gdshader", "res://poison_flecks.gdshader", "res://spray_jet.gdshader", "res://assets/effects/flecks.png", "res://spraycan.gdshader", "res://assets/spraycan/spraycan.gltf", "res://assets/spraycan/spraycan_atlas.png", "res://roach.gdshader", "res://assets/roach/roach.gltf", "res://flipflop.gdshader", "res://assets/flipflop/flipflop.gltf", "res://assets/flipflop/flipflop_atlas.png", "res://assets/flipflop/flipflop_blood.png", "res://assets/flipflop/flipflop_dirt_mask.png"]

## Death animations by priority. One that's still playing is replaced by a death of a higher rank only.
## Poison is a slow flop, a flip-flop is a burst of gore. Ranks leave room for a gun between them.
const DEATH_RANK := {"poison": 1, "smack": 3}

## Damage is a spec: {"amount", "targets", "pierce"?}. "targets" is a mix of the TARGET_ flags, and every
## victim kind (swarm, props, future enemies) must ask hits() before taking any. "pierce" skips armor.
## A spec may also carry "tint" (flash color) and "death" (how a kill looks), which swarm.gd reads.
const TARGET_ENEMY := 1
const TARGET_PROP := 2
const POISON_TICK := 0.5  # seconds between global poison checks. Clouds pulse every whole number of ticks.

## The Bug Spray. Stats below are bases, and the tree adds to them. Charges come only from the tree.
const SPRAY := {
	"damage": 1.0,  # per tick
	"interval": 2.5,  # seconds between ticks
	"radius": 0.9,
	"seconds": 5.0,
	"delay": 0.35,  # from firing to the cloud biting, enough for it to puff out
	"flecks": 18,  # specks drifting up through each cloud
	"color": Color(0.45, 0.85, 0.2),  # the puffs from the nozzle
	"body_from": Color("8be02c"),  # the cloud's main green is somewhere between these, new each time
	"body_to": Color("6adf56"),  # halfway to #4ade80, which was too far from #8be02c
	"flash": Color(0.25, 1.0, 0.2),
	"sound": {"seconds": 0.5, "brightness": 0.9, "decay": 1.2, "cracks": 0, "volume_db": -10.0},
}

## The tech tree. "pos" is a grid position around the central node. Effects add per level to a stat.
const TREE: Array[Dictionary] = [
	{"id": "license", "name": "Flip-flop License", "desc": "Legally armed. Roaches pay a little more.", "pos": Vector2(0, 0), "requires": [], "max": 1, "cost": 10.0, "growth": 1.0, "currency": "silver", "stat": "silver_per_kill", "amount": 0.1},
	{"id": "sole", "name": "Thicker Sole", "desc": "A wider smack.", "pos": Vector2(-1, 0), "requires": ["license"], "max": 3, "cost": 35.0, "growth": 1.6, "currency": "silver", "stat": "smack_radius", "amount": 0.06},
	{"id": "wrist", "name": "Quick Wrist", "desc": "Smack more often.", "pos": Vector2(-2, -1), "requires": ["sole"], "max": 3, "cost": 55.0, "growth": 1.7, "currency": "silver", "stat": "smack_cooldown", "amount": -0.05},
	{"id": "golden", "name": "Golden Flip-flop", "desc": "An obscene amount of smack. Costs diamonds.", "pos": Vector2(-2, 1), "requires": ["sole"], "max": 1, "cost": 2.0, "growth": 1.0, "currency": "diamonds", "stat": "smack_radius", "amount": 0.3},
	{"id": "bait", "name": "Roach Bait", "desc": "More roaches arrive every second.", "pos": Vector2(1, 0), "requires": ["license"], "max": 4, "cost": 30.0, "growth": 1.55, "currency": "silver", "stat": "spawn_rate", "amount": 1.0},
	{"id": "pheromones", "name": "Pheromones", "desc": "More roaches can be in the room at once.", "pos": Vector2(2, -1), "requires": ["bait"], "max": 3, "cost": 40.0, "growth": 1.6, "currency": "silver", "stat": "spawn_cap", "amount": 10.0},
	{"id": "floorboards", "name": "Loose Floorboards", "desc": "More roaches are already here when the day starts.", "pos": Vector2(2, 1), "requires": ["bait"], "max": 3, "cost": 40.0, "growth": 1.6, "currency": "silver", "stat": "start_count", "amount": 6.0},
	{"id": "tax", "name": "Blood Tax", "desc": "More silver per kill.", "pos": Vector2(0, -1), "requires": ["license"], "max": 4, "cost": 45.0, "growth": 1.6, "currency": "silver", "stat": "silver_per_kill", "amount": 0.2},
	{"id": "calibration", "name": "Machine Calibration", "desc": "Gauge bonuses pay half again as much.", "pos": Vector2(0, -2), "requires": ["tax"], "max": 1, "cost": 220.0, "growth": 1.0, "currency": "silver", "stat": "gauge_bonus_scale", "amount": 0.5},
	{"id": "spray", "name": "Bug Spray", "desc": "Key 1 drops a poison cloud where you aim. One use per day.", "pos": Vector2(-1, 1), "requires": ["license"], "max": 1, "cost": 25.0, "growth": 1.0, "currency": "silver", "stat": "spray_charges", "amount": 1.0},
	{"id": "spray_charges", "name": "Bigger Can", "desc": "One more Bug Spray use per day.", "pos": Vector2(-1, 2), "requires": ["spray"], "max": 3, "cost": 40.0, "growth": 1.8, "currency": "silver", "stat": "spray_charges", "amount": 1.0},
	{"id": "spray_damage", "name": "Nastier Poison", "desc": "Poison hurts more each tick. Ignores armor.", "pos": Vector2(-2, 2), "requires": ["spray_charges"], "max": 3, "cost": 50.0, "growth": 1.7, "currency": "silver", "stat": "poison_damage", "amount": 1.0},
	{"id": "spray_radius", "name": "Wider Nozzle", "desc": "A bigger poison cloud.", "pos": Vector2(0, 2), "requires": ["spray_charges"], "max": 3, "cost": 40.0, "growth": 1.5, "currency": "silver", "stat": "poison_radius", "amount": 0.25},
	{"id": "spray_interval", "name": "Quick Fumes", "desc": "Poison ticks half a second sooner.", "pos": Vector2(1, 2), "requires": ["spray_radius"], "max": 3, "cost": 80.0, "growth": 1.6, "currency": "silver", "stat": "poison_interval", "amount": -0.5},
	{"id": "spray_seconds", "name": "Lingering Gas", "desc": "The cloud lasts 2.5 seconds longer.", "pos": Vector2(2, 2), "requires": ["spray_interval"], "max": 3, "cost": 45.0, "growth": 1.6, "currency": "silver", "stat": "poison_seconds", "amount": 2.5},
	{"id": "school", "name": "Skip School", "desc": "The day lasts 5 seconds longer.", "pos": Vector2(0, 1), "requires": ["license"], "max": 2, "cost": 90.0, "growth": 1.8, "currency": "silver", "stat": "day_seconds", "amount": 5.0},
]

## Gauge thresholds as a share of the stage target. Each bonus applies to kills after reaching it.
const THRESHOLDS: Array[Dictionary] = [
	{"at": 0.25, "name": "BRUTAL", "bonus": 0.1},
	{"at": 0.5, "name": "ANNIHILATION", "bonus": 0.2},
	{"at": 0.75, "name": "CARNAGE", "bonus": 0.3},
	{"at": 1.0, "name": "EXTERMINATION", "bonus": 0.5},
]


## Armor takes a fixed amount off every hit, down to nothing.
static func damage_past_armor(damage: float, armor: float) -> float:
	return maxf(damage - armor, 0.0)


## True if a damage spec can hurt this kind of target.
static func hits(spec: Dictionary, kind: int) -> bool:
	return spec.targets & kind != 0


## What a victim with this armor actually takes from a spec.
static func damage_dealt(spec: Dictionary, armor: float) -> float:
	return damage_past_armor(spec.amount, 0.0 if spec.get("pierce", false) else armor)


## True if a new death of this kind replaces a death animation of the given rank (0 for none yet).
static func interrupts(kind: String, current_rank: int) -> bool:
	return DEATH_RANK[kind] > current_rank


## Index of the highest threshold reached, or -1 if none.
static func tier_at(kills: int, target: int) -> int:
	var tier := -1
	for i in THRESHOLDS.size():
		if kills >= THRESHOLDS[i].at * target:
			tier = i
	return tier


## Silver for a batch of kills, splitting the batch wherever it crosses a threshold.
static func silver_for(kills_before: int, killed: int, target: int, per_kill: float, bonus_scale := 1.0) -> float:
	var from := float(kills_before)
	var to := float(kills_before + killed)
	var total := 0.0
	var bonus := 0.0
	for threshold in THRESHOLDS:
		var edge: float = threshold.at * target
		if from < edge:
			var part := minf(to, edge) - from
			total += part * (1.0 + bonus)
			from += part
		bonus = threshold.bonus * bonus_scale
	total += maxf(to - from, 0.0) * (1.0 + bonus)
	return total * per_kill
