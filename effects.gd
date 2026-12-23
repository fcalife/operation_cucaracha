extends MultiMeshInstance3D
## All particles and splats in a stage, in one draw call. Each weapon in data.gd lists the layers to play.
##
## Particles are written once at birth and effects.gdshader moves them, so live ones cost no CPU time.
## Splats last the whole day and have their own slots, so short-lived bits never replace them.
##
## Layer fields: count per point, speed and lift (min, max), spread in radians around the direction away
## from the origin, offset from the point, gravity, drag, life (min, max), size, spin and color.
## The optional vary makes whole bursts differ: 0.4 is up to 40% weaker or stronger, and up to 0.4 radians to a side.
## A layer with "splat" set stays on the floor for the day and only uses count, size, offset, color and vary.

const STRIDE := 20
const SPLAT_MAX := 1024
const BIT_MAX := 2048
const BITS_PER_PLAY := 600
const START_HEIGHT := 0.04
const SPLAT_HEIGHT := 0.006
const FOREVER := 1.0e9

var _buffer := PackedFloat32Array()
var _now := 0.0
var _next_splat := 0
var _next_bit := 0
var _is_dirty := false

@onready var _material: ShaderMaterial = multimesh.mesh.surface_get_material(0)


func _ready() -> void:
	multimesh.instance_count = SPLAT_MAX + BIT_MAX
	_buffer.resize(multimesh.instance_count * STRIDE)
	multimesh.buffer = _buffer


func _process(delta: float) -> void:
	_now += delta
	_material.set_shader_parameter(&"now", _now)
	if _is_dirty:
		multimesh.buffer = _buffer
		_is_dirty = false


## Plays layers at each floor point, thrown away from the origin. Big batches share a budget, with fewer bits each.
## Power multiplies how many bits there are and how high they fly.
## Points are on the floor unless a surface is given. Then they're in its plane, and bits fly out of it.
func play(layers: Array, points: PackedVector2Array, origin: Vector2, delay := 0.0, size_scale := 1.0, power_scale := 1.0, surface := Transform3D.IDENTITY) -> void:
	if points.is_empty():
		return
	var bits := 0.0
	var splats := 0.0
	for layer: Dictionary in layers:
		if layer.has("splat"):
			splats += layer.count
		else:
			bits += layer.count * power_scale
	var bit_share := minf(1.0, BITS_PER_PLAY / maxf(bits * points.size(), 1.0))
	var splat_share := minf(1.0, SPLAT_MAX / maxf(splats * points.size(), 1.0))
	# One roll per point, shared by its layers, so a strong burst is strong in blood, gore and puddle alike.
	var rolls := PackedVector2Array()
	for i in points.size():
		rolls.append(Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)))
	for layer: Dictionary in layers:
		if layer.has("splat"):
			_play_splats(layer, points, rolls, splat_share, _now + delay)
		else:
			_play_bits(layer, points, rolls, origin, bit_share, _now + delay, size_scale, power_scale, surface)
	_is_dirty = true


func _play_bits(layer: Dictionary, points: PackedVector2Array, rolls: PackedVector2Array, origin: Vector2, share: float, birth: float, size_scale: float, power_scale: float, surface: Transform3D) -> void:
	var per_point: float = layer.count * share * power_scale
	var speed: Vector2 = layer.speed * size_scale
	var lift: Vector2 = layer.lift * power_scale
	var life: Vector2 = layer.life
	var spread: float = layer.spread
	var offset: float = layer.offset * size_scale
	var gravity: float = layer.gravity
	var drag: float = layer.drag
	var size: Vector3 = layer.size * size_scale
	var spin: float = layer.spin
	var color: Color = layer.color
	var vary: float = layer.get("vary", 0.0)
	var owed := randf()
	for i in points.size():
		var point := points[i]
		var power := 1.0 + rolls[i].x * vary
		owed += per_point * power
		var amount := int(owed)
		owed -= amount
		if amount == 0:
			continue
		var away := point - origin
		var is_ring := away.length_squared() < 0.0025
		var heading := away.angle() + rolls[i].y * vary
		for k in amount:
			# At the origin there's no direction to be thrown in, so it bursts evenly all around.
			var angle := TAU * (k + randf()) / amount if is_ring else heading + randf_range(-spread, spread)
			var x := cos(angle)
			var z := sin(angle)
			var push := randf_range(speed.x, speed.y) * power
			_write(SPLAT_MAX + _next_bit, surface * Vector3(point.x + x * offset, START_HEIGHT, point.y + z * offset), surface.basis * Vector3(x * push, randf_range(lift.x, lift.y) * power, z * push), birth, randf_range(life.x, life.y), gravity, drag, size * randf_range(0.6, 1.4), spin, color)
			_next_bit = (_next_bit + 1) % BIT_MAX


func _play_splats(layer: Dictionary, points: PackedVector2Array, rolls: PackedVector2Array, share: float, birth: float) -> void:
	var per_point: float = layer.count * share
	var offset: float = layer.offset
	var size: Vector3 = layer.size
	var color: Color = layer.color
	var vary: float = layer.get("vary", 0.0)
	var owed := randf()
	for i in points.size():
		var point := points[i]
		var power := 1.0 + rolls[i].x * vary
		owed += per_point
		var amount := int(owed)
		owed -= amount
		for k in amount:
			var at := point + Vector2.from_angle(randf() * TAU) * randf() * offset
			# Slightly different heights keep overlapping splats from flickering.
			_write(_next_splat, Vector3(at.x, SPLAT_HEIGHT + randf() * 0.006, at.y), Vector3.ZERO, birth, FOREVER, 0.0, 0.0, size * Vector3(randf_range(0.7, 1.4) * power, 1.0, randf_range(0.7, 1.4) * power), 0.0, color)
			_next_splat = (_next_splat + 1) % SPLAT_MAX


## Columns of the shader's MODEL_MATRIX: velocity, then (birth, life, gravity), then (drag, unused, unused), then position.
## Birth goes there because colors and custom data only have half precision in the Compatibility renderer.
func _write(index: int, at: Vector3, velocity: Vector3, birth: float, life: float, gravity: float, drag: float, size: Vector3, spin: float, color: Color) -> void:
	var o := index * STRIDE
	_buffer[o] = velocity.x
	_buffer[o + 1] = birth
	_buffer[o + 2] = drag
	_buffer[o + 3] = at.x
	_buffer[o + 4] = velocity.y
	_buffer[o + 5] = life
	_buffer[o + 7] = at.y
	_buffer[o + 8] = velocity.z
	_buffer[o + 9] = gravity
	_buffer[o + 11] = at.z
	_buffer[o + 12] = color.r
	_buffer[o + 13] = color.g
	_buffer[o + 14] = color.b
	_buffer[o + 15] = 1.0
	_buffer[o + 16] = size.x
	_buffer[o + 17] = size.y
	_buffer[o + 18] = size.z
	_buffer[o + 19] = spin
