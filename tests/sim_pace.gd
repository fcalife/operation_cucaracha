extends Node
## Estimates how many days a stage takes, using bots that aim at roaches and buy upgrades.
## Run: godot --headless --path . res://tests/sim_pace.tscn

const Data = preload("res://data.gd")
const TEST_SAVE := "user://test_sim.json"
const STEP := 1.0 / 30.0
const MAX_DAYS := 40
const RUNS := 5
const PROFILES: Array[Dictionary] = [
	{"name": "casual", "swing_gap": 0.45, "miss": 0.25, "samples": 1},
	{"name": "average", "swing_gap": 0.33, "miss": 0.15, "samples": 4},
	{"name": "skilled", "swing_gap": 0.22, "miss": 0.05, "samples": 16},
]


func _ready() -> void:
	Game.save_path = TEST_SAVE
	for profile in PROFILES:
		var days_to_beat: Array[int] = []
		var log_lines := PackedStringArray()
		for run in RUNS:
			var lines := PackedStringArray()
			days_to_beat.append(await _play(profile, lines))
			if run == 0:
				log_lines = lines
		print("%s: days to beat %s" % [profile.name, days_to_beat])
		print("\n".join(log_lines))
	Game.reset()
	DirAccess.remove_absolute(TEST_SAVE)
	get_tree().quit()


func _play(profile: Dictionary, log_lines: PackedStringArray) -> int:
	Game.reset()
	while Game.day <= MAX_DAYS:
		var day: Control = load("res://day.tscn").instantiate()
		day.set_process(false)
		add_child(day)
		var swarm: MultiMeshInstance3D = day.swarm
		swarm.set_process(false)
		var gap: float = maxf(profile.swing_gap, day.player.smack_cooldown)
		var next_swing := 0.0
		var clock := 0.0
		while clock < day.time_left:
			swarm._process(STEP)
			clock += STEP
			if clock >= next_swing and swarm.count > 0:
				next_swing = clock + gap
				if randf() >= profile.miss:
					var target_at := _best_target(swarm, day.player.smack_radius, profile.samples)
					day._on_smacked(Transform3D(Basis.IDENTITY, Vector3(target_at.x, 0.0, target_at.y)))
		var kills: int = day.kills
		var silver: float = day.silver
		var target: int = day._rules.target
		var seconds: float = day.time_left
		remove_child(day)
		day.free()
		var today: int = Game.day
		var won: int = Game.finish_day(silver, kills, target)
		_shop()
		log_lines.append("  day %2d: %3d kills, %4d silver, %2ds day, %2d levels owned" % [today, kills, silver, seconds, _total_levels()])
		if won > 0:
			return today
		await get_tree().process_frame
	return MAX_DAYS + 1


## Tries a few roaches and aims at whichever has the most others in range.
func _best_target(swarm: MultiMeshInstance3D, radius: float, samples: int) -> Vector2:
	var best: Vector2 = swarm.position_of(randi() % swarm.count)
	var best_score := -1
	for sample in samples:
		var candidate: Vector2 = swarm.position_of(randi() % swarm.count)
		var score := 0
		for i in swarm.count:
			if candidate.distance_squared_to(swarm.position_of(i)) <= radius * radius:
				score += 1
		if score > best_score:
			best_score = score
			best = candidate
	return best


## Buys the cheapest thing available until nothing is affordable.
func _shop() -> void:
	while true:
		var choice := {}
		for node in Data.TREE:
			if Game.can_buy(node) and (choice.is_empty() or Game.next_cost(node) < Game.next_cost(choice)):
				choice = node
		if choice.is_empty():
			return
		Game.buy(choice)


func _total_levels() -> int:
	var total := 0
	for id: String in Game.levels:
		total += Game.levels[id]
	return total
