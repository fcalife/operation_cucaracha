extends Node
## Run in a window: godot --path . res://tests/shoot_roach.tscn -- card|body  (saves a screenshot of the swarm)
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var Data = load("res://data.gd")
	var model: String = args[0] if args.size() > 0 else "card"
	var day: Control = load("res://day.tscn").instantiate()
	add_child(day)
	await get_tree().process_frame
	var swarm = day.swarm
	swarm.multimesh.mesh = load("res://roach_mesh.gd").build(Data.ROACH.models[model], swarm.BODY_HEIGHT)
	swarm.truncate(0)
	swarm.spawn(40)
	for i in swarm.count:
		swarm._buffer[i * swarm.STRIDE + 3] = -1.0 + (i % 8) * 0.28
		swarm._buffer[i * swarm.STRIDE + 11] = -1.2 + (i / 8) * 0.4
		swarm._head(i, randf() * TAU, 0.0)
	swarm._spawn_rate = 0.0
	swarm._process(0.0)  # the day is paused without a captured mouse, so upload by hand
	day.view.stretch_shrink = 3
	day.player.can_move = false
	day.player.global_position = Vector3(-0.3, 1.3, 0.6)
	day.player.rotation = Vector3(-1.1, 0, 0)
	for f in 10:
		await get_tree().process_frame
	var path := ProjectSettings.globalize_path("res://") + "shot_%s.png" % model
	day.viewport.get_texture().get_image().save_png(path)
	print("SHOT ", path)
	get_tree().quit()
