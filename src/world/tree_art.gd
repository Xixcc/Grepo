class_name TreeArt
## Procedural tree models: a curved, tapered trunk with branches, and crowns made of
## alpha-tested leaf cards around a solid inner volume (so they read full from any angle).
## Each tree is three meshes (bark, crown volume, leaf cards) to keep draw calls low.
## Styles: broad, oak, birch, poplar, pine.

const TRUNK := Color(0.45, 0.31, 0.2)
const BIRCH := Color(0.9, 0.88, 0.82)
const LEAF_COLORS := [Color(0.3, 0.6, 0.22), Color(0.38, 0.66, 0.24), Color(0.26, 0.52, 0.22), Color(0.46, 0.66, 0.2)]
const PINE_COLORS := [Color(0.18, 0.42, 0.25), Color(0.22, 0.46, 0.24), Color(0.16, 0.38, 0.28)]
const BIRCH_LEAVES := [Color(0.55, 0.72, 0.25), Color(0.62, 0.74, 0.28)]
const AUTUMN := [Color(0.85, 0.55, 0.18), Color(0.8, 0.4, 0.15), Color(0.9, 0.7, 0.22)]


## Picks a style for a park/garden tree.
static func random_style(rng: RandomNumberGenerator, weights: Dictionary) -> String:
	var total := 0.0
	for k in weights:
		total += float(weights[k])
	var roll := rng.randf() * total
	for k in weights:
		roll -= float(weights[k])
		if roll <= 0.0:
			return k
	return weights.keys()[0]


## Builds the tree under `parent`. detail 1 = full, lower = fewer leaf cards (background trees).
## Returns {leaf_color, bark_color, trunk_r, trunk_h}.
static func build(parent: Node3D, style: String, height: float, rng: RandomNumberGenerator, detail := 1.0) -> Dictionary:
	if style == "pine":
		return _pine(parent, height, rng, detail)
	var bark := TRUNK.lightened(rng.randf_range(-0.05, 0.08))
	var leaf: Color = LEAF_COLORS[rng.randi() % LEAF_COLORS.size()]
	var trunk_frac := 0.55
	var crown_scale := 1.0
	var branches := 3 + rng.randi() % 3
	var stretch := 1.0
	match style:
		"oak":
			bark = TRUNK.darkened(0.1)
			trunk_frac = 0.45
			crown_scale = 1.3
			branches += 1
		"birch":
			bark = BIRCH
			leaf = BIRCH_LEAVES[rng.randi() % BIRCH_LEAVES.size()]
			trunk_frac = 0.62
			crown_scale = 0.8
		"poplar":
			trunk_frac = 0.3
			crown_scale = 0.62
			stretch = 2.3
			branches = 2
		"autumn":
			leaf = AUTUMN[rng.randi() % AUTUMN.size()]
	var trunk_h := height * trunk_frac
	var trunk_r := (0.16 + height * 0.024) * (1.25 if style == "oak" else 1.0)
	var bark_st := SurfaceTool.new()
	bark_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# trunk: a gently curving tube with a root flare
	var lean := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * height * 0.04
	var pts: Array[Vector3] = []
	var radii: Array[float] = []
	var segs := 6
	for i in segs + 1:
		var t := float(i) / segs
		pts.append(Vector3(0, t * (trunk_h + height * 0.12), 0) + lean * sin(t * PI * 0.8) + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * 0.03 * t)
		radii.append(trunk_r * (1.0 + 0.55 * pow(1.0 - t, 6.0)) * lerpf(1.0, 0.55, t))
	_tube(bark_st, pts, radii, 10)
	var top := pts[segs]
	# branches carry the leaf clusters
	var clusters: Array = []  # [center, radius]
	var base_r := height * 0.2 * crown_scale
	clusters.append([top + Vector3(0, base_r * 0.35 * stretch, 0), base_r * 1.05])
	for i in branches:
		var a := i * TAU / branches + rng.randf_range(-0.4, 0.4)
		var start_t := rng.randf_range(0.65, 0.95)
		var start := Vector3(0, trunk_h * start_t, 0) + lean * sin(start_t * PI * 0.8)
		var out := Vector3(cos(a), rng.randf_range(0.7, 1.1) * (1.6 if style == "poplar" else 1.0), sin(a)).normalized()
		var length := height * rng.randf_range(0.2, 0.3) * crown_scale
		var mid := start + out * length * 0.5 + Vector3(0, length * 0.1, 0)
		var end := start + out * length
		var bp: Array[Vector3] = [start, mid, end]
		var br: Array[float] = [trunk_r * 0.5, trunk_r * 0.32, trunk_r * 0.15]
		_tube(bark_st, bp, br, 6)
		clusters.append([end + Vector3(0, base_r * 0.15, 0), base_r * rng.randf_range(0.75, 0.95)])
	if style == "poplar":
		for k in 3:
			clusters.append([top + Vector3(rng.randf_range(-0.2, 0.2), -base_r * (0.4 + k * 0.6), rng.randf_range(-0.2, 0.2)), base_r * 0.9])
	bark_st.generate_tangents()
	var bark_mi := MeshInstance3D.new()
	bark_mi.mesh = bark_st.commit()
	bark_mi.material_override = Shapes.mat(bark, "bark")
	parent.add_child(bark_mi)
	if style == "birch":
		_birch_marks(parent, pts, radii, rng)
	_crown(parent, clusters, leaf, height, rng, detail, stretch, "leaves")
	return {"leaf_color": leaf, "bark_color": bark, "trunk_r": trunk_r, "trunk_h": trunk_h}


static func _pine(parent: Node3D, height: float, rng: RandomNumberGenerator, detail: float) -> Dictionary:
	var bark := TRUNK.darkened(0.05).lightened(rng.randf_range(-0.04, 0.06))
	var leaf: Color = PINE_COLORS[rng.randi() % PINE_COLORS.size()]
	var trunk_r := 0.14 + height * 0.022
	var trunk_h := height * 0.35
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = [Vector3.ZERO, Vector3(0, height * 0.5, 0), Vector3(0, height * 0.95, 0)]
	var radii: Array[float] = [trunk_r * 1.4, trunk_r * 0.8, trunk_r * 0.15]
	_tube(st, pts, radii, 9)
	var bark_mi := MeshInstance3D.new()
	bark_mi.mesh = st.commit()
	bark_mi.material_override = Shapes.mat(bark, "bark")
	parent.add_child(bark_mi)
	# jagged drooping tiers, each with needle tufts on its rim
	var vol := SurfaceTool.new()
	vol.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cards := CardBuf.new()
	var tiers := 5
	var y0 := height * 0.22
	for i in tiers:
		var t := float(i) / (tiers - 1)
		var r := height * lerpf(0.33, 0.1, t) * rng.randf_range(0.92, 1.08)
		var y := y0 + (height * 0.92 - y0) * t
		var h := height * lerpf(0.3, 0.2, t)
		var spikes := 9
		var rot := rng.randf() * TAU
		var apex := Vector3(0, y + h, 0)
		var ring: Array[Vector3] = []
		for k in spikes * 2:
			var a := rot + k * TAU / (spikes * 2)
			var rr := r if k % 2 == 0 else r * 0.7
			ring.append(Vector3(cos(a) * rr, y - (0.18 * r if k % 2 == 0 else 0.0), sin(a) * rr))
		var under := Vector3(0, y + h * 0.15, 0)
		for k in ring.size():
			var a := ring[k]
			var b := ring[(k + 1) % ring.size()]
			_tri(vol, apex, a, b, Color(1, 1, 1))
			_tri(vol, under, b, a, Color(0.7, 0.7, 0.7))
		var tufts := int(round(lerpf(4.0, float(spikes), detail)))
		for k in tufts:
			var a := rot + k * TAU / tufts
			var d := Vector3(cos(a), -0.25, sin(a)).normalized()
			var c := Vector3(0, y + h * 0.1, 0) + Vector3(cos(a), 0, sin(a)) * r * 0.8
			_card(cards, c, d, r * 0.9, Vector3(cos(a), 0.4, sin(a)).normalized(), Color(1, 1, 1) * rng.randf_range(0.85, 1.1), rng)
	var vol_mi := MeshInstance3D.new()
	vol_mi.mesh = vol.commit()
	vol_mi.material_override = Shapes.leaf_mat(leaf, height)
	parent.add_child(vol_mi)
	var card_mi := MeshInstance3D.new()
	card_mi.mesh = cards.commit()
	card_mi.material_override = Shapes.leaf_mat(leaf.lightened(0.05), height, "needles")
	card_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(card_mi)
	return {"leaf_color": leaf, "bark_color": bark, "trunk_r": trunk_r, "trunk_h": trunk_h}


static var _crown_sphere: SphereMesh


## Crown: solid inner blobs (one mesh) + leaf cards around them (one mesh).
static func _crown(parent: Node3D, clusters: Array, leaf: Color, height: float, rng: RandomNumberGenerator, detail: float, stretch: float, tex: String) -> void:
	var center := Vector3.ZERO
	for c in clusters:
		center += c[0]
	center /= clusters.size()
	var vol := SurfaceTool.new()
	vol.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cards := CardBuf.new()
	if _crown_sphere == null:
		_crown_sphere = SphereMesh.new()
		_crown_sphere.radial_segments = 10
		_crown_sphere.rings = 6
	var sphere := _crown_sphere
	for c in clusters:
		var pos: Vector3 = c[0]
		var r: float = c[1]
		var xf := Transform3D(Basis.from_scale(Vector3(r * 0.78, r * 0.7 * stretch, r * 0.78)), pos)
		vol.append_from(sphere, 0, xf)
		var count := int(round(lerpf(5.0, 16.0, detail) * clampf(r / 1.2, 0.7, 1.6)))
		for k in count:
			var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.45, 1.0), rng.randf_range(-1, 1)).normalized()
			var p := pos + Vector3(d.x, d.y * stretch, d.z) * r * rng.randf_range(0.45, 0.85)
			var facing := (d + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.3, 0.6), rng.randf_range(-0.6, 0.6))).normalized()
			var normal := (p - center + Vector3(0, r * 0.4, 0)).normalized()
			var tone := (0.85 + 0.3 * (d.y * 0.5 + 0.5)) * rng.randf_range(0.9, 1.08)
			var tint := Color(tone * rng.randf_range(0.95, 1.05), tone, tone * rng.randf_range(0.9, 1.0))
			_card(cards, p, facing, r * rng.randf_range(0.95, 1.3), normal, tint, rng)
	var vol_mi := MeshInstance3D.new()
	vol_mi.mesh = vol.commit()
	vol_mi.material_override = Shapes.leaf_mat(leaf, height)
	parent.add_child(vol_mi)
	var card_mi := MeshInstance3D.new()
	card_mi.mesh = cards.commit()
	card_mi.material_override = Shapes.leaf_mat(leaf, height, tex)
	parent.add_child(card_mi)


## Leaf card vertices, gathered in packed arrays (quicker than a SurfaceTool for the
## thousands of cards built at load; the mesh is the same).
class CardBuf:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()

	func commit() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_COLOR] = cols
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		var m := ArrayMesh.new()
		if not verts.is_empty():
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return m


const CARD_UVS := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(0, 0)]


## One square leaf card centred at p, facing `facing`, lit with `normal`.
static func _card(buf: CardBuf, p: Vector3, facing: Vector3, size: float, normal: Vector3, tint: Color, rng: RandomNumberGenerator) -> void:
	var up := Vector3.UP if absf(facing.y) < 0.95 else Vector3.RIGHT
	var u := up.cross(facing).normalized()
	var v := facing.cross(u).normalized()
	var spin := rng.randf() * TAU
	var u2 := u * cos(spin) + v * sin(spin)
	var v2 := facing.cross(u2).normalized()
	var hs := size * 0.5
	var c0 := p - u2 * hs - v2 * hs
	var c1 := p + u2 * hs - v2 * hs
	var c2 := p + u2 * hs + v2 * hs
	var c3 := p - u2 * hs + v2 * hs
	buf.verts.append_array([c0, c1, c2, c0, c2, c3])
	for i in 6:
		buf.cols.append(tint)
		buf.norms.append(normal)
		buf.uvs.append(CARD_UVS[i])


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
	for p in [a, b, c]:
		st.set_color(col)
		st.set_normal(n.lerp(Vector3(p.x, 0.3, p.z).normalized(), 0.5).normalized())
		st.add_vertex(p)


## A smooth tube along pts with the given radii (bark and branches), capped at the top.
static func _tube(st: SurfaceTool, pts: Array[Vector3], radii: Array[float], sides: int) -> void:
	var rings: Array = []
	for i in pts.size():
		var t: Vector3
		if i == 0:
			t = pts[1] - pts[0]
		elif i == pts.size() - 1:
			t = pts[i] - pts[i - 1]
		else:
			t = pts[i + 1] - pts[i - 1]
		t = t.normalized()
		var ref := Vector3.FORWARD if absf(t.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
		var u := t.cross(ref).normalized()
		var v := t.cross(u).normalized()
		var ring := []
		for k in sides + 1:
			var a := k * TAU / sides
			var n := u * cos(a) + v * sin(a)
			ring.append([pts[i] + n * radii[i], n])
		rings.append(ring)
	for i in rings.size() - 1:
		for k in sides:
			var a: Array = rings[i][k]
			var b: Array = rings[i][k + 1]
			var c: Array = rings[i + 1][k + 1]
			var d: Array = rings[i + 1][k]
			for q in [a, c, b, a, d, c]:
				st.set_normal(q[1])
				st.set_uv(Vector2(0, 0))
				st.add_vertex(q[0])
	var last: Array = rings[rings.size() - 1]
	var tip := pts[pts.size() - 1]
	for k in sides:
		for q in [[tip, Vector3.UP], last[k + 1], last[k]]:
			st.set_normal(q[1])
			st.add_vertex(q[0])


static var _mark_template: Array = []
const MARK_HX := 0.05


## The dark bark marks of a birch, merged into one mesh (one draw instead of seven). Each mark
## is a bevelled box (r * 0.9) x 0.05 x 0.02: a template box with its ends moved out, which is
## exactly the box Shapes.bevel_box would build, without building a new one per mark.
static func _birch_marks(parent: Node3D, pts: Array[Vector3], radii: Array[float], rng: RandomNumberGenerator) -> void:
	if _mark_template.is_empty():
		_mark_template = Shapes.bevel_box(Vector3(MARK_HX * 2.0, 0.05, 0.02), 0.005).surface_get_arrays(0)
	var tv: PackedVector3Array = _mark_template[Mesh.ARRAY_VERTEX]
	var tn: PackedVector3Array = _mark_template[Mesh.ARRAY_NORMAL]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	for i in 7:
		var t := rng.randf_range(0.1, 0.9)
		var idx := int(t * (pts.size() - 1))
		var p := pts[idx].lerp(pts[idx + 1], fmod(t * (pts.size() - 1), 1.0))
		var r := lerpf(radii[idx], radii[idx + 1], fmod(t * (pts.size() - 1), 1.0))
		var a := rng.randf() * TAU
		var xf := Transform3D(Basis.from_euler(Vector3(0, -a + PI / 2, 0)), p + Vector3(cos(a), 0, sin(a)) * r * 0.97)
		var grow := r * 0.45 - MARK_HX
		for k in tv.size():
			var v := tv[k]
			v.x += signf(v.x) * grow
			verts.append(xf * v)
			norms.append(xf.basis * tn[k])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = Shapes.mat(Color(0.15, 0.13, 0.12), "bark")
	parent.add_child(mi)
