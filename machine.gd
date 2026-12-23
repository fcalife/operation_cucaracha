extends Control
## The ROACH PURIFICATION MACHINE: drains the day's blood, pays out silver and judges the result.

signal continued

const DRAIN_SECONDS := 1.5

var _kills := 0
var _target := 1
var _silver := 0.0
var _diamonds_won := 0
var _drain: Tween

@onready var gauge: ProgressBar = $Center/Box/Gauge
@onready var payout: Label = $Center/Box/Payout
@onready var verdict: Label = $Center/Box/Verdict
@onready var next_button: Button = $Center/Box/NextDay


func setup(kills: int, target: int, silver: float, diamonds_won: int) -> void:
	_kills = kills
	_target = target
	_silver = silver
	_diamonds_won = diamonds_won


func _ready() -> void:
	next_button.pressed.connect(continued.emit)
	verdict.text = ""
	next_button.modulate.a = 0.0
	next_button.disabled = true
	_set_drained(0.0)
	_drain = create_tween()
	_drain.tween_method(_set_drained, 0.0, 1.0, DRAIN_SECONDS)
	_drain.tween_callback(_judge)


func _unhandled_input(event: InputEvent) -> void:
	if _drain.is_valid() and (event is InputEventMouseButton or event is InputEventKey) and event.pressed:
		skip()


func skip() -> void:
	_drain.kill()
	_set_drained(1.0)
	_judge()


func _set_drained(share: float) -> void:
	gauge.value = minf(float(_kills) / _target, 1.0) * 100.0 * (1.0 - share)
	payout.text = "Blood drained: %d\nSilver extracted: %d\nTotal silver: %d" % [
		roundi(_kills * share),
		floori(_silver * share),
		floori(Game.silver - _silver * (1.0 - share)),
	]


func _judge() -> void:
	if _kills >= _target:
		verdict.text = "INFESTATION CLEANSED\nThe machine is pleased."
		if _diamonds_won > 0:
			verdict.text = "INFESTATION CLEANSED\nThe machine awards you %d diamonds.\nThe House awaits (not in this build)." % _diamonds_won
	else:
		verdict.text = "INFESTATION PERSISTS: %d / %d\nThe machine demands more." % [_kills, _target]
	next_button.modulate.a = 1.0
	next_button.disabled = false
	next_button.grab_focus()
