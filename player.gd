extends Camera3D
## First-person view: mouselook, WASD when can_move is on, and the flip-flop.

## Attacks happen on a surface: origin at the hit, Y pointing out of the surface, and -Z where the toe points.
signal smacked(surface: Transform3D)
signal thrown(surface: Transform3D, charge: float)
signal charged

const LOOK_SENSITIVITY := 0.0025
const MOVE_SPEED := 3.0
const MAX_PITCH := 1.5
const ROOM_LIMIT := 2.7  # ponytail: square bounds, replace with stage collision in milestone 4
const REACH := 100.0
const SURFACE_LIFT := 0.02
const EARLY_CLICK_SECONDS := 0.1  # a click this close to the end of the cooldown still counts

# The swing is only a visual. The smack itself lands on the click, before the flip-flop gets there.
const DROP_SECONDS := 0.033
const IMPACT_SECONDS := 0.05
const REBOUND_SECONDS := 0.05
const RETURN_SECONDS := 0.08
const SETTLE_SECONDS := 0.06
const AIR_SWING_SECONDS := 0.15
const SMACK_LENGTH := 2.3  # flip-flop length when it lands, in attack radiuses
const DROP_HEIGHT := 1.3  # in flip-flop lengths
const DROP_HEIGHT_MAX := 0.5  # of the distance to the surface, so it never starts in the player's face
const DROP_ANGLE := 1.1  # toe raised at the top of the drop
const DROP_STRETCH := 1.3
const SQUASH := Vector3(1.4, 0.3, 1.15)
const STRETCH := Vector3(0.8, 2.5, 0.9)
const PEEL_ANGLE := 0.5
const SETTLE_ANGLE := 0.3
const THROW_SPEED := 26.0
const THROW_SECONDS_MAX := 0.2
const THROW_POWER := Vector2(0.5, 1.5)  # strength of the blast and jolt, at no charge and full charge
const THROW_STRETCH := 1.2  # extra length in flight at full charge
const COIL_ANGLE := 0.8
const COIL_SHIFT := Vector3(-0.06, 0.0, 0.0)
const GLINT_SECONDS := 0.35
const GLINT_SIZE := 0.16
# A full throw leaves a copy stuck where it lands, and a fresh flip-flop comes up into the hand.
const STUCK_LENGTH := 0.64
const STUCK_TURN := 0.4  # turned a little, so it isn't seen edge-on
const STUCK_WALL_RISE := 0.5  # on walls, how far the heel rises above the line of the throw
const STUCK_WALL_TURN := 0.3  # and how far it points towards the throwing hand
const STUCK_DEPTH := 0.25  # share of its length from the center to the surface, so a quarter is buried
const STUCK_SECONDS := 4.0
const QUIVER_SECONDS := 0.5
const QUIVER_ANGLE := 0.35
const REDRAW_DELAY := 0.1
const REDRAW_SECONDS := 0.15
const TREMBLE := 0.006
const WOBBLE := 0.17  # how far the reticle strays at full charge, in meters
const WOBBLE_SPEED_MIN := 5.0
const WOBBLE_SPEED_MAX := 16.0
const DIRT_SPEED := 1.5  # per second, so a big batch of kills spreads over a moment
const JOLT := 0.03
const JOLT_SECONDS := 0.1
# The Bug Spray, in the left hand: up from below, tipped forward, a press, then away again.
const SPRAY_RAISE := 0.12
const SPRAY_PRESS := 0.3
const SPRAY_LOWER := 0.15
const CAN_HAND := Vector3(-0.23, -0.13, -0.45)
const CAN_AWAY := Vector3(-0.42, -0.62, -0.3)
const CAN_TIP := Vector3(-0.45, 0.0, -0.22)  # pitch, yaw and roll of the can when sprayed, in radians
const JET_PARTICLES := 28
const JET_LIFE := 0.5

@export var can_move := true

## How dirty the flip-flop should look, 0 to 1. It gets there gradually.
var dirt := 0.0
var smack_radius := 0.35
var smack_cooldown := 0.3
var charge_seconds := 2.0
var throw_radius_spread := Vector2.ZERO  # added to the smack radius, at no charge and full charge

var _dirt_shown := 0.0
var _cooldown := 0.0
var _click_left := 0.0
var _charge := -1.0  # 0 to 1 while charging a throw, -1 otherwise
var _wobble_phase := 0.0
var _swing_time := INF
var _swing_hits := false
var _swing_to := Transform3D.IDENTITY
var _swing_radius := 0.0
var _travel_seconds := DROP_SECONDS
var _is_throw := false
var _is_in_flight := false
var _throw_from := Vector3.ZERO
var _throw_charge := 0.0
var _glint_time := INF

const FlipflopLook = preload("res://flipflop_look.gd")
const SprayCanLook = preload("res://spraycan_look.gd")
const Data = preload("res://data.gd")

@onready var _flipflop: MeshInstance3D = FlipflopLook.setup($Flipflop)
@onready var _reticle: MeshInstance3D = $Reticle
@onready var _flipflop_rest := _flipflop.transform
@onready var _flipflop_length := _flipflop.mesh.get_aabb().size.z
@onready var _glint: MeshInstance3D = $Glint
@onready var _can := SprayCanLook.make(self)
@onready var _jet := _make_jet()
var _spray_time := INF


func look(relative: Vector2) -> void:
	rotation.y -= relative.x * LOOK_SENSITIVITY
	rotation.x = clampf(rotation.x - relative.y * LOOK_SENSITIVITY, -MAX_PITCH, MAX_PITCH)


## The surface in a direction, as a Transform3D like the one attacks use. Null when nothing is there.
func surface_at(direction: Vector3) -> Variant:
	var query := PhysicsRayQueryParameters3D.create(global_position, global_position + direction * REACH, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return null
	var normal: Vector3 = hit.normal
	# The toe points away from the player on floors and ceilings, and mostly up on walls.
	var toe := (direction + Vector3.UP * 2.0 + global_basis.y * 0.01).slide(normal).normalized()
	return Transform3D(Basis(normal.cross(-toe), normal, -toe), hit.position)


## The surface under the crosshair, or where the charge makes it stray.
func aim() -> Variant:
	var surface: Variant = surface_at(-global_basis.z)
	if surface == null or _charge < 0.0:
		return surface
	return surface_at(global_position.direction_to(surface * _wobble()))


func _process(delta: float) -> void:
	_swing_time += delta
	_show_dirt(delta)
	if can_move:
		_walk(delta)
	var surface: Variant = aim()
	_reticle.visible = surface != null
	if surface != null:
		var radius := smack_radius if _charge < 0.0 else throw_radius(_charge)
		# A sphere has no direction, so it stays calm where surfaces meet at an angle.
		_reticle.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * radius), surface.origin)
	_update_attack(delta, Input.is_action_just_pressed(&"fire") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, surface)
	# A tap can start and end within one frame, so a fresh press counts as held.
	_update_throw(delta, Input.is_action_pressed(&"special_fire") or Input.is_action_just_pressed(&"special_fire"), surface)
	_animate_swing()
	_animate_glint(delta)
	_animate_spray(delta)


func _show_dirt(delta: float) -> void:
	if _dirt_shown != dirt:
		_dirt_shown = move_toward(_dirt_shown, dirt, delta * DIRT_SPEED)
		(_flipflop.material_override as ShaderMaterial).set_shader_parameter(&"dirt", _dirt_shown)


func _walk(delta: float) -> void:
	var input := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	position += Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, rotation.y) * MOVE_SPEED * delta
	position.x = clampf(position.x, -ROOM_LIMIT, ROOM_LIMIT)
	position.z = clampf(position.z, -ROOM_LIMIT, ROOM_LIMIT)


func _notification(what: int) -> void:
	# Pausing drops the charge, or the throw would go off on its own when the day resumes.
	if what == NOTIFICATION_DISABLED:
		_charge = -1.0


## 0 to 1 while charging a throw, -1 otherwise.
func charge_level() -> float:
	return _charge


func throw_radius(charge: float) -> float:
	return smack_radius + lerpf(throw_radius_spread.x, throw_radius_spread.y, charge)


func throw_power(charge: float) -> float:
	return lerpf(THROW_POWER.x, THROW_POWER.y, charge)


func _update_attack(delta: float, clicked: bool, surface: Variant) -> void:
	_cooldown -= delta
	_click_left -= delta
	if clicked:
		_click_left = EARLY_CLICK_SECONDS
	if _click_left > 0.0 and _cooldown <= 0.0 and _charge < 0.0:
		_click_left = 0.0
		_swing(surface)


func _update_throw(delta: float, held: bool, surface: Variant) -> void:
	if _is_in_flight and _swing_time >= _travel_seconds:
		_is_in_flight = false
		if _throw_charge >= 1.0:
			_leave_stuck_copy()
		thrown.emit(_swing_to, _throw_charge)
	if _charge < 0.0:
		if held and _cooldown <= 0.0:
			_charge = 0.0
	elif held:
		var was_full := _charge >= 1.0
		_charge = minf(_charge + delta / charge_seconds, 1.0)
		if _charge >= 1.0 and not was_full:
			_glint_time = 0.0
			charged.emit()
		_wobble_phase += delta * lerpf(WOBBLE_SPEED_MIN, WOBBLE_SPEED_MAX, _charge)
	else:
		_throw(surface)


## Lands where the wobbling reticle is. The hit waits for the flip-flop to get there.
func _throw(surface: Variant) -> void:
	var charge := _charge
	_charge = -1.0
	if surface == null:
		_swing(null)
		return
	_throw_charge = charge
	_throw_from = _flipflop.global_position
	_swing_to = surface
	_swing_radius = throw_radius(charge)
	_swing_time = 0.0
	_swing_hits = true
	_is_throw = true
	_is_in_flight = true
	_travel_seconds = minf(_throw_from.distance_to(_swing_to.origin) / THROW_SPEED, THROW_SECONDS_MAX)
	_cooldown = _travel_seconds + smack_cooldown


## How far the reticle strays along the surface, further and faster as the charge builds.
func _wobble() -> Vector3:
	var p := _wobble_phase
	return Vector3(sin(p) + 0.5 * sin(2.3 * p + 1.0), 0.0, cos(1.3 * p) + 0.5 * sin(3.1 * p)) / 1.5 * WOBBLE * _charge


func _swing(surface: Variant) -> void:
	_cooldown = smack_cooldown
	_is_throw = false
	_travel_seconds = DROP_SECONDS
	_swing_radius = smack_radius
	_swing_time = 0.0
	_swing_hits = surface != null
	if surface == null:
		return
	_swing_to = surface
	smacked.emit(_swing_to)


func _animate_swing() -> void:
	var time := _swing_time
	v_offset = 0.0
	if not _swing_hits:
		_flipflop.transform = _hand_pose(-1.2 * _arc(time / AIR_SWING_SECONDS))
		return
	if time < _travel_seconds:
		_flipflop.global_transform = _flight_pose(time / _travel_seconds) if _is_throw else _drop_pose(time / _travel_seconds)
		return
	time -= _travel_seconds
	v_offset = -JOLT * (throw_power(_throw_charge) if _is_throw else 1.0) * maxf(1.0 - time / JOLT_SECONDS, 0.0)
	if _is_throw and _throw_charge >= 1.0:
		var raised := ease(clampf((time - REDRAW_DELAY) / REDRAW_SECONDS, 0.0, 1.0), 0.4)
		_flipflop.transform = _hand_pose(0.0).translated(Vector3.DOWN * 0.5 * (1.0 - raised))
		return
	if time < IMPACT_SECONDS + REBOUND_SECONDS:
		_flipflop.global_transform = _landed_pose(maxf(time - IMPACT_SECONDS, 0.0) / REBOUND_SECONDS)
		return
	time -= IMPACT_SECONDS + REBOUND_SECONDS
	if time < RETURN_SECONDS:
		_flipflop.global_transform = _landed_pose(1.0).interpolate_with(global_transform * _hand_pose(0.0), ease(time / RETURN_SECONDS, 0.5))
		return
	_flipflop.transform = _hand_pose(SETTLE_ANGLE * _arc((time - RETURN_SECONDS) / SETTLE_SECONDS))


## In the hand, in camera space, tipped by an angle. Charging bends it back from the heel, trembling.
func _hand_pose(pitch: float) -> Transform3D:
	var pose := _flipflop_rest.rotated_local(Vector3.RIGHT, pitch)
	if _charge <= 0.0:
		return pose
	var heel := Vector3(0.0, 0.0, _flipflop_length * 0.5)
	var tremble := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * TREMBLE * _charge
	# Bends fast at first and slower near the end, like a spring resisting.
	var coil := ease(_charge, 0.5)
	return pose.translated_local(heel).rotated_local(Vector3.RIGHT, COIL_ANGLE * coil).translated_local(-heel).translated(COIL_SHIFT * coil + tremble)


## Thrown flat and toe first, in a straight line from the hand, stretching more with a stronger throw.
func _flight_pose(progress: float) -> Transform3D:
	var path := _swing_to.origin - _throw_from
	var up := Vector3.UP if absf(path.normalized().y) < 0.99 else global_basis.y
	var size := lerpf(1.0, STUCK_LENGTH / _flipflop_length if _throw_charge >= 1.0 else _landed_scale(), progress)
	var shape := Vector3(size, size, size * (1.0 + THROW_STRETCH * _throw_charge))
	return Transform3D(Basis.looking_at(path, up) * Basis.from_scale(shape), _throw_from + path * progress)


## Coming down on the surface, hinged at the heel and smeared along the way. It starts in the air, not in the hand.
func _drop_pose(progress: float) -> Transform3D:
	var size := _flipflop.mesh.get_aabb().size * _landed_scale()
	var start := minf(size.z * DROP_HEIGHT, global_position.distance_to(_swing_to.origin) * DROP_HEIGHT_MAX)
	var angle := DROP_ANGLE * (1.0 - progress)
	var top := start * lerpf(1.0, 0.4, progress)
	var bottom := start * lerpf(0.35, 0.0, minf(progress * 2.0, 1.0))
	var height := size.z * sin(angle) + size.y * cos(angle)
	var stretch := maxf((top - bottom) / height, DROP_STRETCH)
	var turn := Basis(Vector3.RIGHT, angle) * Basis.from_scale(Vector3.ONE * _landed_scale())
	var hinge := size.z * 0.5 * (1.0 - cos(angle))
	var pose := Transform3D(Basis.from_scale(Vector3(1.0, stretch, 1.0)) * turn, Vector3(0.0, bottom + height * stretch * 0.5, hinge))
	return _lifted(_swing_to, SURFACE_LIFT * 2.0) * pose


## On the surface at full size: flattened at 0, then springing up with the toe raised by 1.
func _landed_pose(rebound: float) -> Transform3D:
	var amount := ease(rebound, 0.5)
	var angle := PEEL_ANGLE * amount
	var shape := SQUASH.lerp(STRETCH, amount) * _landed_scale()
	var size := _flipflop.mesh.get_aabb().size * shape
	var lift := (sin(angle) * size.z + cos(angle) * size.y) * 0.5
	var pose := Transform3D(Basis(Vector3.RIGHT, angle) * Basis.from_scale(shape), Vector3.UP * lift)
	return _lifted(_swing_to, SURFACE_LIFT * 2.0) * pose


## Only a visual, standing where the full throw landed. It quivers, stays a few seconds and shrinks away.
func _leave_stuck_copy() -> void:
	var copy: MeshInstance3D = _flipflop.duplicate()
	get_parent().add_child(copy)
	copy.material_override = _flipflop.material_override.duplicate()  # stays as dirty as it was when thrown
	copy.add_to_group(&"stuck")
	copy.set_meta(&"at", _swing_to.origin)
	var direction := global_position.direction_to(_swing_to.origin)
	var rest: Basis
	if absf(_swing_to.basis.y.y) < 0.7:
		# On walls the heel points back along the throw, raised enough to show the sole, like a thrown knife.
		rest = Basis.looking_at(direction) * Basis(Vector3.UP, STUCK_WALL_TURN) * Basis(Vector3.RIGHT, -STUCK_WALL_RISE)
	else:
		# Leans so that the player sees its broad face, however steeply they look at the surface.
		var view := asin(minf(absf(direction.dot(_swing_to.basis.y)), 1.0))
		var angle := clampf(view + 0.65 if view < 0.75 else view - 0.75, 0.45, 1.3)
		rest = _swing_to.basis * Basis(Vector3.UP, STUCK_TURN) * Basis(Vector3.RIGHT, -angle)
	_pose_stuck(0.0, copy, _swing_to.origin, rest)
	var life := copy.create_tween()
	life.tween_method(_pose_stuck.bind(copy, _swing_to.origin, rest), 0.0, 1.0, QUIVER_SECONDS)
	life.tween_interval(STUCK_SECONDS - QUIVER_SECONDS)
	life.tween_property(copy, ^"scale", Vector3.ONE * 0.01, 0.2)
	life.tween_callback(copy.queue_free)


func _pose_stuck(progress: float, copy: MeshInstance3D, at: Vector3, rest: Basis) -> void:
	var fade := (1.0 - progress) * (1.0 - progress)
	var turn := rest * Basis(Vector3.RIGHT, QUIVER_ANGLE * fade * sin(progress * 40.0))
	var size := Basis.from_scale(Vector3.ONE * STUCK_LENGTH / _flipflop_length)
	copy.global_transform = Transform3D(turn * size, at + turn.z * STUCK_LENGTH * STUCK_DEPTH)


## A star that flashes at the toe when the throw is fully charged.
func _animate_glint(delta: float) -> void:
	_glint_time += delta
	_glint.visible = _glint_time < GLINT_SECONDS and _charge >= 0.0
	if _glint.visible:
		var progress := _glint_time / GLINT_SECONDS
		_glint.position = _flipflop.transform * Vector3(0.0, 0.0, -_flipflop_length * 0.5)
		_glint.rotation = Vector3(0.0, 0.0, progress * 1.5)
		_glint.scale = Vector3.ONE * maxf(GLINT_SIZE * _arc(ease(progress, 0.6)), 0.001)


func _lifted(surface: Transform3D, height: float) -> Transform3D:
	return surface.translated_local(Vector3.UP * height)


## Grows with the attack, but never smaller than it is in the hand.
func _landed_scale() -> float:
	return maxf(_swing_radius * SMACK_LENGTH / _flipflop_length, 1.0)


## Rises from 0 to 1 and back over a progress of 0 to 1, and stays at 0 after that.
func _arc(progress: float) -> float:
	return sin(minf(progress, 1.0) * PI)


## The left hand brings the Bug Spray up, presses it, and lowers it again, with a puff of mist from the nozzle.
func show_spray() -> void:
	_spray_time = 0.0


## For the loading screen: draws the can and its jet once, so nothing compiles on the first spray.
func warm_up(on: bool) -> void:
	_spray_time = SPRAY_RAISE + 0.1 if on else INF
	_animate_spray(0.0)
	if not on:  # the animation does nothing once it's over, so hide everything here
		_can.visible = false
		_jet.visible = false


## The jet of gas from the nozzle: a quad per particle in one MultiMesh, see spray_jet.gdshader.
func _make_jet() -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = JET_PARTICLES
	for i in JET_PARTICLES:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		multimesh.set_instance_custom_data(i, Color((i + 1.0) / (JET_PARTICLES + 1.0), 0.0, 0.0, 0.0))
	var material := ShaderMaterial.new()
	material.shader = load("res://spray_jet.gdshader")
	material.set_shader_parameter(&"tiles", load("res://assets/effects/flecks.png"))
	material.set_shader_parameter(&"tint", Data.SPRAY.body_from.lerp(Data.SPRAY.body_to, 0.5))
	material.set_shader_parameter(&"press", SPRAY_PRESS)
	var jet := MultiMeshInstance3D.new()
	jet.multimesh = multimesh
	jet.material_override = material
	jet.extra_cull_margin = 2.0  # the shader moves them, so the mesh bounds are wrong
	jet.visible = false
	add_child(jet)
	return jet


func _animate_spray(delta: float) -> void:
	if _spray_time == INF:
		return
	_spray_time += delta
	var can_total := SPRAY_RAISE + SPRAY_PRESS + SPRAY_LOWER
	var pressing := _spray_time - SPRAY_RAISE
	_can.visible = _spray_time < can_total
	_jet.visible = pressing < SPRAY_PRESS + JET_LIFE
	if not _jet.visible:
		_spray_time = INF
		return
	var material := _jet.material_override as ShaderMaterial
	material.set_shader_parameter(&"elapsed", pressing)
	if not _can.visible:
		return
	var up := ease(clampf(_spray_time / SPRAY_RAISE, 0.0, 1.0), 0.4) * (1.0 - ease(clampf((_spray_time - SPRAY_RAISE - SPRAY_PRESS) / SPRAY_LOWER, 0.0, 1.0), 2.0))
	var shove := 0.0
	if pressing > 0.0 and pressing < SPRAY_PRESS:
		shove = 0.012 * sin(pressing * 70.0)  # the hand shakes while spraying
	var tip := Basis.from_euler(CAN_TIP * up, EULER_ORDER_YXZ)
	_can.transform = Transform3D(tip, CAN_AWAY.lerp(CAN_HAND, up) + Vector3(shove, shove * 0.5, 0.0))
	if pressing < SPRAY_PRESS:  # after that the jet stays where it was, and the can leaves
		material.set_shader_parameter(&"nozzle", _can.transform * SprayCanLook.NOZZLE)
