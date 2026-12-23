extends Node
## Run in a window with: godot --path . res://tests/bench_swarm.tscn

const Data = preload("res://data.gd")
const COUNTS: Array[int] = [100, 1000, 5000, 10000, 20000, 50000]
const SETTLE_FRAMES := 30
const SAMPLE_FRAMES := 90


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var day: Control = load("res://day.tscn").instantiate()
	add_child(day)
	day.set_process(false)
	await get_tree().process_frame
	var swarm: MultiMeshInstance3D = day.swarm
	var quick := "quick" in OS.get_cmdline_user_args()  # only the cloud part: godot --path . res://tests/bench_swarm.tscn -- quick
	for amount in ([] if quick else COUNTS):
		swarm.truncate(0)
		swarm.spawn(amount)
		for i in SETTLE_FRAMES:
			await get_tree().process_frame
		var total_swarm := 0
		var start := Time.get_ticks_usec()
		for i in SAMPLE_FRAMES:
			await get_tree().process_frame
			total_swarm += swarm.update_usec
		var frame_ms := (Time.get_ticks_usec() - start) / 1000.0 / SAMPLE_FRAMES
		# The worst case for a smack is scaring every roach at once.
		start = Time.get_ticks_usec()
		swarm.kill_in_radius(Vector2.ZERO, 0.0)
		var scan_ms := (Time.get_ticks_usec() - start) / 1000.0
		start = Time.get_ticks_usec()
		swarm.kill_in_radius(Vector2.ZERO, 0.0, 1.25)
		var smack_ms := (Time.get_ticks_usec() - start) / 1000.0
		start = Time.get_ticks_usec()
		swarm.kill_in_radius(Vector2.ZERO, 0.0, 100.0)
		var scare_all_ms := (Time.get_ticks_usec() - start) / 1000.0
		await get_tree().process_frame
		await get_tree().process_frame
		var panic_ms: float = swarm.update_usec / 1000.0
		print("%6d roaches: frame %6.2f ms (%4d FPS), swarm %6.2f ms | smack: no scare %5.2f, scare 1.25 m %5.2f, scare all %5.2f ms, next frame %5.2f ms" % [swarm.count, frame_ms, int(1000.0 / frame_ms), total_swarm / 1000.0 / SAMPLE_FRAMES, scan_ms, smack_ms, scare_all_ms, panic_ms])
	# The same with six poison clouds standing in the room, which is what the fog and the dimming cost.
	day._spray_charges = 6
	day._poison_seconds = 1.0e6
	day.player.can_move = false
	day.player.global_position = Vector3(0.0, 1.2, 2.3)
	day.player.rotation = Vector3(-0.75, 0.0, 0.0)
	for i in 6:
		day._fire_spray()
		day._clouds[i].node.position = Vector3(-1.8 + (i % 3) * 1.5, 0.0, -0.2 + (i / 3) * 1.3)
		day._clouds[i].center = Vector2(day._clouds[i].node.position.x, day._clouds[i].node.position.z)
	for amount in [100, 1000, 5000]:
		swarm.truncate(0)
		swarm.spawn(amount)
		for i in SETTLE_FRAMES:
			day._update_clouds(0.016)
			await get_tree().process_frame
		var start := Time.get_ticks_usec()
		var total_swarm := 0
		var total_clouds := 0
		for i in SAMPLE_FRAMES:
			var begin := Time.get_ticks_usec()
			day._update_clouds(0.016)
			total_clouds += Time.get_ticks_usec() - begin
			await get_tree().process_frame
			total_swarm += swarm.update_usec
		var frame_ms := (Time.get_ticks_usec() - start) / 1000.0 / SAMPLE_FRAMES
		print("%6d roaches, 6 clouds: frame %6.2f ms (%4d FPS), swarm %6.2f ms, clouds script %5.2f ms" % [swarm.count, frame_ms, int(1000.0 / frame_ms), total_swarm / 1000.0 / SAMPLE_FRAMES, total_clouds / 1000.0 / SAMPLE_FRAMES])
	for cloud in day._clouds:
		cloud.node.queue_free()
	day._clouds.clear()
	day._update_fog()
	if quick:
		get_tree().quit()
		return
	# Effects are only written when they start, so the cost of a kill is this plus one buffer upload.
	for kills: int in [1, 10, 50, 1000, 10000]:
		var points := PackedVector2Array()
		for i in kills:
			points.append(Vector2(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3)))
		var begin := Time.get_ticks_usec()
		day.effects.play(Data.FLIPFLOP.death, points, Vector2.ZERO)
		var play_ms := (Time.get_ticks_usec() - begin) / 1000.0
		begin = Time.get_ticks_usec()
		day.effects._process(0.0)
		print("%6d kills: effects %5.2f ms, upload %5.2f ms" % [kills, play_ms, (Time.get_ticks_usec() - begin) / 1000.0])
	get_tree().quit()
