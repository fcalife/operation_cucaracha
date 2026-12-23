extends Node
## Run: godot --headless --path . res://tests/check_rules.tscn

const Data = preload("res://data.gd")
const TEST_SAVE := "user://test_save.json"
const CHECK_COUNT := 12

## A failed assert or script error abandons its check before counting it, without stopping the run.
var _completed := 0


func _ready() -> void:
	# Real progress would change the stats being checked.
	Game.save_path = TEST_SAVE
	Game.reset()
	_check_silver_rules()
	await _check_swarm()
	await _check_swing()
	await _check_effects()
	await _check_throw()
	await _check_surfaces()
	await _check_props()
	await _check_spray()
	await _check_flipflop()
	await _check_day_flow()
	_check_tree()
	_check_save()
	DirAccess.remove_absolute(TEST_SAVE)
	if _completed == CHECK_COUNT:
		print("check_rules: OK")
		get_tree().quit()
	else:
		printerr("check_rules: FAILED, %d of %d checks completed" % [_completed, CHECK_COUNT])
		get_tree().quit(1)


func _check_flipflop() -> void:
	Game.reset()
	var day: Control = load("res://day.tscn").instantiate()
	add_child(day)
	await get_tree().process_frame
	var player: Camera3D = day.player
	# The model is as long as the poses assume, and its origin is the middle of its bounds.
	var box: AABB = player._flipflop.mesh.get_aabb()
	assert(absf(box.size.z - 0.344) < 0.01 and box.get_center().length() < 0.002, "flip-flop is the wrong size or off-center")
	# The mask is spread evenly, so half the dirt covers about half of it.
	var mask: Image = player._flipflop.material_override.get_shader_parameter(&"dirt_mask").get_image()
	var below := 0
	for y in mask.get_height():
		for x in mask.get_width():
			below += 1 if mask.get_pixel(x, y).r <= 0.5 else 0
	assert(absf(below / float(mask.get_width() * mask.get_height()) - 0.5) < 0.03, "dirt mask isn't even")
	# Kills dirty it, up to a limit, gradually, and thrown copies keep their own material.
	assert(player.dirt == 0.0)
	day.swarm.truncate(0)
	day.swarm.spawn(3)
	for i in 3:
		day.swarm._buffer[i * day.swarm.STRIDE + 3] = -1.0
		day.swarm._buffer[i * day.swarm.STRIDE + 11] = 1.0
	day.player.smacked.emit(_floor(Vector3(-1.0, 0.0, 1.0)))
	assert(is_equal_approx(player.dirt, 3.0 / Data.FLIPFLOP.dirt_kills))
	player._show_dirt(0.01)
	var shown: float = player._flipflop.material_override.get_shader_parameter(&"dirt")
	assert(shown > 0.0 and shown < player.dirt, "dirt should arrive gradually")
	day._flipflop_kills = 1000
	day.swarm.truncate(0)
	day.swarm.spawn(1)
	day.swarm._buffer[3] = -1.0
	day.swarm._buffer[11] = 1.0
	day.player.smacked.emit(_floor(Vector3(-1.0, 0.0, 1.0)))
	assert(player.dirt == 1.0)
	day.queue_free()
	_completed += 1


func _check_spray() -> void:
	const C := Vector2(-1.0, 1.0)
	# Damage specs: poison pierces armor and never targets props.
	var poison := {"amount": 1.0, "targets": Data.TARGET_ENEMY, "pierce": true, "death": "poison"}
	var blunt := {"amount": 1.0, "targets": Data.TARGET_ENEMY | Data.TARGET_PROP}
	assert(Data.hits(poison, Data.TARGET_ENEMY) and not Data.hits(poison, Data.TARGET_PROP))
	assert(Data.damage_dealt(poison, 5.0) == 1.0 and Data.damage_dealt(blunt, 5.0) == 0.0)
	Game.levels = {"spray": 1}
	var day: Control = load("res://day.tscn").instantiate()
	add_child(day)
	await get_tree().process_frame
	var swarm: MultiMeshInstance3D = day.swarm
	assert(day._spray_charges == 1)
	var prop = day.stage.props()[0]
	var health: float = prop.health
	assert(prop.take_hit(poison) == 0.0 and prop.health == health)

	# Entering a zone hurts once, flashes, halves speed and straightens the path.
	swarm.truncate(0)
	swarm.spawn(2)
	_place(swarm, 0, C)
	_place(swarm, 1, Vector2(2.0, 2.0))
	swarm._health[0] = 3.0  # a tougher roach than today's, so the ticks can be told apart
	swarm.add_zone(7, C, 0.9, poison)
	var heading := Vector2(swarm._dx[0], swarm._dz[0])
	swarm._turn_at[0] = 0.0
	swarm._move(0.01)
	assert(swarm._health[0] == 2.0 and swarm._health[1] == Data.ROACH.health)
	assert(swarm._flash[0] > 0.0 and swarm._zone[0] == 7)
	assert(Vector2(swarm._dx[0], swarm._dz[0]) == heading, "turned inside the cloud")
	swarm._move(0.01)
	assert(swarm._health[0] == 2.0, "hurt twice for one entry")
	var before: Vector2 = swarm.position_of(0)
	swarm._move(0.1)
	assert(is_equal_approx(swarm.position_of(0).distance_to(before), heading.length() * 0.1 * swarm.ZONE_SLOW))

	# The global tick hurts everyone inside at that instant, and a kill leaves a flopping corpse that settles where it lies, for the rest of the day.
	var deaths: Array[int] = []
	swarm.died.connect(func(points: PackedVector2Array) -> void: deaths.append(points.size()))
	var crumbs: Array[int] = []
	swarm.settled.connect(func(points: PackedVector2Array) -> void: crumbs.append(points.size()))
	swarm.hurt_in_zone(7, poison)
	assert(deaths.is_empty() and swarm._health[0] == 1.0)
	swarm.hurt_in_zone(7, poison)
	assert(deaths == [1] and swarm.is_dying(0) and swarm.count == 2)
	# It flips onto its back and settles lower, the legs still going, then they stop.
	for step in 40:
		swarm._move(0.01)
	assert(swarm._buffer[5] < -0.5 and swarm._buffer[7] < swarm.BODY_HEIGHT and swarm._buffer[17] > 0.5, "didn't flip")
	swarm.hurt_in_zone(7, poison)
	assert(deaths == [1], "killed twice")
	for step in 200:
		swarm._move(0.01)
	assert(swarm._buffer[17] == 0.0 and swarm._buffer[5] < -0.5 and crumbs.is_empty(), "still moving, or up again, or gone too soon")
	for step in 160:
		swarm._move(0.01)
	assert(crumbs == [1] and swarm.count == 1)
	# It stays, on its back, where it died, and never counts as a roach again.
	assert(swarm.corpse_count == 1 and swarm._corpse_buffer[5] < -0.5 and swarm._corpse_buffer[17] == 0.0 and swarm._corpse_layer.visible_instance_count == 1)
	for step in 300:
		swarm._move(0.01)
	assert(swarm.corpse_count == 1 and swarm.count == 1)
	# A smack can still splat it, for looks: no kill, no pay. A poison hit can't, it's already dead that way.
	assert(swarm.kill_in_radius(swarm.position_of(0) + Vector2(5.0, 5.0), 0.3) == 0 and swarm.corpse_count == 1)
	var corpse_at := Vector2(swarm._corpse_buffer[3], swarm._corpse_buffer[11])
	assert(swarm.kill_in_radius(corpse_at, 0.3, 0.0, "poison") == 0 and swarm.corpse_count == 1)
	assert(swarm.kill_in_radius(corpse_at, 0.3) == 0 and swarm.corpse_count == 0 and swarm.killed_at == PackedVector2Array([corpse_at]))

	# A smack finishes a poisoned corpse for looks only: it bursts, but isn't a kill, so pays nothing.
	# A corpse of the same rank isn't replayed.
	swarm.truncate(0)
	swarm.spawn(2)
	_place(swarm, 0, C)
	_place(swarm, 1, C + Vector2(0.1, 0.0))
	swarm.hurt(0, poison)
	swarm.hurt(1, {"amount": 1.0, "targets": Data.TARGET_ENEMY, "death": "smack"})
	assert(swarm.is_dying(0) and swarm.is_dying(1))
	assert(swarm.kill_in_radius(C, 1.0) == 0 and swarm.killed_at.size() == 1 and swarm.count == 1)
	assert(Data.interrupts("smack", Data.DEATH_RANK.poison) and not Data.interrupts("poison", Data.DEATH_RANK.smack))

	# Fear outranks a zone: a scared roach runs through at full speed, then the zone takes over once it ends.
	swarm.truncate(0)
	swarm.spawn(1)
	_place(swarm, 0, C + Vector2(0.3, 0.0))
	swarm._health[0] = 5.0
	swarm._move(0.01)
	swarm.kill_in_radius(C + Vector2(-0.5, 0.0), 0.1, 2.0)
	var panic_speed := _speed(swarm, 0)
	assert(panic_speed >= swarm.PANIC_SPEED_MIN - 0.001 and swarm._dx[0] > 0.0)
	before = swarm.position_of(0)
	swarm._move(0.05)
	assert(is_equal_approx(swarm.position_of(0).distance_to(before), panic_speed * 0.05), "slowed while afraid")
	swarm._now += 2.0
	var line := signf(swarm._dx[0])
	swarm._move(0.01)
	assert(_speed(swarm, 0) <= swarm.SPEED_MAX + 0.001 and swarm._zone[0] == 7, "still running after the fear ended")
	swarm._turn_at[0] = 0.0
	swarm._move(0.01)
	assert(signf(swarm._dx[0]) == line, "turned inside the cloud")

	# Wanderers keep out of a zone, panicked roaches don't care.
	swarm.truncate(0)
	swarm.spawn(1)
	_place(swarm, 0, C + Vector2(1.2, 0.0))
	swarm._head(0, -PI / 2.0, 1.0)
	swarm._turn_at[0] = INF
	swarm._move(0.5)
	assert(swarm.position_of(0).x - C.x >= 0.9, "walked into the cloud")
	swarm._head(0, -PI / 2.0, 3.5)
	swarm._fear_until[0] = swarm._now + 10.0
	for step in 20:
		swarm._move(0.1)
	assert(swarm._zone[0] == 7 or swarm.position_of(0).x - C.x < 0.9, "panic held back by the cloud")

	# Firing needs a charge, spends it, and the cloud only bites after its delay and expires.
	swarm.remove_zone(7)
	swarm.truncate(0)
	swarm.spawn(1)
	_place(swarm, 0, C + Vector2(0.5, 0.0))
	swarm._dx[0] = 0.0
	swarm._dz[0] = 0.0
	swarm._turn_at[0] = INF
	day._spray_charges = 0
	day._fire_spray()
	assert(day._clouds.is_empty())
	day._spray_charges = 1
	day.player.global_position = Vector3(-1.0, 1.5, 2.5)
	day.player.look_at(Vector3(C.x + 0.5, 0.0, C.y))
	await get_tree().physics_frame
	day._fire_spray()
	assert(day._clouds.size() == 1 and day._spray_charges == 0)
	day._update_clouds(0.1)
	assert(swarm._zone_ids.is_empty(), "bit before its delay")
	day._update_clouds(0.3)
	assert(swarm._zone_ids.size() == 1)
	day._update_clouds(day._poison_seconds + 1.0)
	assert(day._clouds.is_empty() and swarm._zone_ids.is_empty())
	day.queue_free()
	Game.reset()
	_completed += 1


func _check_silver_rules() -> void:
	assert(Data.tier_at(24, 100) == -1)
	assert(Data.tier_at(25, 100) == 0)
	assert(Data.tier_at(100, 100) == 3)
	assert(Data.tier_at(500, 100) == 3)
	assert(is_equal_approx(Data.silver_for(0, 25, 100, 1.0), 25.0))
	assert(is_equal_approx(Data.silver_for(0, 100, 100, 1.0), 115.0))
	assert(is_equal_approx(Data.silver_for(25, 25, 100, 1.0), 27.5))
	assert(is_equal_approx(Data.silver_for(100, 10, 100, 1.0), 15.0))
	assert(is_equal_approx(Data.silver_for(20, 10, 100, 2.0), 21.0))
	# Batches pay the same as the same kills one at a time.
	var single := 0.0
	for i in 130:
		single += Data.silver_for(i, 1, 100, 1.0)
	assert(is_equal_approx(single, Data.silver_for(0, 130, 100, 1.0)))
	_completed += 1


func _check_swarm() -> void:
	var day: Control = load("res://day.tscn").instantiate()
	add_child(day)
	await get_tree().process_frame
	var swarm: MultiMeshInstance3D = day.swarm
	var stage: Node3D = day.stage

	# Roaches start hidden in the wall at each of the four holes, and walk out into the room.
	swarm.truncate(0)
	swarm._next_nest = 0
	swarm.spawn(40)
	var corners := {}
	for i in swarm.count:
		var at: Vector2 = swarm.position_of(i)
		assert(not stage.bounds.has_point(at), "appeared in plain sight at %s" % at)
		corners[at.sign()] = true
	assert(corners.size() == 4)
	for step in 30:
		swarm._move(1.0 / 60.0)
		swarm._now += 1.0 / 60.0
	for i in swarm.count:
		assert(stage.bounds.has_point(swarm.position_of(i)), "stuck in its hole")

	# Stays inside the room and out of furniture while moving.
	swarm.truncate(0)
	swarm.spawn(500)
	for step in 600:
		swarm._move(1.0 / 30.0)
		swarm._now += 1.0 / 30.0
	for i in swarm.count:
		var at: Vector2 = swarm.position_of(i)
		assert(stage.bounds.grow(0.2).has_point(at), "roach left the room at %s" % at)
		for area: Rect2 in stage.blocked_areas():
			assert(not area.has_point(at), "roach inside furniture at %s" % at)

	# Killing removes exactly the roaches in range and leaves the others where they were.
	swarm.truncate(0)
	swarm.spawn(3)
	_place(swarm, 0, Vector2(0.0, 0.0))
	_place(swarm, 1, Vector2(2.0, 2.0))
	_place(swarm, 2, Vector2(0.1, 0.0))
	assert(swarm.kill_in_radius(Vector2.ZERO, 0.35) == 2)
	assert(swarm.killed_at.size() == 2 and Vector2(0.0, 0.0) in swarm.killed_at)
	assert(swarm.count == 1)
	assert(swarm.position_of(0) == Vector2(2.0, 2.0))
	assert(swarm.kill_in_radius(Vector2.ZERO, 0.35) == 0)

	# A smack that kills nothing still scares roaches in range away from it, and no others.
	swarm.truncate(0)
	swarm.spawn(2)
	_place(swarm, 0, Vector2(0.5, 0.0))
	_place(swarm, 1, Vector2(2.0, 0.0))
	var calm_speed := _speed(swarm, 1)
	assert(swarm.kill_in_radius(Vector2.ZERO, 0.35) == 0)
	assert(_speed(swarm, 0) <= swarm.SPEED_MAX + 0.001, "scared without a scare radius")
	assert(swarm.kill_in_radius(Vector2.ZERO, 0.35, 1.25) == 0)
	assert(_speed(swarm, 0) >= swarm.PANIC_SPEED_MIN - 0.001)
	assert(swarm._dx[0] > 0.0, "ran towards the smack")
	assert(_speed(swarm, 1) == calm_speed)

	# Panic survives hitting walls and furniture, never leaves the floor, and wears off.
	swarm.truncate(0)
	swarm.spawn(500)
	for i in swarm.count:
		_place(swarm, i, Vector2(randf_range(1.5, 2.8), randf_range(-2.0, -1.0)))
	swarm.kill_in_radius(Vector2(1.5, -1.0), 0.0, 5.0)
	for step in 60:
		swarm._move(1.0 / 60.0)
		swarm._now += 1.0 / 60.0
		for i in swarm.count:
			assert(not swarm._is_blocked(swarm.position_of(i).x, swarm.position_of(i).y), "panicked through a wall")
			if step < 10:
				assert(_speed(swarm, i) >= swarm.PANIC_SPEED_MIN - 0.001, "calmed down early")
	for i in swarm.count:
		assert(_speed(swarm, i) <= swarm.SPEED_MAX + 0.001, "never calmed down")

	# Growing past the starting capacity keeps existing roaches.
	swarm.truncate(0)
	swarm.spawn(1)
	_place(swarm, 0, Vector2(2.0, 2.0))
	swarm.spawn(5000)
	assert(swarm.position_of(0) == Vector2(2.0, 2.0))
	assert(swarm.multimesh.instance_count >= 5001)
	day.queue_free()
	_completed += 1


func _check_swing() -> void:
	var day: Control = load("res://day.tscn").instantiate()
	add_child(day)
	await get_tree().process_frame
	var player: Camera3D = day.player
	var flipflop: MeshInstance3D = player._flipflop
	var rest := flipflop.transform
	var target := Vector3(0.5, 0.0, 1.0)
	var aim := _floor(target)

	# The smack lands on the click, with the flip-flop already in the air above the target.
	var smacks: Array[Transform3D] = []
	player.smacked.connect(func(surface: Transform3D) -> void: smacks.append(surface))
	player._swing(aim)
	player._animate_swing()
	assert(smacks.size() == 1 and smacks[0] == aim)
	var last_top := INF
	for step in 5:
		player._swing_time = player.DROP_SECONDS * step / 5.0
		player._animate_swing()
		var box := flipflop.global_transform * flipflop.mesh.get_aabb()
		assert(box.position.y > 0.0 and box.end.y < last_top, "not falling, or below the floor")
		assert(box.grow(0.05).has_point(Vector3(target.x, box.get_center().y, target.z)), "not above the target")
		last_top = box.end.y

	# It's flat on the target after the drop, and a new swing can cut in at any point.
	player._swing_time = player.DROP_SECONDS
	player._animate_swing()
	assert(Vector2(flipflop.global_position.x, flipflop.global_position.z).is_equal_approx(Vector2(0.5, 1.0)))
	for step in 30:
		player._swing_time = step * 0.01
		player._animate_swing()
		assert(flipflop.global_transform.is_finite() and absf(flipflop.global_basis.determinant()) > 0.0)
		player._swing(aim)
		player._animate_swing()
		assert(flipflop.global_transform.is_finite() and absf(flipflop.global_basis.determinant()) > 0.0)

	# A click just before the cooldown ends is remembered once, and an earlier one is dropped.
	smacks.clear()
	player._cooldown = 0.3
	player._update_attack(0.05, true, aim)
	player._update_attack(0.2, false, aim)
	player._update_attack(0.1, false, aim)
	assert(smacks.is_empty(), "a click 0.25 s early still counted")
	player._cooldown = 0.1
	player._update_attack(0.02, true, aim)
	assert(smacks.is_empty(), "attacked during the cooldown")
	player._update_attack(0.085, false, aim)
	assert(smacks.size() == 1)
	player._update_attack(1.0, false, aim)
	assert(smacks.size() == 1, "one click attacked twice")

	# It ends up back in the hand, and so does a swing at nothing.
	player._swing_time = 1.0
	player._animate_swing()
	assert(flipflop.transform.is_equal_approx(rest))
	player._swing(null)
	player._swing_time = 1.0
	player._animate_swing()
	assert(flipflop.transform.is_equal_approx(rest))
	day.queue_free()
	_completed += 1


func _check_effects() -> void:
	var day: Control = load("res://day.tscn").instantiate()
	add_child(day)
	await get_tree().process_frame
	var effects: MultiMeshInstance3D = day.effects
	var weapon: Dictionary = Data.FLIPFLOP
	var bits := 0
	var splats := 0
	for layer: Dictionary in weapon.death:
		if layer.has("splat"):
			splats += layer.count
		else:
			bits += layer.count

	# A miss only raises dust, and a kill plays every layer, within its variation.
	day.swarm.truncate(0)
	day._on_smacked(_floor(Vector3(1.0, 0.0, 1.0)))
	assert(effects._next_bit == weapon.impact[0].count and effects._next_splat == 0)
	effects._next_bit = 0
	effects.play(weapon.death, PackedVector2Array([Vector2(0.2, 0.0)]), Vector2.ZERO)
	assert(absf(effects._next_bit - bits) <= bits * 0.4 + weapon.death.size() and effects._next_splat == splats)

	# Bits fly away from the smack, within the layer's spread.
	for i: int in effects._next_bit:
		var o: int = (effects.SPLAT_MAX + i) * effects.STRIDE
		assert(Vector2(effects._buffer[o], effects._buffer[o + 8]).x > 0.0)

	# Bigger kills pick a bigger crunch, as a single sound with the same peak however many died.
	assert(day._death_level(1) == 0 and day._death_level(3) == 1 and day._death_level(7) == 2)
	assert(day._death_level(8) == 3 and day._death_level(100000) == 3)
	for voice: AudioStreamPlayer in day.death_sounds:
		var data: PackedByteArray = voice.stream.data
		for i in data.size():
			assert(absi(data.decode_s8(i)) <= day.SOUND_PEAK)

	# Huge batches stay within the budget and the buffer.
	var crowd := PackedVector2Array()
	crowd.resize(5000)
	effects._next_bit = 0
	effects.play(weapon.death, crowd, Vector2.ONE)
	assert(effects._next_bit > effects.BITS_PER_PLAY / 2 and effects._next_bit <= effects.BITS_PER_PLAY * 1.05)
	assert(effects._buffer.size() == (effects.SPLAT_MAX + effects.BIT_MAX) * effects.STRIDE)
	day.queue_free()
	_completed += 1


func _check_throw() -> void:
	var day: Control = load("res://day.tscn").instantiate()
	add_child(day)
	await get_tree().process_frame
	day.set_process(false)
	day.view.process_mode = Node.PROCESS_MODE_DISABLED
	var player: Camera3D = day.player
	var target := Vector3(1.5, 0.0, 1.5)
	var aim := _floor(target)
	var throws: Array[float] = []
	player.thrown.connect(func(_surface: Transform3D, charge: float) -> void: throws.append(charge))

	# Radius scales linearly from below the smack's to the same amount above it, and never reaches zero.
	assert(player.throw_radius(0.0) > 0.0)
	player.smack_radius = 0.4
	player.throw_radius_spread = Vector2(-0.12, 0.12)
	player.charge_seconds = 2.0
	assert(is_equal_approx(player.throw_radius(0.0), 0.28))
	assert(is_equal_approx(player.throw_radius(0.5), 0.4))
	assert(is_equal_approx(player.throw_radius(1.0), 0.52))

	# Charge follows the time held, stops at full, signals that once, and blocks smacks meanwhile.
	var dings: Array[bool] = []
	player.charged.connect(func() -> void: dings.append(true))
	player._update_throw(0.01, true, aim)
	assert(player._charge == 0.0)
	player._update_throw(1.0, true, aim)
	assert(is_equal_approx(player._charge, 0.5))
	assert(player._wobble().length() < player.WOBBLE)
	player._update_attack(0.01, true, aim)
	assert(player._swing_time == INF or player._swing_time > 1.0, "smacked while charging")
	player._update_throw(5.0, true, aim)
	assert(player._charge == 1.0)
	player._update_throw(1.0, true, aim)
	assert(dings.size() == 1)
	player._animate_glint(0.1)
	assert(player._glint.visible)

	# The hit waits for the flip-flop to land, then happens once, and kills only in the charged radius.
	day.swarm.truncate(0)
	day.swarm.spawn(2)
	_place(day.swarm, 0, Vector2(1.5 + 0.47, 1.5))
	_place(day.swarm, 1, Vector2(1.5 - 0.6, 1.5))
	player._update_throw(0.01, false, aim)
	assert(player._charge < 0.0 and throws.is_empty() and day.kills == 0)
	for step in 11:
		player._swing_time = player._travel_seconds * step / 11.0
		player._animate_swing()
		assert(player._flipflop.global_transform.is_finite() and player._flipflop.global_position.y > 0.0)
	assert(day.kills == 0)
	var nodes: int = day.viewport.get_child_count()
	player._swing_time = player._travel_seconds
	player._update_throw(0.01, false, aim)
	player._update_throw(0.01, false, aim)
	assert(throws.size() == 1 and throws[0] == 1.0)
	assert(day.kills == 1 and day.swarm.count == 1)

	# A full throw leaves one copy at the target, and the hand gets its flip-flop back.
	assert(day.viewport.get_child_count() == nodes + 1)
	var copy: MeshInstance3D = day.viewport.get_child(nodes)
	assert((copy.global_transform * copy.mesh.get_aabb()).grow(0.05).has_point(target))
	player._swing_time = 1.0
	player._animate_swing()
	assert(player._flipflop.transform.is_equal_approx(player._flipflop_rest))

	# Fear reaches 1.2 m past the edge of any attack, whatever the charge.
	for charge: float in [-1.0, 0.0, 1.0]:
		var edge: float = player.smack_radius if charge < 0.0 else player.throw_radius(charge)
		day.swarm.truncate(0)
		day.swarm.spawn(2)
		_place(day.swarm, 0, Vector2(edge + 1.19, 0.0))
		_place(day.swarm, 1, Vector2(edge + 1.21, 0.0))
		if charge < 0.0:
			day._on_smacked(_floor(Vector3.ZERO))
		else:
			day._on_thrown(_floor(Vector3.ZERO), charge)
		assert(_speed(day.swarm, 0) >= day.swarm.PANIC_SPEED_MIN - 0.001, "not scared at charge %s" % charge)
		assert(_speed(day.swarm, 1) <= day.swarm.SPEED_MAX + 0.001, "scared too far at charge %s" % charge)

	# A weaker one leaves nothing behind.
	player._cooldown = 0.0
	player._update_throw(0.01, true, aim)
	player._update_throw(1.9, true, aim)
	player._update_throw(0.01, false, aim)
	player._swing_time = player._travel_seconds
	player._update_throw(0.0, false, aim)
	assert(throws.size() == 2 and throws[1] < 1.0)
	assert(day.viewport.get_child_count() == nodes + 1)

	# Can't charge again until the cooldown ends, and a throw at nothing hits nothing.
	player._update_throw(0.01, true, aim)
	assert(player._charge < 0.0)
	player._cooldown = 0.0
	player._update_throw(0.01, true, null)
	player._update_throw(0.01, false, null)
	player._swing_time = 5.0
	player._update_throw(0.01, false, null)
	assert(throws.size() == 2)

	# Charging hums, rising to a different hum at full charge, and both are loops.
	for sound: AudioStreamPlayer in [day.music, day.charging_sound, day.full_charge_sound]:
		assert(sound.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "%s doesn't loop" % sound.name)
	day._update_loops(true)
	assert(day.music.playing and not day.charging_sound.playing and not day.full_charge_sound.playing)
	var last := Vector2(0.0, -100.0)
	for charge: float in [0.0, 0.5, 0.99]:
		player._charge = charge
		day._update_loops(true)
		assert(day.charging_sound.playing and not day.full_charge_sound.playing)
		assert(day.charging_sound.pitch_scale > last.x and day.charging_sound.volume_db > last.y)
		last = Vector2(day.charging_sound.pitch_scale, day.charging_sound.volume_db)
	player._charge = 1.0
	day._update_loops(true)
	assert(day.full_charge_sound.playing and not day.charging_sound.playing)
	player._charge = -1.0
	day._update_loops(false)
	assert(day.music.stream_paused and not day.charging_sound.playing and not day.full_charge_sound.playing)
	day._update_loops(true)
	assert(day.music.playing and not day.music.stream_paused)

	# Pausing drops the charge.
	day.view.process_mode = Node.PROCESS_MODE_INHERIT
	player._cooldown = 0.0
	player._update_throw(0.01, true, aim)
	assert(player._charge == 0.0)
	day.view.process_mode = Node.PROCESS_MODE_DISABLED
	assert(player._charge < 0.0, "a paused charge would throw on resume")
	day.queue_free()
	_completed += 1


func _check_surfaces() -> void:
	var day: Control = load("res://day.tscn").instantiate()
	add_child(day)
	day.set_process(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var player: Camera3D = day.player
	# Paused, as it is before the first click. Surfaces must still be there.
	day.view.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().physics_frame
	await get_tree().physics_frame

	# The room is solid in every direction, and the surface faces out of what was hit.
	var views: Array[Dictionary] = [
		{"name": "floor", "look": Vector3(-0.8, PI, 0.0), "normal": Vector3.UP, "height": 0.0},
		{"name": "door", "look": Vector3(0.0, PI, 0.0), "normal": Vector3.FORWARD, "height": 1.7},
		{"name": "wall", "look": Vector3(0.0, PI / 2.0, 0.0), "normal": Vector3.RIGHT, "height": 1.7},
		{"name": "wall at an angle", "look": Vector3(0.0, PI / 2.0 + 0.6, 0.0), "normal": Vector3.RIGHT, "height": 1.7},
		{"name": "ceiling", "look": Vector3(1.3, 0.5, 0.0), "normal": Vector3.DOWN, "height": 2.6},
		{"name": "bed", "look": Vector3(-0.5, 0.0, 0.0), "normal": Vector3.UP, "height": 0.5},
	]
	for view in views:
		player.rotation = view.look
		var found: Variant = player.aim()
		assert(found != null, "nothing to hit: %s" % view.name)
		var surface: Transform3D = found
		assert(surface.basis.y.is_equal_approx(view.normal), view.name)
		assert(absf(surface.origin.y - view.height) < 0.01, view.name)
		assert(surface.basis.is_equal_approx(surface.basis.orthonormalized()) and surface.basis.determinant() > 0.0, view.name)

		# The flip-flop stays on the near side of the surface all the way through.
		for radius: float in [0.25, 0.37, 0.73]:
			player.smack_radius = radius
			player._swing(surface)
			for step in 14:
				player._swing_time = step * 0.01
				player._animate_swing()
				var local: AABB = surface.affine_inverse() * player._flipflop.global_transform * player._flipflop.mesh.get_aabb()
				assert(local.position.y > 0.0, "went through the %s at radius %s" % [view.name, radius])
		player.smack_radius = 0.25

		# Dust flies out of it, and a full throw leaves the flip-flop stuck in it.
		day.effects._next_bit = 0
		day._on_thrown(surface, 1.0)
		var o: int = day.effects.SPLAT_MAX * day.effects.STRIDE
		var velocity := Vector3(day.effects._buffer[o], day.effects._buffer[o + 4], day.effects._buffer[o + 8])
		assert(velocity.dot(surface.basis.y) > 0.0, "dust went into the %s" % view.name)
		player._swing_to = surface
		player._leave_stuck_copy()
		var copy: MeshInstance3D = day.viewport.get_child(-1)
		var stuck: AABB = surface.affine_inverse() * copy.global_transform * copy.mesh.get_aabb()
		assert(stuck.position.y < 0.0 and stuck.end.y > 0.1, "not stuck in the %s" % view.name)
		# The heel points back towards the player, not along the surface.
		if absf(view.normal.y) < 0.5:
			assert(copy.global_basis.z.normalized().dot(surface.origin.direction_to(player.global_position)) > 0.7, view.name)

	# Low hits on a wall still kill next to it, and high ones reach nobody.
	day.swarm.truncate(0)
	day.swarm.spawn(1)
	_place(day.swarm, 0, Vector2(-2.75, 0.0))
	var wall := Basis(Vector3.BACK, Vector3.RIGHT, Vector3.UP)
	day._on_smacked(Transform3D(wall, Vector3(-2.9, 1.7, 0.0)))
	assert(day.kills == 0 and _speed(day.swarm, 0) <= day.swarm.SPEED_MAX + 0.001)
	day._on_smacked(Transform3D(wall, Vector3(-2.9, 0.8, 0.0)))
	assert(day.kills == 0 and _speed(day.swarm, 0) >= day.swarm.PANIC_SPEED_MIN - 0.001)
	day._on_smacked(Transform3D(wall, Vector3(-2.9, 0.05, 0.0)))
	assert(day.kills == 1)
	day.queue_free()
	_completed += 1


func _check_props() -> void:
	assert(Data.damage_past_armor(1.0, 1.0) == 0.0 and Data.damage_past_armor(1.0, 3.0) == 0.0 and Data.damage_past_armor(3.0, 1.0) == 2.0)
	var day: Control = load("res://day.tscn").instantiate()
	add_child(day)
	day.set_process(false)
	for i in 30:
		await get_tree().physics_frame
	var props: Node3D = day.stage.get_node("Props")
	var bed: RigidBody3D = props.get_node("Bed")
	var pillow: RigidBody3D = props.get_node("Pillow")
	var lamp: RigidBody3D = props.get_node("Lamp")
	assert(absf(pillow.position.y - 0.56) < 0.02 and absf(lamp.position.y - 0.5) < 0.02, "things don't rest on the furniture")
	var on_bed := _floor(Vector3(0.4, 0.5, -2.0))

	# Armor stops smacks and uncharged throws, until damage upgrades get past it.
	day._on_smacked(on_bed)
	day._on_thrown(on_bed, 0.0)
	assert(bed.health == 4.0 and bed.meshes[0].material_overlay == null, "flashed without taking damage")
	day._smack_damage = 2.0
	day._on_smacked(on_bed)
	assert(bed.health == 3.0 and bed.meshes[0].material_overlay != null)
	await get_tree().create_timer(bed.REACT_SECONDS + 0.1).timeout
	assert(bed.meshes[0].material_overlay == null and bed.meshes[0].position == Vector3.ZERO, "still flashing")
	bed.health = 4.0

	# Two full throws break it. The floor opens up, and the pillow and the stuck flip-flop fall.
	var under := Vector2(0.0, -2.3)
	assert(day.swarm._is_blocked(under.x, under.y))
	day.player._swing_to = on_bed
	day.player._leave_stuck_copy()
	day._on_thrown(on_bed, 1.0)
	assert(bed.health == 2.0 and day.swarm._is_blocked(under.x, under.y))
	day._on_thrown(on_bed, 1.0)
	assert(not props.has_node("Bed") and props.has_node("Pillow") and not day.swarm._is_blocked(under.x, under.y))
	var debris: Array[Node] = day.stage.find_children("*", "RigidBody3D", false, false)
	assert(debris.size() >= 10)
	await get_tree().process_frame
	assert(get_tree().get_nodes_in_group(&"stuck").is_empty())

	# The nightstand has no armor, so smacks break it and the lamp falls.
	# Aimed at where it is now, since debris from the bed can nudge it.
	var stand: RigidBody3D = props.get_node("Nightstand")
	var stand_at: Vector3 = stand.meshes[0].global_transform * stand.meshes[0].mesh.get_aabb().get_center()
	for i in 3:
		day._on_smacked(Transform3D(Basis(Vector3.RIGHT, PI / 2.0), stand_at))
	assert(not props.has_node("Nightstand") and props.has_node("Lamp"))
	# Pausing holds everything in the air, and it carries on falling afterwards.
	for i in 8:
		await get_tree().physics_frame
	day.view.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().physics_frame
	var held_at := lamp.position.y
	for i in 30:
		await get_tree().physics_frame
	assert(held_at > 0.2 and is_equal_approx(lamp.position.y, held_at), "fell while paused")
	day.view.process_mode = Node.PROCESS_MODE_INHERIT
	for i in 420:
		await get_tree().physics_frame
	assert(pillow.position.y < 0.45 and pillow.position.y > 0.0, "the pillow didn't fall to the floor")
	# Upside down, its origin is 0.34 m up.
	assert(lamp.position.y < 0.4 and lamp.position.y > -0.01, "the lamp didn't fall to the floor")
	assert(day.stage.find_children("*", "RigidBody3D", false, false).is_empty(), "debris is still around")
	day.queue_free()

	# Everything is back the next day.
	day = load("res://day.tscn").instantiate()
	add_child(day)
	assert(day.stage.props().size() == 4)
	day.queue_free()
	_completed += 1


## Waits for the loading screen to hand over to the day.
func _loaded(main: Control) -> void:
	for frame in 600:
		if main.screen.has_signal(&"finished"):
			return
		await get_tree().process_frame


func _check_day_flow() -> void:
	Game.save_path = TEST_SAVE
	Game.reset()
	var main: Control = load("res://main.tscn").instantiate()
	add_child(main)
	assert(main.screen.has_method(&"run"), "no loading screen before the day")
	await _loaded(main)

	# A smack pays silver and counts kills through the player's signal.
	var day: Control = main.screen
	assert(day.process_mode == Node.PROCESS_MODE_INHERIT)
	assert(not main.music.playing and main.music.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD)
	day.swarm.truncate(0)
	day.swarm.spawn(30)
	for i in 30:
		_place(day.swarm, i, Vector2(-1.0, 1.0))
	day.player.smacked.emit(_floor(Vector3(-1.0, 0.0, 1.0)))
	assert(day.kills == 30)
	assert(day.swarm.count == 0)
	assert(is_equal_approx(day.silver, 30.5))
	assert(day.gauge.value == 30.0)

	# Finishing banks the silver, advances the day and only pays once.
	day.finish()
	day.finish()
	assert(is_equal_approx(Game.silver, 30.5))
	assert(Game.day == 2)
	var machine: Control = main.screen
	assert(machine.has_signal(&"continued") and main.music.playing)
	await get_tree().process_frame

	# Skipping the drain shows the verdict, then the tree leads to another day.
	machine.skip()
	assert(machine.verdict.text.begins_with("INFESTATION PERSISTS: 30 / 100"))
	assert(machine.gauge.value == 0.0)
	machine.next_button.pressed.emit()
	assert(main.screen.has_signal(&"start_day") and main.music.playing)
	assert(main.screen != machine)
	main.screen.start_button.pressed.emit()
	await _loaded(main)
	assert(main.screen.has_signal(&"finished") and not main.music.playing)
	main.queue_free()
	_completed += 1


func _check_tree() -> void:
	Game.reset()
	var by_id := {}
	for node in Data.TREE:
		by_id[node.id] = node
		for required: String in node.requires:
			assert(required in by_id, "%s must come after %s in the list" % [node.id, required])

	# Gated by parents, price, currency and max level.
	assert(not Game.buy(by_id.license), "bought with no silver")
	Game.silver = 1000.0
	assert(not Game.buy(by_id.sole), "bought before its parent")
	assert(Game.buy(by_id.license))
	assert(not Game.buy(by_id.license), "bought past max level")
	assert(Game.buy(by_id.sole))
	assert(not Game.buy(by_id.golden), "bought with no diamonds")

	# Costs grow per level, and effects add up per stat.
	assert(Game.next_cost(by_id.sole) == roundf(by_id.sole.cost * by_id.sole.growth))
	assert(Game.buy(by_id.sole))
	assert(is_equal_approx(Game.stat("smack_radius", 1.0), 1.0 + 2.0 * by_id.sole.amount))
	assert(is_equal_approx(Game.stat("unknown", 3.0), 3.0))

	# The first win pays diamonds once and later wins pay none.
	assert(Game.finish_day(0.0, 99, 100) == 0)
	assert(Game.diamonds == 0)
	var reward: int = Data.STAGES[0].diamonds
	assert(Game.finish_day(0.0, 100, 100) == reward)
	assert(Game.stages_beaten == 1)
	assert(Game.finish_day(0.0, 500, 100) == 0)
	assert(Game.diamonds == reward)

	# Respec refunds both currencies in full.
	assert(Game.buy(by_id.golden))
	assert(Game.diamonds == reward - int(by_id.golden.cost))
	Game.respec()
	assert(Game.levels.is_empty())
	assert(is_equal_approx(Game.silver, 1000.0))
	assert(Game.diamonds == reward)
	assert(is_equal_approx(Game.stat("smack_radius", 1.0), 1.0))

	# Reset wipes everything, including the win.
	Game.reset()
	assert(Game.silver == 0.0 and Game.diamonds == 0 and Game.stages_beaten == 0 and Game.day == 1)
	_completed += 1


func _check_save() -> void:
	# Saving twice proves the swap replaces an existing file.
	Game.silver = 12.5
	Game.day = 7
	Game.save_game()
	Game.silver = 40.5
	Game.diamonds = 3
	Game.stages_beaten = 1
	Game.levels = {"license": 1, "sole": 2}
	Game.save_game()
	Game.silver = 0.0
	Game.day = 1
	Game.diamonds = 0
	Game.stages_beaten = 0
	Game.levels = {}
	Game.load_game()
	assert(is_equal_approx(Game.silver, 40.5))
	assert(Game.day == 7)
	assert(Game.diamonds == 3 and Game.stages_beaten == 1)
	assert(Game.levels == {"license": 1, "sole": 2})
	assert(Game.levels.sole is int)
	assert(not FileAccess.file_exists(TEST_SAVE + ".tmp"))
	_completed += 1


func _floor(at: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY, at)


func _speed(swarm: MultiMeshInstance3D, index: int) -> float:
	return Vector2(swarm._dx[index], swarm._dz[index]).length()


func _place(swarm: MultiMeshInstance3D, index: int, at: Vector2) -> void:
	swarm._buffer[index * swarm.STRIDE + 3] = at.x
	swarm._buffer[index * swarm.STRIDE + 11] = at.y
