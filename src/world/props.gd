class_name Props
## Ready-made CC0 models from Poly Haven (assets/polyhaven/models): shrubs, ferns, mossy rocks,
## stumps, a painted bench, street lamps, planter boxes. Loaded once, instanced many times.

const DIR := "res://assets/polyhaven/models/%s/%s.gltf"
const NATURE := ["shrub_01", "shrub_02", "fern_02", "fern_02", "rock_moss_set_01", "tree_stump_01"]

static var _cache := {}


static func scene(name: String) -> PackedScene:
	if not _cache.has(name):
		_cache[name] = load(DIR % [name, name])
	return _cache[name]


static func place(parent: Node3D, name: String, pos: Vector3, rot_y := 0.0, scale_f := 1.0) -> Node3D:
	var ps := scene(name)
	if ps == null:
		return null
	var n: Node3D = ps.instantiate()
	n.position = pos
	n.rotation.y = rot_y
	n.scale = Vector3.ONE * scale_f
	parent.add_child(n)
	return n
