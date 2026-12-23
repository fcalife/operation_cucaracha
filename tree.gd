extends Control
## The tech tree: buy upgrades, respec for free, and start the next day.

signal start_day

const Data = preload("res://data.gd")
const GRID_STEP := Vector2(205.0, 92.0)
const BUTTON_SIZE := Vector2(180.0, 58.0)
const LINK_ON := Color(0.85, 0.2, 0.12)
const LINK_OFF := Color(0.3, 0.28, 0.24)
const DEFAULT_HINT := "Hover over an upgrade to see what it does."

var _buttons: Dictionary = {}
var _reset_armed := false

@onready var graph: Control = $Graph
@onready var balances: Label = $Balances
@onready var hint: Label = $Hint
@onready var start_button: Button = $Buttons/StartDay
@onready var respec_button: Button = $Buttons/Respec
@onready var reset_button: Button = $Buttons/Reset


func _ready() -> void:
	graph.draw.connect(_draw_links)
	start_button.pressed.connect(start_day.emit)
	respec_button.pressed.connect(_on_respec)
	reset_button.pressed.connect(_on_reset)
	for node in Data.TREE:
		var button := Button.new()
		button.size = BUTTON_SIZE
		button.position = _center_of(node) - BUTTON_SIZE / 2.0
		button.add_theme_font_size_override(&"font_size", 13)
		button.add_theme_color_override(&"font_disabled_color", Color(0.68, 0.66, 0.6))
		button.add_theme_stylebox_override(&"normal", _button_style(Color(0.24, 0.17, 0.11), Color(0.85, 0.65, 0.3)))
		button.add_theme_stylebox_override(&"hover", _button_style(Color(0.36, 0.25, 0.13), Color(1.0, 0.8, 0.35)))
		button.add_theme_stylebox_override(&"pressed", _button_style(Color(0.45, 0.14, 0.08), Color(1.0, 0.8, 0.35)))
		button.add_theme_stylebox_override(&"disabled", _button_style(Color(0.13, 0.12, 0.1), Color(0.3, 0.28, 0.24)))
		button.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
		button.pressed.connect(_on_buy.bind(node))
		button.mouse_entered.connect(_show_hint.bind(node))
		button.mouse_exited.connect(hint.set_text.bind(DEFAULT_HINT))
		graph.add_child(button)
		_buttons[node.id] = button
	for amount in [10, 100, 1000]:  # debug: silver grants
		var grant := Button.new()
		grant.text = "+%d silver" % amount
		grant.pressed.connect(_on_grant.bind(amount))
		$Buttons.add_child(grant)
	hint.text = DEFAULT_HINT
	_refresh()
	start_button.grab_focus()


func _on_buy(node: Dictionary) -> void:
	if Game.buy(node):
		_refresh()
		_show_hint(node)


func _on_grant(amount: int) -> void:
	Game.silver += amount
	Game.save_game()
	_refresh()


func _on_respec() -> void:
	Game.respec()
	_refresh()


## Wipes all progress, for testers. The first click only arms it.
func _on_reset() -> void:
	if not _reset_armed:
		_reset_armed = true
		reset_button.text = "Really wipe everything?"
		return
	_reset_armed = false
	reset_button.text = "Reset progress"
	Game.reset()
	_refresh()


func _refresh() -> void:
	balances.text = "Silver: %d    Diamonds: %d" % [floori(Game.silver), Game.diamonds]
	start_button.text = "Start day %d: %s" % [Game.day, Data.STAGES[Game.stage_index].name]
	respec_button.disabled = Game.levels.is_empty()
	for node in Data.TREE:
		var button: Button = _buttons[node.id]
		var level: int = Game.level_of(node)
		var maxed: bool = level >= node.max
		var price := "MAX" if maxed else "%d %s" % [Game.next_cost(node), node.currency]
		button.text = "%s\n%d/%d  |  %s" % [node.name, level, node.max, price]
		button.disabled = not Game.can_buy(node)
		button.modulate = _tint(node, maxed)
	graph.queue_redraw()


func _tint(node: Dictionary, maxed: bool) -> Color:
	if maxed:
		return Color(0.6, 1.0, 0.6)
	if not Game.is_unlocked(node):
		return Color(0.5, 0.5, 0.5)
	if node.currency == "diamonds":
		return Color(0.65, 0.9, 1.0)
	return Color.WHITE


func _show_hint(node: Dictionary) -> void:
	if Game.is_unlocked(node):
		hint.text = "%s: %s" % [node.name, node.desc]
	else:
		hint.text = "%s: locked until you buy the upgrade before it." % node.name


func _draw_links() -> void:
	for node in Data.TREE:
		for required: String in node.requires:
			var parent := _find(required)
			var color := LINK_ON if Game.level_of(parent) > 0 else LINK_OFF
			graph.draw_line(_center_of(parent), _center_of(node), color, 3.0)


func _button_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	return style


func _find(id: String) -> Dictionary:
	for node in Data.TREE:
		if node.id == id:
			return node
	return {}


func _center_of(node: Dictionary) -> Vector2:
	return node.pos * GRID_STEP
