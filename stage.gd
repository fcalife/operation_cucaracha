extends Node3D
## A stage's geometry and rules. Floor areas are Rect2 in x and z.

const CHUNK := 0.36  # rough size of the pieces props break into
const CHUNK_GAP := 0.75  # pieces are this much smaller than the space they came from, so they tumble freely
const CHUNK_SPEED := Vector2(1.5, 4.0)
const CHUNK_LIFT := Vector2(1.5, 4.0)
const CHUNK_SPIN := 10.0
const DEBRIS_LAYER := 2  # attacks go through it
const DEBRIS_SECONDS := Vector2(2.5, 4.0)

@export var bounds := Rect2(-2.9, -2.9, 5.8, 5.8)
@export var blocked: Array[Rect2] = []
@export var player_can_move := false
@export var spawn_rate := 2.0
@export var spawn_cap := 25
@export var start_count := 6

@onready var player_start: Marker3D = $PlayerStart
@onready var _nests: Node3D = $Nests
@onready var _props: Node3D = $Props

var _chunk_mesh := BoxMesh.new()


## Gives every mesh in the stage a solid surface to aim at, except the nests. Props make their own.
func _ready() -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if _nests.is_ancestor_of(mesh) or _props.is_ancestor_of(mesh):
			continue
		var shape := CollisionShape3D.new()
		shape.shape = mesh.mesh.create_trimesh_shape()
		var body := StaticBody3D.new()
		# Pausing disables the stage, which would otherwise take its surfaces away for a moment on resume.
		body.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
		body.add_child(shape)
		mesh.add_child(body)


## Where roaches come out. Each nest's +Z axis points into the room.
func nests() -> Array[Transform3D]:
	var transforms: Array[Transform3D] = []
	for nest: Node3D in _nests.get_children():
		transforms.append(nest.transform)
	return transforms


func props() -> Array[Node]:
	return _props.get_children()


## Floor that roaches can't walk on: the stage's own areas, and furniture that still stands.
func blocked_areas() -> Array[Rect2]:
	var areas := blocked.duplicate()
	for prop in props():
		if prop.freeze:
			areas.append(prop.footprint())
	return areas


## Replaces a prop with pieces of it, thrown away from a point. Returns where the pieces started on the floor plan.
func break_prop(prop: RigidBody3D, from: Vector3) -> PackedVector2Array:
	var points := PackedVector2Array()
	for mesh: MeshInstance3D in prop.meshes:
		for piece in _cut(mesh.mesh.get_aabb()):
			var pose := mesh.global_transform * piece
			var push := from.direction_to(pose.origin) * randf_range(CHUNK_SPEED.x, CHUNK_SPEED.y)
			add_debris(_chunk_mesh, pose, push + Vector3.UP * randf_range(CHUNK_LIFT.x, CHUNK_LIFT.y), mesh.get_active_material(0))
			points.append(Vector2(pose.origin.x, pose.origin.z))
	_props.remove_child(prop)
	prop.queue_free()
	return points


## A loose piece that tumbles, lies around for a few seconds and shrinks away. Only a visual, nothing can hit it.
func add_debris(mesh: Mesh, pose: Transform3D, velocity: Vector3, material: Material = null) -> void:
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	visual.scale = pose.basis.get_scale()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = mesh.get_aabb().size * visual.scale
	var body := RigidBody3D.new()
	body.collision_layer = DEBRIS_LAYER
	body.collision_mask = 1 | DEBRIS_LAYER
	body.disable_mode = CollisionObject3D.DISABLE_MODE_MAKE_STATIC
	body.add_child(visual)
	body.add_child(shape)
	body.transform = pose.orthonormalized()
	body.linear_velocity = velocity
	body.angular_velocity = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * CHUNK_SPIN
	add_child(body)
	var life := body.create_tween()
	life.tween_interval(randf_range(DEBRIS_SECONDS.x, DEBRIS_SECONDS.y))
	life.tween_property(visual, ^"scale", Vector3.ONE * 0.01, 0.2)
	life.tween_callback(body.queue_free)


## Splits a box into uneven smaller ones, each as a pose for a 1 m cube.
func _cut(box: AABB) -> Array[Transform3D]:
	var cuts: Array[PackedFloat32Array] = []
	for axis in 3:
		var amount := maxi(roundi(box.size[axis] / CHUNK), 2 if axis == box.get_longest_axis_index() else 1)
		var edges := PackedFloat32Array([0.0])
		for i in range(1, amount):
			edges.append((i + randf_range(-0.25, 0.25)) / amount)
		edges.append(1.0)
		cuts.append(edges)
	var pieces: Array[Transform3D] = []
	for x in cuts[0].size() - 1:
		for y in cuts[1].size() - 1:
			for z in cuts[2].size() - 1:
				var start := Vector3(cuts[0][x], cuts[1][y], cuts[2][z])
				var end := Vector3(cuts[0][x + 1], cuts[1][y + 1], cuts[2][z + 1])
				pieces.append(Transform3D(Basis.from_scale((end - start) * box.size * CHUNK_GAP), box.position + (start + end) * 0.5 * box.size))
	return pieces
