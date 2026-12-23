extends MultiMeshInstance3D
## All roaches in a stage. They live in packed arrays, not nodes, and draw through one MultiMesh.
##
## The MultiMesh buffer doubles as position and heading storage. Each roach takes 16 floats:
## a Transform3D by rows, so x is at offset 3 and z at offset 11, then its color, then 4 floats of custom data:
## the gait phase and how much it moves its legs, for roach.gdshader.
##
## Roaches have health and armor. Hurting one goes through hurt(), which checks the damage spec's targets.
## Zones are floor circles (poison clouds): wanderers avoid them, roaches inside are halved and walk straight,
## and entering one hurts. A roach killed by a zone flops, lies still, and then stays where it is, on its back, until the day ends.
##
## Movement is captured by the highest-priority stimulus on a roach (see Stimulus). Fear wins, and runs it
## wherever it points, even into a zone. When it ends, whatever else still applies takes over.
## Corpses can be killed again by a death of higher rank (Data.DEATH_RANK), for looks only: it scores nothing.

signal died(points: PackedVector2Array)  # killed by hurt(), not by a smack. Already out of the fight
signal settled(points: PackedVector2Array)  # corpses that finished and moved to the corpse layer, for good

const Data = preload("res://data.gd")
const RoachMesh = preload("res://roach_mesh.gd")
enum Stimulus { WANDER, ZONE, FEAR }  # a higher value captures movement from a lower one
const STRIDE := 20
const FOG_CLOUDS := 8  # as in roach.gdshader
const SIZE_MIN := 0.85  # roaches differ in size and shade, see roach.gdshader
const SIZE_MAX := 1.15
const BRIGHTNESS_MIN := 0.7
const BRIGHTNESS_MAX := 1.1
const GAIT_CYCLES_PER_METER := 9.0  # leg cycles per meter walked
const GAIT_MAX_HZ := 16.0  # faster than this only looks like noise
const FLASH_SECONDS := 0.35
const ZONE_SLOW := 0.5
const FLIP_SECONDS := 0.3  # a poisoned roach flips onto its back,
const FLAIL_SECONDS := 1.8  # flails its legs, slowing down,
const STILL_SECONDS := 1.0  # then lies still, and settles for good
const CORPSE_CAP := 1500  # settled corpses kept at once. Past that the oldest are replaced, so a day can't grow without end
const FLAIL_AMOUNT := 2.0  # how wide the legs swing on its back, against walking
const FLAIL_HZ := 9.0
const ROCK := 0.25
const FLIP_HOP := 0.03
const FLIP_DROP := 0.018
const BODY_HEIGHT := 0.03
const START_CAPACITY := 256
const SPEED_MIN := 0.5
const SPEED_MAX := 1.5
const TURN_DELAY_MIN := 0.4
const TURN_DELAY_MAX := 2.0
const PANIC_SPEED_MIN := 3.0  # must stay above SPEED_MAX, which is how _move tells panic from wandering
const PANIC_SPEED_MAX := 4.0
const PANIC_SECONDS_MIN := 0.3
const PANIC_SECONDS_MAX := 0.7
const PANIC_SPREAD := 0.6
const NEST_DEPTH := 0.14  # roaches start fully inside the wall
const NEST_JITTER := 0.08
const NEST_SPREAD := 0.5

var count := 0
var update_usec := 0
var killed_at := PackedVector2Array()  # where the last attack killed, for its weapon's effects

var _buffer := PackedFloat32Array()
var _dx := PackedFloat32Array()
var _dz := PackedFloat32Array()
var _turn_at := PackedFloat32Array()
var _health := PackedFloat32Array()
var _armor := PackedFloat32Array()
var _flash := PackedFloat32Array()  # seconds of flash left
var _tint := PackedColorArray()
var _size := PackedFloat32Array()  # each roach's own scale
var _fear_until := PackedFloat32Array()  # 0 when not afraid, else when the fear ends
var _rank := PackedInt32Array()  # rank of the death animation playing
var _dying := PackedFloat32Array()  # -1 while alive, else seconds since it started dying
var _base := PackedFloat32Array()  # heading a corpse flops around
var _zone := PackedInt32Array()  # id of the zone it stands in, -1 for none
var _zone_ids := PackedInt32Array()
var _zone_x := PackedFloat32Array()
var _zone_z := PackedFloat32Array()
var _zone_r2 := PackedFloat32Array()
var _zone_specs: Array[Dictionary] = []
var _died_now := PackedVector2Array()
var _capacity := 0
var _now := 0.0

var _min_x := 0.0
var _max_x := 0.0
var _min_z := 0.0
var _max_z := 0.0
var _blocked := PackedFloat32Array()  # min_x, max_x, min_z, max_z per area
var _nests := PackedVector2Array()
var _nest_headings := PackedFloat32Array()
var _next_nest := 0
var _spawn_rate := 0.0
var _spawn_cap := 0
var _spawn_due := 0.0
var _corpse_layer := MultiMesh.new()
var _corpse_buffer := PackedFloat32Array()
var _corpse_rank := PackedInt32Array()
var _corpse_next := 0  # which one is replaced next once the layer is full

## How many settled corpses are on the floor.
var corpse_count := 0


func _ready() -> void:
	multimesh.mesh = RoachMesh.build(Data.ROACH.models[Data.ROACH.model], BODY_HEIGHT)
	set_fog([])
	_grow(START_CAPACITY)
	# Settled corpses never move again, so they live in a second MultiMesh that is only rewritten when one arrives.
	_corpse_layer.transform_format = MultiMesh.TRANSFORM_3D
	_corpse_layer.use_colors = true
	_corpse_layer.use_custom_data = true
	_corpse_layer.mesh = multimesh.mesh
	_corpse_layer.instance_count = CORPSE_CAP
	_corpse_layer.visible_instance_count = 0
	_corpse_buffer.resize(CORPSE_CAP * STRIDE)
	_corpse_rank.resize(CORPSE_CAP)
	var corpses := MultiMeshInstance3D.new()
	corpses.multimesh = _corpse_layer
	add_child(corpses)


func setup(bounds: Rect2, blocked: Array[Rect2], nests: Array[Transform3D], spawn_rate: float, spawn_cap: int) -> void:
	_min_x = bounds.position.x
	_max_x = bounds.end.x
	_min_z = bounds.position.y
	_max_z = bounds.end.y
	set_blocked(blocked)
	_nests.clear()
	_nest_headings.clear()
	for nest in nests:
		_nests.append(Vector2(nest.origin.x, nest.origin.z))
		_nest_headings.append(atan2(nest.basis.z.x, nest.basis.z.z))
	_spawn_rate = spawn_rate
	_spawn_cap = spawn_cap


## Floor areas roaches walk around. Call it again when furniture breaks.
func set_blocked(areas: Array[Rect2]) -> void:
	_blocked.clear()
	for area in areas:
		_blocked.append_array([area.position.x, area.end.x, area.position.y, area.end.y])


func spawn(amount: int) -> void:
	_grow(count + amount)
	for i in range(count, count + amount):
		var heading := _nest_headings[_next_nest]
		var out := Vector2(sin(heading), cos(heading))
		var nest := _nests[_next_nest] - out * NEST_DEPTH + out.orthogonal() * randf_range(-NEST_JITTER, NEST_JITTER)
		_next_nest = (_next_nest + 1) % _nests.size()
		var o := i * STRIDE
		_buffer[o + 1] = 0.0
		_buffer[o + 3] = nest.x
		_buffer[o + 4] = 0.0
		_size[i] = randf_range(SIZE_MIN, SIZE_MAX)
		_buffer[o + 5] = _size[i]
		_buffer[o + 6] = 0.0
		_buffer[o + 7] = BODY_HEIGHT
		_buffer[o + 9] = 0.0
		_buffer[o + 11] = nest.y
		_set_color(i, Color.WHITE, 0.0)
		_buffer[o + 16] = randf()
		_buffer[o + 17] = 1.0
		_buffer[o + 18] = randf_range(BRIGHTNESS_MIN, BRIGHTNESS_MAX)
		_buffer[o + 19] = randf_range(-1.0, 1.0)
		_health[i] = Data.ROACH.health
		_armor[i] = Data.ROACH.armor
		_flash[i] = 0.0
		_dying[i] = -1.0
		_fear_until[i] = 0.0
		_rank[i] = 0
		_zone[i] = -1
		_turn(i, heading + randf_range(-NEST_SPREAD, NEST_SPREAD))
	count += amount


## Kills every roach within radius of a floor point (x, z). Returns how many living roaches died.
## Their positions are in killed_at until the next attack, along with corpses it finished off, which only
## need effects. A corpse is only replaced by a death of higher rank than the one it's playing.
## Survivors within scare_radius run away from the point. Leave it at 0 for attacks that don't scare.
func kill_in_radius(center: Vector2, radius: float, scare_radius := 0.0, kind := "smack") -> int:
	# ponytail: scans every roach per attack, add a spatial grid if weapons attack thousands of times a second
	var radius_squared := radius * radius
	var scare_squared := scare_radius * scare_radius
	var lives := 0
	killed_at.clear()
	for i in range(count - 1, -1, -1):
		var o := i * STRIDE
		var x: float = _buffer[o + 3] - center.x
		var z: float = _buffer[o + 11] - center.y
		var distance_squared := x * x + z * z
		var is_corpse := _dying[i] >= 0.0
		if distance_squared <= radius_squared:
			if is_corpse and not Data.interrupts(kind, _rank[i]):
				continue
			killed_at.append(Vector2(_buffer[o + 3], _buffer[o + 11]))
			_remove(i)
			if not is_corpse:
				lives += 1
		elif distance_squared <= scare_squared and not is_corpse:
			var fear := inverse_lerp(scare_radius, radius, sqrt(distance_squared))
			var seconds := lerpf(PANIC_SECONDS_MIN, PANIC_SECONDS_MAX, fear) * randf_range(0.8, 1.2)
			_head(i, atan2(x, z) + randf_range(-PANIC_SPREAD, PANIC_SPREAD), lerpf(PANIC_SPEED_MIN, PANIC_SPEED_MAX, fear))
			_turn_at[i] = _now + seconds
			_fear_until[i] = _turn_at[i]
	var finished := false
	for i in range(corpse_count - 1, -1, -1):  # settled corpses count too, but only to be finished off
		var x: float = _corpse_buffer[i * STRIDE + 3] - center.x
		var z: float = _corpse_buffer[i * STRIDE + 11] - center.y
		if x * x + z * z <= radius_squared and Data.interrupts(kind, _corpse_rank[i]):
			killed_at.append(Vector2(_corpse_buffer[i * STRIDE + 3], _corpse_buffer[i * STRIDE + 11]))
			_take_corpse(i)
			finished = true
	if finished:
		_show_corpses()
	return lives


func _show_corpses() -> void:
	_corpse_layer.visible_instance_count = corpse_count
	_corpse_layer.buffer = _corpse_buffer


## A poison cloud or the like. Every roach that steps in takes the spec's damage, and hurt_in_zone hits the ones inside.
func add_zone(id: int, center: Vector2, radius: float, spec: Dictionary) -> void:
	_zone_ids.append(id)
	_zone_x.append(center.x)
	_zone_z.append(center.y)
	_zone_r2.append(radius * radius)
	_zone_specs.append(spec)


func remove_zone(id: int) -> void:
	var at := _zone_ids.find(id)
	if at < 0:
		return
	_zone_ids.remove_at(at)
	_zone_x.remove_at(at)
	_zone_z.remove_at(at)
	_zone_r2.remove_at(at)
	_zone_specs.remove_at(at)
	for i in count:
		if _zone[i] == id:
			_zone[i] = -1


## Damages every living roach standing in the zone right now.
func hurt_in_zone(id: int, spec: Dictionary) -> void:
	for i in count:
		if _zone[i] == id:
			hurt(i, spec)
	_flush_deaths()


## The one way to damage a roach without smacking it. Returns the damage that got through.
func hurt(index: int, spec: Dictionary) -> float:
	if _dying[index] >= 0.0 or not Data.hits(spec, Data.TARGET_ENEMY):
		return 0.0
	var dealt := Data.damage_dealt(spec, _armor[index])
	if dealt <= 0.0:
		return 0.0
	_health[index] -= dealt
	_flash[index] = FLASH_SECONDS
	_tint[index] = spec.get("tint", Color.WHITE)
	if _health[index] <= 0.0:
		_died_now.append(position_of(index))
		_dying[index] = 0.0
		_rank[index] = Data.DEATH_RANK[spec.get("death", "smack")]
		_base[index] = atan2(_dx[index], _dz[index])
		_dx[index] = 0.0
		_dz[index] = 0.0
	return dealt


func is_dying(index: int) -> bool:
	return _dying[index] >= 0.0


## Drops roaches beyond the given amount. Only used by tests and the benchmark.
func truncate(amount: int) -> void:
	count = mini(count, amount)
	if amount == 0:
		corpse_count = 0
		_corpse_layer.visible_instance_count = 0


func position_of(index: int) -> Vector2:
	return Vector2(_buffer[index * STRIDE + 3], _buffer[index * STRIDE + 11])


func _process(delta: float) -> void:
	var start := Time.get_ticks_usec()
	_now += delta
	_spawn_due += _spawn_rate * delta
	var due := int(_spawn_due)
	_spawn_due -= due
	var room := _spawn_cap - count
	if due > 0 and room > 0:
		spawn(mini(due, room))
	_move(delta)
	_flush_deaths()
	multimesh.visible_instance_count = count
	multimesh.buffer = _buffer
	update_usec = Time.get_ticks_usec() - start


func _move(delta: float) -> void:
	# ponytail: scans each blocked area and zone per roach, fine for a few rooms of furniture and a few clouds
	var blocked_size := _blocked.size()
	var has_zones := not _zone_ids.is_empty()
	var crumbs: Array[int] = []
	for i in count:
		var o := i * STRIDE
		if _flash[i] > 0.0:
			_flash[i] = maxf(_flash[i] - delta, 0.0)
			_set_color(i, _tint[i], _flash[i] / FLASH_SECONDS)
		if _dying[i] >= 0.0:
			if _flop(i, delta):
				crumbs.append(i)
			continue
		var inside := false
		if has_zones:
			var zone := _zone_at(_buffer[o + 3], _buffer[o + 11])
			var id := _zone_ids[zone] if zone >= 0 else -1
			inside = zone >= 0
			if id != _zone[i]:
				_zone[i] = id
				if zone >= 0:
					hurt(i, _zone_specs[zone])
					if _dying[i] >= 0.0:
						continue
		var stimulus := _stimulus(i, inside)
		if stimulus != Stimulus.FEAR and _fear_until[i] > 0.0:
			# Fear just ended. Back to a walking pace, and a zone, if it's in one, takes over.
			_fear_until[i] = 0.0
			_turn(i, atan2(_dx[i], _dz[i]) + (0.0 if inside else randf_range(-1.5, 1.5)))
		var step := delta * (ZONE_SLOW if stimulus == Stimulus.ZONE else 1.0)
		var x: float = _buffer[o + 3] + _dx[i] * step
		var z: float = _buffer[o + 11] + _dz[i] * step
		var hit := x < _min_x or x > _max_x or z < _min_z or z > _max_z
		var b := 0
		while b < blocked_size and not hit:
			hit = x > _blocked[b] and x < _blocked[b + 1] and z > _blocked[b + 2] and z < _blocked[b + 3]
			b += 4
		# Only a calm roach keeps out of a zone. Fear doesn't look where it runs, and inside one it's too late.
		if has_zones and not hit and stimulus == Stimulus.WANDER:
			hit = _zone_at(x, z) >= 0
		if hit and not _is_entering(i, x, z):
			if stimulus == Stimulus.FEAR:
				_slide(i, delta)
			else:
				_turn(i, atan2(-_dx[i], -_dz[i]) + randf_range(-1.0, 1.0))
			continue
		_buffer[o + 3] = x
		_buffer[o + 11] = z
		var cycles := minf(sqrt(_dx[i] * _dx[i] + _dz[i] * _dz[i]) * step * GAIT_CYCLES_PER_METER, GAIT_MAX_HZ * delta)
		_buffer[o + 16] = fposmod(_buffer[o + 16] + cycles, 1.0)
		if stimulus == Stimulus.WANDER and _now >= _turn_at[i]:
			_turn(i, atan2(_dx[i], _dz[i]) + randf_range(-1.5, 1.5))
	if not crumbs.is_empty():
		var points := PackedVector2Array()
		for i in range(crumbs.size() - 1, -1, -1):
			points.append(position_of(crumbs[i]))
			_lay_corpse(crumbs[i])
			_remove(crumbs[i])
		_show_corpses()
		settled.emit(points)


## The stimulus that has captured a living roach's movement right now.
func _stimulus(index: int, inside_zone: bool) -> Stimulus:
	if _now < _fear_until[index]:
		return Stimulus.FEAR
	return Stimulus.ZONE if inside_zone else Stimulus.WANDER


## Index of the first zone containing the point, or -1.
func _zone_at(x: float, z: float) -> int:
	for k in _zone_ids.size():
		var dx := x - _zone_x[k]
		var dz := z - _zone_z[k]
		if dx * dx + dz * dz <= _zone_r2[k]:
			return k
	return -1


## A poisoned roach hops onto its back, flails its legs while that slows down, then lies still.
## True once it's done and ready to settle.
func _flop(index: int, delta: float) -> bool:
	var t: float = _dying[index] + delta
	_dying[index] = t
	var flip := smoothstep(0.0, 1.0, t / FLIP_SECONDS)
	var life := clampf(1.0 - (t - FLIP_SECONDS) / FLAIL_SECONDS, 0.0, 1.0)  # 1 until the flailing starts to die down
	var roll := PI * flip
	# A rounded back rocks, and the roach turns a little on it.
	var rocking := sin(t * 11.0 + index) * ROCK * life * flip
	_orient(index, _base[index] + sin(t * 7.0 + index * 2.0) * 0.4 * life * flip, roll + rocking)
	var o := index * STRIDE
	# Pivoting about its middle, it hops up and settles lower, since it's now resting on its back.
	_buffer[o + 7] = BODY_HEIGHT + FLIP_HOP * sin(roll) - FLIP_DROP * (1.0 - cos(roll)) * 0.5
	_buffer[o + 16] = fposmod(_buffer[o + 16] + delta * FLAIL_HZ * (0.2 + 0.8 * life), 1.0)
	_buffer[o + 17] = lerpf(1.0, FLAIL_AMOUNT, flip) * life
	_buffer[o + 3] += cos(t * 23.0 + index) * 0.05 * life * delta
	_buffer[o + 11] += sin(t * 29.0 + index) * 0.05 * life * delta
	return t >= FLIP_SECONDS + FLAIL_SECONDS + STILL_SECONDS


## Copies a still roach into the corpse layer, with its legs stopped and no flash.
func _lay_corpse(index: int) -> void:
	var slot := corpse_count
	if slot >= CORPSE_CAP:
		slot = _corpse_next
		_corpse_next = (_corpse_next + 1) % CORPSE_CAP
	else:
		corpse_count += 1
	var from := index * STRIDE
	var to := slot * STRIDE
	for k in STRIDE:
		_corpse_buffer[to + k] = _buffer[from + k]
	_corpse_buffer[to + 15] = 0.0
	_corpse_buffer[to + 17] = 0.0
	_corpse_rank[slot] = _rank[index]


## A smack that finishes a settled corpse takes it out of the layer, by moving the last one into its place.
func _take_corpse(index: int) -> void:
	corpse_count -= 1
	if index != corpse_count:
		var from := corpse_count * STRIDE
		var to := index * STRIDE
		for k in STRIDE:
			_corpse_buffer[to + k] = _corpse_buffer[from + k]
		_corpse_rank[index] = _corpse_rank[corpse_count]
	_corpse_next = 0 if corpse_count < CORPSE_CAP else _corpse_next % CORPSE_CAP


func _flush_deaths() -> void:
	if not _died_now.is_empty():
		var points := _died_now
		_died_now = PackedVector2Array()
		died.emit(points)


## The instance color is a tint and how much of it to show (roach.gdshader), not the roach's own color.
func _set_color(index: int, color: Color, amount: float) -> void:
	var o := index * STRIDE + 12
	_buffer[o] = color.r
	_buffer[o + 1] = color.g
	_buffer[o + 2] = color.b
	_buffer[o + 3] = amount


## Sends a panicked roach along the wall it ran into, keeping its speed and panic timer.
func _slide(index: int, delta: float) -> void:
	var x: float = _buffer[index * STRIDE + 3]
	var z: float = _buffer[index * STRIDE + 11]
	var dx: float = _dx[index]
	var dz: float = _dz[index]
	var speed := sqrt(dx * dx + dz * dz)
	var hit_x := _is_blocked(x + dx * delta, z)
	var hit_z := _is_blocked(x, z + dz * delta)
	var along_x := hit_z
	if hit_x == hit_z:
		along_x = randf() < 0.5
	# Mostly along the wall, leaning slightly off it. A corner sends it back out along either wall.
	var lean := randf_range(0.1, 0.4)
	if along_x:
		var side := signf(dx) if absf(dx) > speed * 0.05 else (1.0 if randf() < 0.5 else -1.0)
		_head(index, atan2(-side if hit_x else side, -signf(dz) * lean), speed)
	else:
		var side := signf(dz) if absf(dz) > speed * 0.05 else (1.0 if randf() < 0.5 else -1.0)
		_head(index, atan2(-signf(dx) * lean, -side if hit_z else side), speed)


## True for roaches still inside the wall that are walking in from their hole.
func _is_entering(index: int, x: float, z: float) -> bool:
	if x >= _min_x and x <= _max_x and z >= _min_z and z <= _max_z:
		return false
	var dx: float = _dx[index]
	var dz: float = _dz[index]
	return not ((x < _min_x and dx < 0.0) or (x > _max_x and dx > 0.0) or (z < _min_z and dz < 0.0) or (z > _max_z and dz > 0.0))


func _is_blocked(x: float, z: float) -> bool:
	if x < _min_x or x > _max_x or z < _min_z or z > _max_z:
		return true
	for b in range(0, _blocked.size(), 4):
		if x > _blocked[b] and x < _blocked[b + 1] and z > _blocked[b + 2] and z < _blocked[b + 3]:
			return true
	return false


## Picks a new wandering speed and the time of the next turn.
func _turn(index: int, heading: float) -> void:
	_head(index, heading, randf_range(SPEED_MIN, SPEED_MAX))
	_turn_at[index] = _now + randf_range(TURN_DELAY_MIN, TURN_DELAY_MAX)


func _head(index: int, heading: float, speed: float) -> void:
	_orient(index, heading)
	var s := sin(heading)
	var c := cos(heading)
	_dx[index] = s * speed
	_dz[index] = c * speed


## Heading about Y, then a roll about its own forward axis (PI is on its back).
func _orient(index: int, heading: float, roll := 0.0) -> void:
	var k: float = _size[index]
	var s := sin(heading) * k
	var c := cos(heading) * k
	var o := index * STRIDE
	var sr := sin(roll)
	var cr := cos(roll)
	_buffer[o] = c * cr
	_buffer[o + 1] = -c * sr
	_buffer[o + 2] = s
	_buffer[o + 4] = sr * k
	_buffer[o + 5] = cr * k
	_buffer[o + 8] = -s * cr
	_buffer[o + 9] = s * sr
	_buffer[o + 10] = c


func _remove(index: int) -> void:
	count -= 1
	if index == count:
		return
	var from := count * STRIDE
	var to := index * STRIDE
	for k in STRIDE:
		_buffer[to + k] = _buffer[from + k]
	_dx[index] = _dx[count]
	_dz[index] = _dz[count]
	_turn_at[index] = _turn_at[count]
	_health[index] = _health[count]
	_armor[index] = _armor[count]
	_flash[index] = _flash[count]
	_tint[index] = _tint[count]
	_dying[index] = _dying[count]
	_fear_until[index] = _fear_until[count]
	_rank[index] = _rank[count]
	_size[index] = _size[count]
	_base[index] = _base[count]
	_zone[index] = _zone[count]


func _grow(needed: int) -> void:
	if needed <= _capacity:
		return
	_capacity = maxi(_capacity, START_CAPACITY)
	while _capacity < needed:
		_capacity *= 2
	_buffer.resize(_capacity * STRIDE)
	_dx.resize(_capacity)
	_dz.resize(_capacity)
	_turn_at.resize(_capacity)
	_health.resize(_capacity)
	_armor.resize(_capacity)
	_flash.resize(_capacity)
	_tint.resize(_capacity)
	_dying.resize(_capacity)
	_fear_until.resize(_capacity)
	_rank.resize(_capacity)
	_size.resize(_capacity)
	_base.resize(_capacity)
	_zone.resize(_capacity)
	multimesh.instance_count = _capacity


## Tells the roach shader where the poison clouds are, so it can dim the roaches inside them. Each is a Vector4 of
## (x, z, radius, strength), and the shader has room for FOG_CLOUDS of them.
func set_fog(clouds: Array[Vector4]) -> void:
	var packed := PackedVector4Array(clouds)
	packed.resize(FOG_CLOUDS)  # whatever isn't filled in has strength 0
	(multimesh.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter(&"fog_clouds", packed)
