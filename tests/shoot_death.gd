extends Node
## Run in a window: godot --path . res://tests/shoot_death.tscn   (saves shot_death_<seconds>.png of a poison death in progress)
func _ready() -> void:
	var Data = load("res://data.gd")
	var day: Control = load("res://day.tscn").instantiate()
	add_child(day)
	await get_tree().process_frame
	var swarm = day.swarm
	swarm.truncate(0)
	swarm.spawn(6)
	for i in swarm.count:
		swarm._buffer[i * swarm.STRIDE + 3] = -0.6 + (i % 3) * 0.3
		swarm._buffer[i * swarm.STRIDE + 11] = -0.3 + (i / 3) * 0.35
		swarm._head(i, randf() * TAU, 0.0)
	swarm._spawn_rate = 0.0
	day.view.stretch_shrink = 3
	day.player.can_move = false
	day.player.global_position = Vector3(-0.45, 0.65, 0.05)
	day.player.rotation = Vector3(-1.2, 0, 0)
	var poison := {"amount": 1.0, "targets": Data.TARGET_ENEMY, "pierce": true, "death": "poison"}
	for i in swarm.count:
		swarm.hurt(i, poison)
	var t := 0.0
	for shot in [0.1, 0.2, 0.45, 1.0, 2.4]:
		while t < shot:
			swarm._move(0.01)
			t += 0.01
		swarm._process(0.0)
		for f in 3:
			await get_tree().process_frame
		var img: Image = day.viewport.get_texture().get_image()
		img.resize(img.get_width() * 3, img.get_height() * 3, Image.INTERPOLATE_NEAREST)
		img.save_png(ProjectSettings.globalize_path("res://") + "shot_death_%.2f.png" % shot)
	print("SHOT done")
	get_tree().quit()
