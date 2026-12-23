extends RefCounted
## Gives the player's flip-flop its model and its material (flipflop.gdshader). Made by tools/make_flipflop.py.

const MODEL := "res://assets/flipflop/flipflop.gltf"
const ATLAS := "res://assets/flipflop/flipflop_atlas.png"
const BLOOD := "res://assets/flipflop/flipflop_blood.png"
const MASK := "res://assets/flipflop/flipflop_dirt_mask.png"
const SHADER := "res://flipflop.gdshader"


## Replaces the node's mesh and gives it a fresh material. Returns the node.
static func setup(node: MeshInstance3D) -> MeshInstance3D:
	var scene: Node = load(MODEL).instantiate()
	var source: ArrayMesh = (scene.find_child("flipflop", true, false) as MeshInstance3D).mesh
	scene.free()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source.surface_get_arrays(0))
	node.mesh = mesh
	var material := ShaderMaterial.new()
	material.shader = load(SHADER)
	material.set_shader_parameter(&"albedo", load(ATLAS))
	material.set_shader_parameter(&"blood", load(BLOOD))
	material.set_shader_parameter(&"dirt_mask", evened_mask(load(MASK)))
	material.set_shader_parameter(&"splotch_offset", Vector2(randf(), randf()))  # a different spread of splotches each day
	node.material_override = material
	return node


## Spreads the mask's values evenly over 0 to 1, with ties broken at random, so that a dirt amount of 0.3 covers
## 30% of the picture however the artist painted it. Dirt then grows steadily, from the darkest places first.
static func evened_mask(source: Texture2D) -> ImageTexture:
	var image := source.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_L8)
	var data := image.get_data()
	var counts := PackedInt32Array()
	counts.resize(256)
	for value in data:
		counts[value] += 1
	var below := PackedInt32Array()
	below.resize(256)
	var running := 0
	for v in 256:
		below[v] = running
		running += counts[v]
	var total := float(maxi(data.size(), 1))
	var out := PackedByteArray()
	out.resize(data.size())
	for i in data.size():
		var v := data[i]
		out[i] = clampi(int((below[v] + randf() * counts[v]) / total * 255.0 + 0.5), 0, 255)
	return ImageTexture.create_from_image(Image.create_from_data(image.get_width(), image.get_height(), false, Image.FORMAT_L8, out))
