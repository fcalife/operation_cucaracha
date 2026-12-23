extends RefCounted
## Builds the swarm's mesh from the imported roach model: facing +Z like the swarm steers, resting on the floor,
## scaled to size, with a cutout material. The model is only looked at, hits are floor math (see swarm.gd).

const FLOOR_GAP := 0.005  # how far the underside floats above the floor, to keep it from flickering
const SHADER := "res://roach.gdshader"


## "model" is an entry of Data.ROACH.models: file, node, scale, and turn (false if it already faces +Z). The swarm puts roaches body_height above the floor.
static func build(model: Dictionary, body_height: float) -> ArrayMesh:
	var scene: Node = load(model.file).instantiate()
	var source: ArrayMesh = (scene.find_child(model.node, true, false) as MeshInstance3D).mesh
	var arrays := source.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var texture: Texture2D = (source.surface_get_material(0) as BaseMaterial3D).albedo_texture
	scene.free()
	# The model's head points to -Z. A half turn about Y keeps its winding and its handedness.
	var turn := Basis(Vector3.UP, PI if model.get("turn", true) else 0.0)
	var lowest := INF
	for i in verts.size():
		verts[i] = turn * verts[i] * model.scale
		lowest = minf(lowest, verts[i].y)
		normals[i] = turn * normals[i] if normals[i].length_squared() > 0.25 else Vector3.UP
	for i in verts.size():
		verts[i].y += FLOOR_GAP - body_height - lowest
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = null
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := ShaderMaterial.new()
	material.shader = load(SHADER)
	material.set_shader_parameter(&"albedo", texture)
	material.render_priority = 1  # after the poison cloud, which is 0
	mesh.surface_set_material(0, material)
	return mesh
