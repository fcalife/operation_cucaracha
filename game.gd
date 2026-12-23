extends Node
## Global progress (autoload "Game"). Saved at the end of each day and after each tree change,
## so quitting mid-day discards that day.

const Data = preload("res://data.gd")

var save_path := "user://save.json"
var silver := 0.0
var diamonds := 0
var day := 1
var stage_index := 0
var stages_beaten := 0
var levels: Dictionary = {}


func _ready() -> void:
	load_game()


## Banks a finished day. Returns the diamonds won, which only the first win on a stage pays.
func finish_day(earned_silver: float, kills: int, target: int) -> int:
	silver += earned_silver
	day += 1
	var diamonds_won := 0
	if kills >= target and stage_index == stages_beaten:
		diamonds_won = Data.STAGES[stage_index].diamonds
		diamonds += diamonds_won
		stages_beaten += 1
		stage_index = mini(stage_index + 1, Data.STAGES.size() - 1)
	save_game()
	return diamonds_won


func level_of(node: Dictionary) -> int:
	return levels.get(node.id, 0)


## A stat's base value plus every purchased upgrade to it.
func stat(stat_name: String, base: float) -> float:
	var value := base
	for node in Data.TREE:
		if node.stat == stat_name:
			value += node.amount * level_of(node)
	return value


func cost_of(node: Dictionary, level: int) -> float:
	return roundf(node.cost * pow(node.growth, level))


func next_cost(node: Dictionary) -> float:
	return cost_of(node, level_of(node))


func is_unlocked(node: Dictionary) -> bool:
	for required: String in node.requires:
		if levels.get(required, 0) == 0:
			return false
	return true


func balance_of(node: Dictionary) -> float:
	return silver if node.currency == "silver" else float(diamonds)


func can_buy(node: Dictionary) -> bool:
	return is_unlocked(node) and level_of(node) < node.max and balance_of(node) >= next_cost(node)


func buy(node: Dictionary) -> bool:
	if not can_buy(node):
		return false
	_add_balance(node, -next_cost(node))
	levels[node.id] = level_of(node) + 1
	save_game()
	return true


## Refunds every purchase in full.
func respec() -> void:
	for node in Data.TREE:
		for level in level_of(node):
			_add_balance(node, cost_of(node, level))
	levels.clear()
	save_game()


func reset() -> void:
	silver = 0.0
	diamonds = 0
	day = 1
	stage_index = 0
	stages_beaten = 0
	levels.clear()
	save_game()


func save_game() -> void:
	# Write to a temp file, then swap, so a crash mid-write can't corrupt the save.
	var tmp := save_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Save failed: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify({
		"silver": silver,
		"diamonds": diamonds,
		"day": day,
		"stage_index": stage_index,
		"stages_beaten": stages_beaten,
		"levels": levels,
	}))
	f.close()
	var error := DirAccess.rename_absolute(tmp, save_path)
	if error != OK:
		push_error("Save failed: %s" % error_string(error))


func load_game() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if data is Dictionary:
		silver = float(data.get("silver", 0.0))
		diamonds = int(data.get("diamonds", 0))
		day = int(data.get("day", 1))
		stage_index = int(data.get("stage_index", 0))
		stages_beaten = int(data.get("stages_beaten", 0))
		levels.clear()
		var saved_levels: Dictionary = data.get("levels", {})
		for id: String in saved_levels:
			levels[id] = int(saved_levels[id])


func _add_balance(node: Dictionary, amount: float) -> void:
	if node.currency == "silver":
		silver += amount
	else:
		diamonds += int(amount)
