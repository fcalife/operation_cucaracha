extends RigidBody3D
## Furniture and other things that break when attacked. They're back the next day.
## Turn on freeze for furniture that stands still and blocks roaches. Anything else rests on what's
## below it, and falls when that breaks. The meshes directly under it make up its solid shape.

const Data = preload("res://data.gd")
const TOUCH := 0.03
const SHAKE := 0.04
const REACT_SECONDS := 0.25
const FLASH := Vector2(0.6, 0.2)  # of the reaction left when the flash starts fading, and when it's gone

@export var health := 1.0
@export var armor := 0.0

var meshes: Array[MeshInstance3D] = []
var _rest: Array[Vector3] = []
var _flash := StandardMaterial3D.new()


func _ready() -> void:
	# ponytail: loose props never sleep, so they need no waking when their support breaks. Fine for dozens, not hundreds.
	can_sleep = false
	_flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	collision_mask = 3  # the stage and debris
	disable_mode = DISABLE_MODE_KEEP_ACTIVE if freeze else DISABLE_MODE_MAKE_STATIC
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", false, false):
		meshes.append(mesh)
		_rest.append(mesh.position)
		var box := mesh.mesh.get_aabb()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = box.size
		shape.transform = mesh.transform.translated_local(box.get_center())
		add_child(shape)


## True for points on its surface or inside it.
func is_touching(point: Vector3) -> bool:
	for mesh in meshes:
		if mesh.mesh.get_aabb().grow(TOUCH).has_point(mesh.global_transform.affine_inverse() * point):
			return true
	return false


## Returns the damage that got past its armor, and only reacts if there was any. It's broken once its health is 0.
func take_damage(damage: float, pierce := false) -> float:
	var dealt := Data.damage_past_armor(damage, 0.0 if pierce else armor)
	health = maxf(health - dealt, 0.0)
	if dealt > 0.0:
		_react(1.0)
		create_tween().tween_method(_react, 1.0, 0.0, REACT_SECONDS)
	return dealt


## Like take_damage, for a damage spec. Specs that don't target props do nothing.
func take_hit(spec: Dictionary) -> float:
	if not Data.hits(spec, Data.TARGET_PROP):
		return 0.0
	return take_damage(spec.amount, spec.get("pierce", false))


## The floor it covers.
func footprint() -> Rect2:
	var box := meshes[0].global_transform * meshes[0].mesh.get_aabb()
	for mesh in meshes:
		box = box.merge(mesh.global_transform * mesh.mesh.get_aabb())
	return Rect2(box.position.x, box.position.z, box.size.x, box.size.z)


func color() -> Color:
	return (meshes[0].get_active_material(0) as BaseMaterial3D).albedo_color


## Shakes and flashes white, from 1 right after the hit to 0.
func _react(amount: float) -> void:
	_flash.albedo_color.a = clampf(inverse_lerp(FLASH.y, FLASH.x, amount), 0.0, 1.0)
	var offset := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * SHAKE * amount
	for i in meshes.size():
		meshes[i].position = _rest[i] + offset
		meshes[i].material_overlay = _flash if _flash.albedo_color.a > 0.0 else null
