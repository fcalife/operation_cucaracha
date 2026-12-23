extends Control
## Shown before each day. Loads what the day needs in the background (Data.PRELOAD and the stage's "preload"),
## builds the day behind itself, and lets it warm up its graphics so nothing compiles mid-day.

signal done(day: Control)

const Data = preload("res://data.gd")

@onready var bar: ProgressBar = $Bar


## make_day builds the day and adds it to the tree, under this screen.
func run(rules: Dictionary, make_day: Callable) -> void:
	var paths: Array[String] = Data.PRELOAD.duplicate()
	paths.append_array(rules.get("preload", []))
	for path in paths:
		ResourceLoader.load_threaded_request(path)
	var pending := paths.duplicate()
	while not pending.is_empty():
		var total := 0.0
		for path: String in pending.duplicate():
			var progress := []
			var status := ResourceLoader.load_threaded_get_status(path, progress)
			if status == ResourceLoader.THREAD_LOAD_LOADED or status == ResourceLoader.THREAD_LOAD_FAILED:
				if status == ResourceLoader.THREAD_LOAD_FAILED:
					push_error("Loading failed: %s" % path)
				pending.erase(path)
			else:
				total += progress[0]
		bar.value = (paths.size() - pending.size() + total) / maxf(paths.size(), 1) * 90.0
		await get_tree().process_frame
	var day: Control = make_day.call()
	await day.warm_up()
	bar.value = 100.0
	done.emit(day)
