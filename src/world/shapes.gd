class_name Shapes
## Small helpers that build the stylized low-poly props from primitive meshes.
## (Placeholder art until CC0 model packs / an artist replace them.)

static var _materials := {}
static var _leaf_materials := {}
const FOLIAGE_SHADER := preload("res://assets/shaders/foliage.gdshader")


## Wind-swaying leaf material (cached per colour).
static func leaf_mat(color: Color, height_ref := 4.0) -> ShaderMaterial:
	var key := "%s_%s" % [color.to_html(), height_ref]
	if _leaf_materials.has(key):
		return _leaf_materials[key]
	var m := ShaderMaterial.new()
	m.shader = FOLIAGE_SHADER
	m.set_shader_parameter("albedo", color)
	m.set_shader_parameter("height_ref", height_ref)
	_leaf_materials[key] = m
	return m


static func leaf_ball(parent: Node3D, r: float, color: Color, pos: Vector3, squash := 1.0, height_ref := 4.0) -> MeshInstance3D:
	var mi := ball(parent, r, color, pos, squash)
	mi.material_override = leaf_mat(color, height_ref)
	return mi


static func mat(color: Color, rough := 0.9) -> StandardMaterial3D:
	var key := "%s_%s" % [color.to_html(), rough]
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	_materials[key] = m
	return m


static func mesh(parent: Node3D, m: Mesh, color: Color, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat(color)
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func box(parent: Node3D, size: Vector3, color: Color, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return mesh(parent, b, color, pos, rot)


static func cyl(parent: Node3D, top: float, bottom: float, h: float, color: Color, pos := Vector3.ZERO, sides := 8) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	return mesh(parent, c, color, pos)


static func ball(parent: Node3D, r: float, color: Color, pos := Vector3.ZERO, squash := 1.0) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0 * squash
	s.radial_segments = 8
	s.rings = 5
	return mesh(parent, s, color, pos)


static func prism(parent: Node3D, size: Vector3, color: Color, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var p := PrismMesh.new()
	p.size = size
	return mesh(parent, p, color, pos, rot)


## Static collision box, positioned in parent space.
static func solid(parent: Node3D, size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	body.position = pos
	body.rotation = rot
	parent.add_child(body)
	return body


static func label(parent: Node3D, text: String, pos: Vector3, size := 64, color := Color.WHITE) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.modulate = color
	l.outline_size = 12
	l.outline_modulate = Color(0.1, 0.08, 0.05)
	l.position = pos
	parent.add_child(l)
	return l
