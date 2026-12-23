extends RefCounted
## The Bug Spray can's model and material (spraycan.gdshader). Made by tools/make_spraycan.py.
## Used in the player's left hand, and later for the unlock ceremony.

const MODEL := "res://assets/spraycan/spraycan.gltf"
const ATLAS := "res://assets/spraycan/spraycan_atlas.png"
const SHADER := "res://spraycan.gdshader"
## The tip of the spout, in the can's own space.
const NOZZLE := Vector3(0.0, 0.1, -0.039)


## A hidden can, a child of the parent.
static func make(parent: Node3D) -> MeshInstance3D:
	var scene: Node = load(MODEL).instantiate()
	var source: ArrayMesh = (scene.find_child("spraycan", true, false) as MeshInstance3D).mesh
	scene.free()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source.surface_get_arrays(0))
	var can := MeshInstance3D.new()
	can.mesh = mesh
	var material := ShaderMaterial.new()
	material.shader = load(SHADER)
	material.set_shader_parameter(&"albedo", load(ATLAS))
	can.material_override = material
	can.visible = false
	parent.add_child(can)
	return can
