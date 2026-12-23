extends Node
## Run in a window: godot --path . res://tests/shoot_spray.tscn   (saves shot_spray_*.png: the can in hand, then the cloud)
func _ready() -> void:
	var day: Control = load("res://day.tscn").instantiate()
	add_child(day)
	await get_tree().process_frame
	day.view.stretch_shrink = 3
	day.player.can_move = false
	day.player.rotation = Vector3(-0.35, 0, 0)
	day.swarm._spawn_rate = 0.0
	day._spray_charges = 3
	day.player.show_spray()
	var t := 0.0
	for shot in [0.12, 0.3, 0.45]:
		while t < shot:
			day.player._animate_spray(0.01)
			t += 0.01
		for f in 3:
			await get_tree().process_frame
		_save(day, "can_%.2f" % shot)
	day.player.warm_up(false)
	day.player.rotation = Vector3(-0.7, 0, 0)  # at the floor
	day._fire_spray()
	for shot in [0.0, 1.0, 3.0]:
		for f in 3:
			day._update_clouds(0.0 if shot == 0.0 else shot / 3.0)
			await get_tree().process_frame
		_save(day, "cloud_%.1f" % shot)
	day.player.global_position = day._clouds[0].node.position + Vector3(0.0, 1.2, 0.3)
	day.player.rotation = Vector3(-0.3, 0, 0)
	for f in 4:
		await get_tree().process_frame
	_save(day, "cloud_inside")
	print("SHOT done")
	get_tree().quit()


func _save(day: Control, name: String) -> void:
	var img: Image = day.viewport.get_texture().get_image()
	img.resize(img.get_width() * 3, img.get_height() * 3, Image.INTERPOLATE_NEAREST)
	img.save_png(ProjectSettings.globalize_path("res://") + "shot_spray_%s.png" % name)
