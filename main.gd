extends Control
## Moves between the game's screens: day, machine, tech tree, then the next day.

const DAY_SCENE: PackedScene = preload("res://day.tscn")
const MACHINE_SCENE: PackedScene = preload("res://machine.tscn")
const TREE_SCENE: PackedScene = preload("res://tree.tscn")
const LOADING_SCENE: PackedScene = preload("res://loading.tscn")
const Data = preload("res://data.gd")

var screen: Control

@onready var music: AudioStreamPlayer = $Music  # between rounds, the day has its own


func _ready() -> void:
	if Game.day > 1:
		_show_tree()
	else:
		_start_day()


## Shows the loading screen, which builds the day behind itself. The day is the screen once it's ready.
func _start_day() -> void:
	music.stop()
	var loading: Control = LOADING_SCENE.instantiate()
	loading.done.connect(_on_loaded)
	_show_screen(loading)
	loading.run(Data.STAGES[Game.stage_index], _make_day)


## The day stays frozen under the loading screen, so its clock doesn't run while loading.
func _make_day() -> Control:
	var day: Control = DAY_SCENE.instantiate()
	day.finished.connect(_on_day_finished)
	day.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(day)
	move_child(day, 0)
	return day


func _on_loaded(day: Control) -> void:
	day.process_mode = Node.PROCESS_MODE_INHERIT
	_show_screen(day)


func _on_day_finished(kills: int, target: int, silver: float) -> void:
	var diamonds_won: int = Game.finish_day(silver, kills, target)
	var machine: Control = MACHINE_SCENE.instantiate()
	machine.setup(kills, target, silver, diamonds_won)
	machine.continued.connect(_show_tree)
	music.play()
	_show_screen(machine)


func _show_tree() -> void:
	var tree: Control = TREE_SCENE.instantiate()
	tree.start_day.connect(_on_start_day)
	if not music.playing:
		music.play()
	_show_screen(tree)


func _on_start_day() -> void:
	# Captured here because browsers only allow it during a click or key press.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_start_day()


func _show_screen(next: Control) -> void:
	if screen != null:
		screen.queue_free()
	screen = next
	if next.get_parent() == null:
		add_child(next)
