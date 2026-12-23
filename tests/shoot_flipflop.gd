extends Node
## Run in a window: godot --path . res://tests/shoot_flipflop.tscn   (saves shot_flipflop_<dirt>.png at several dirt levels)
func _ready() -> void:
	var day: Control = load("res://day.tscn").instantiate()
	add_child(day)
	await get_tree().process_frame
	day.view.stretch_shrink = 3
	for dirt in [0.0, 0.3, 0.6, 1.0]:
		day.player.dirt = dirt
		day.player._show_dirt(10.0)
		for f in 3:
			await get_tree().process_frame
		var img: Image = day.viewport.get_texture().get_image()
		img.resize(img.get_width() * 3, img.get_height() * 3, Image.INTERPOLATE_NEAREST)
		img.save_png(ProjectSettings.globalize_path("res://") + "shot_flipflop_%.1f.png" % dirt)
	print("SHOT done")
	get_tree().quit()
