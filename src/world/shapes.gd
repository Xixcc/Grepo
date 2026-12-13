class_name Shapes
## Small helpers that build the stylized low-poly props from primitive meshes.
## (Placeholder art until CC0 model packs / an artist replace them.)

static var _materials := {}
static var _leaf_materials := {}
const FOLIAGE_SHADER := preload("res://assets/shaders/foliage.gdshader")


const LEAF_TEXTURES := {
	"leaves": preload("res://assets/textures/leaves.png"),
	"needles": preload("res://assets/textures/needles.png"),
}


## Wind-swaying leaf material (cached per colour). tex = "" (solid volume), "leaves" or "needles" (cards).
static func leaf_mat(color: Color, height_ref := 4.0, tex := "") -> ShaderMaterial:
	height_ref = maxf(1.0, roundf(height_ref))
	color = Color(snappedf(color.r, 1.0 / 48.0), snappedf(color.g, 1.0 / 48.0), snappedf(color.b, 1.0 / 48.0), color.a)
	var key := "%s_%s_%s" % [color.to_html(), height_ref, tex]
	if _leaf_materials.has(key):
		return _leaf_materials[key]
	var m := ShaderMaterial.new()
	m.shader = FOLIAGE_SHADER
	m.set_shader_parameter("albedo", color)
	m.set_shader_parameter("height_ref", height_ref)
	if LEAF_TEXTURES.has(tex):
		m.set_shader_parameter("leaf_tex", LEAF_TEXTURES[tex])
		m.set_shader_parameter("use_tex", true)
	_leaf_materials[key] = m
	return m


static func leaf_ball(parent: Node3D, r: float, color: Color, pos: Vector3, squash := 1.0, height_ref := 4.0) -> MeshInstance3D:
	var mi := ball(parent, r, color, pos, squash)
	mi.material_override = leaf_mat(color, height_ref)
	return mi


const TOON_SHADER := preload("res://assets/shaders/toon.gdshader")
## Detail textures: [texture, world scale (repeats per metre), strength, roughness, metallic, normal map]
## Real surfaces from Poly Haven (CC0) where we have them, generated ones for the rest.
const PH := "res://assets/polyhaven/textures/"
const TEXTURES := {
	"bark": [preload(PH + "bark_detail.png"), 0.7, 0.8, 0.9, 0.0, preload(PH + "bark_nor.jpg")],
	"planks": [preload(PH + "planks_detail.png"), 0.35, 0.7, 0.75, 0.0, preload(PH + "planks_nor.jpg")],
	"tiles": [preload(PH + "tiles_detail.png"), 0.3, 0.75, 0.7, 0.0, preload(PH + "tiles_nor.jpg")],
	"stone": [preload(PH + "paving_detail.png"), 0.4, 0.7, 0.85, 0.0, preload(PH + "paving_nor.jpg")],
	"plaster": [preload(PH + "plaster_detail.png"), 0.3, 0.6, 0.9, 0.0, preload(PH + "plaster_nor.jpg")],
	"brick": [preload(PH + "brick_detail.png"), 0.4, 0.8, 0.85, 0.0, preload(PH + "brick_nor.jpg")],
	"metal": [preload("res://assets/textures/metal.png"), 0.6, 0.5, 0.45, 0.55, null],
	"cloth": [preload("res://assets/textures/cloth.png"), 1.2, 0.5, 0.95, 0.0, null],
	"dirt": [preload(PH + "ground_detail.png"), 0.4, 0.8, 1.0, 0.0, preload(PH + "ground_nor.jpg")],
	"paint": [preload("res://assets/textures/plaster.png"), 0.5, 0.25, 0.45, 0.0, null],
}

## Current texture kind used by box/cyl/ball helpers (set with Shapes.use("planks")).
static var current_kind := ""
## Colour and texture kind of every material made by mat(), by material instance id, so the
## StaticBatcher can merge props of different colours into one mesh (colour per vertex).
static var _mat_info := {}
static var _batch_materials := {}


static func use(kind: String) -> void:
	current_kind = kind


static func mat(color: Color, kind := "") -> ShaderMaterial:
	if kind == "":
		kind = current_kind
	# snap colours a little so near-identical props share one material (and get batched)
	color = Color(snappedf(color.r, 1.0 / 48.0), snappedf(color.g, 1.0 / 48.0), snappedf(color.b, 1.0 / 48.0), color.a)
	var key := "%s_%s" % [color.to_html(), kind]
	if _materials.has(key):
		return _materials[key]
	var m := ShaderMaterial.new()
	m.shader = TOON_SHADER
	m.set_shader_parameter("albedo", color)
	if TEXTURES.has(kind):
		var t: Array = TEXTURES[kind]
		m.set_shader_parameter("detail", t[0])
		m.set_shader_parameter("detail_scale", t[1])
		m.set_shader_parameter("detail_strength", t[2])
		m.set_shader_parameter("roughness", t[3])
		m.set_shader_parameter("metallic", t[4])
		if t[5] != null:
			m.set_shader_parameter("normal_tex", t[5])
			m.set_shader_parameter("use_normal", true)
	_materials[key] = m
	_mat_info[m.get_instance_id()] = [color, kind]
	return m


## [colour, kind] of a material made by mat(), or [] for any other material.
static func mat_info(m: Material) -> Array:
	return _mat_info.get(m.get_instance_id(), []) if m != null else []


## Same look as mat(color, kind) for every colour, with the colour taken from the vertices
## (sRGB, like the albedo uniform). Used by the StaticBatcher.
static func batch_mat(kind: String) -> ShaderMaterial:
	if _batch_materials.has(kind):
		return _batch_materials[kind]
	var m: ShaderMaterial = mat(Color.WHITE, kind).duplicate()
	m.set_shader_parameter("vertex_albedo", true)
	_batch_materials[kind] = m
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
	return mesh(parent, bevel_box(size), color, pos, rot)


static var _box_cache := {}


## A box with chamfered edges: the thin bevels catch the light, so props stop looking like
## flat primitives. Cached per size.
static func bevel_box(size: Vector3, bevel := -1.0) -> ArrayMesh:
	var h := size / 2.0
	var b := bevel if bevel >= 0.0 else clampf(minf(h.x, minf(h.y, h.z)) * 0.35, 0.004, 0.05)
	var key := "%s_%.3f" % [size, b]
	if _box_cache.has(key):
		return _box_cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pt := func(sx: int, sy: int, sz: int, axis: int) -> Vector3:
		var v := Vector3(sx * (h.x - b), sy * (h.y - b), sz * (h.z - b))
		v[axis] = [sx, sy, sz][axis] * h[axis]
		return v
	var signs := [-1, 1]
	# 6 big faces
	for axis in 3:
		for s in signs:
			var poly: Array[Vector3] = []
			for u in signs:
				for v in signs:
					var c := [0, 0, 0]
					c[axis] = s
					c[(axis + 1) % 3] = u
					c[(axis + 2) % 3] = v
					poly.append(pt.call(c[0], c[1], c[2], axis))
			_poly(st, poly)
	# 12 edge chamfers
	for a3 in 3:
		var a1 := (a3 + 1) % 3
		var a2 := (a3 + 2) % 3
		for s1 in signs:
			for s2 in signs:
				var poly: Array[Vector3] = []
				for s3 in signs:
					var c := [0, 0, 0]
					c[a1] = s1
					c[a2] = s2
					c[a3] = s3
					poly.append(pt.call(c[0], c[1], c[2], a1))
					poly.append(pt.call(c[0], c[1], c[2], a2))
				_poly(st, poly)
	# 8 corner triangles
	for sx in signs:
		for sy in signs:
			for sz in signs:
				var poly: Array[Vector3] = [pt.call(sx, sy, sz, 0), pt.call(sx, sy, sz, 1), pt.call(sx, sy, sz, 2)]
				_poly(st, poly)
	var m := st.commit()
	_box_cache[key] = m
	return m


## Adds a flat convex polygon (points in any order) facing away from the origin.
static func _poly(st: SurfaceTool, pts: Array[Vector3]) -> void:
	var c := Vector3.ZERO
	for p in pts:
		c += p
	c /= pts.size()
	var n := c.normalized()
	var t := (pts[0] - c).normalized()
	var bt := n.cross(t)
	var sorted := pts.duplicate()
	sorted.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return atan2((a - c).dot(bt), (a - c).dot(t)) < atan2((b - c).dot(bt), (b - c).dot(t)))
	var s0: Vector3 = sorted[0]
	var s1: Vector3 = sorted[1]
	var s2: Vector3 = sorted[2]
	var fn := (s1 - s0).cross(s2 - s0).normalized()
	if fn.dot(c) < 0.0:
		fn = -fn
		sorted.reverse()
	# Godot treats clockwise triangles as front faces: reverse the counter-clockwise order
	for i in range(1, sorted.size() - 1):
		for p in [sorted[0], sorted[i + 1], sorted[i]]:
			st.set_normal(fn)
			st.add_vertex(p)


## Cylinders and balls are cached per size like bevel boxes: the same mesh resource is shared
## (nobody changes a mesh after building it), which saves building thousands of copies.
static var _prim_cache := {}


static func cyl(parent: Node3D, top: float, bottom: float, h: float, color: Color, pos := Vector3.ZERO, sides := 8) -> MeshInstance3D:
	var key := Vector4(top, bottom, h, sides)
	var c: CylinderMesh = _prim_cache.get(key)
	if c == null:
		c = CylinderMesh.new()
		c.top_radius = top
		c.bottom_radius = bottom
		c.height = h
		c.radial_segments = sides
		c.rings = 1
		_prim_cache[key] = c
	return mesh(parent, c, color, pos)


static func ball(parent: Node3D, r: float, color: Color, pos := Vector3.ZERO, squash := 1.0) -> MeshInstance3D:
	var key := Vector3(r, squash, -1.0)
	var s: SphereMesh = _prim_cache.get(key)
	if s == null:
		s = SphereMesh.new()
		s.radius = r
		s.height = r * 2.0 * squash
		s.radial_segments = 8
		s.rings = 5
		_prim_cache[key] = s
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
