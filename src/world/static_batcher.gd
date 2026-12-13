class_name StaticBatcher
## Merges the many small static meshes of a built area (fences, houses, paths, background
## trees...) into a few big ones per 24 m cell, so the camera can still skip cells it can't see.
## Props made with Shapes.mat() are merged per texture kind whatever their colour: the colour
## goes into the vertices (Shapes.batch_mat), so a house of 12 colours is one draw, not 12.
## Other materials are merged per material.
## Subtrees whose root has a script (trees, gates, machines, interactables) are left alone,
## because they move, change or get removed during play.

const CELL := 24.0


static func bake(root: Node3D, view_dist := 0.0) -> int:
	var groups := {}
	var victims: Array[MeshInstance3D] = []
	var inv := root.global_transform.affine_inverse()
	_collect(root, inv, groups, victims)
	for key in groups:
		var g: Dictionary = groups[key]
		var mi := MeshInstance3D.new()
		mi.mesh = _merge_coloured(g["items"]) if g["coloured"] else _merge(g["items"])
		mi.material_override = g["mat"]
		mi.cast_shadow = g["shadow"]
		if view_dist > 0.0:
			mi.visibility_range_end = view_dist
		root.add_child(mi)
	for v in victims:
		if v.get_child_count() == 0:
			v.free()
		else:
			v.mesh = null
	return groups.size()


static func _merge(items: Array) -> Mesh:
	var st := SurfaceTool.new()
	for it in items:
		var m: Mesh = it[0]
		for s in m.get_surface_count():
			st.append_from(m, s, it[1])
	return st.commit()


## Positions, normals and the sRGB colour per vertex (the toon shader needs nothing else).
static func _merge_coloured(items: Array) -> Mesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var cache := {}  # shared (cached) meshes: read their arrays once
	for it in items:
		var m: Mesh = it[0]
		var xf: Transform3D = it[1]
		var nb := xf.basis  # like SurfaceTool.append_from, so the look stays the same
		var col: Color = it[2]
		for s in m.get_surface_count():
			var ck := Vector2i(m.get_instance_id(), s)
			if not cache.has(ck):
				cache[ck] = m.surface_get_arrays(s)
			var arr: Array = cache[ck]
			var sv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var sn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var si: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var base := verts.size()
			for i in sv.size():
				verts.append(xf * sv[i])
				norms.append((nb * sn[i]).normalized() if i < sn.size() else Vector3.UP)
				cols.append(col)
			if si.is_empty():
				for i in sv.size():
					idx.append(base + i)
			else:
				for i in si:
					idx.append(base + i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


static func _collect(node: Node, inv: Transform3D, groups: Dictionary, victims: Array[MeshInstance3D]) -> void:
	for c in node.get_children():
		if c.get_script() != null or not c is Node3D:
			continue
		if c is MeshInstance3D:
			var mi: MeshInstance3D = c
			var mat := mi.material_override
			if mi.mesh != null and mat != null and mi.visible and mi.mesh.get_surface_count() > 0:
				var transparent := mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
				if not transparent:
					var xf := inv * mi.global_transform
					var cell := "%d_%d_%d" % [mi.cast_shadow, floori(xf.origin.x / CELL), floori(xf.origin.z / CELL)]
					var info := Shapes.mat_info(mat)
					var key: String
					if not info.is_empty() and _plain_triangles(mi.mesh):
						key = "c_%s_%s" % [info[1], cell]
						if not groups.has(key):
							groups[key] = {"mat": Shapes.batch_mat(info[1]), "shadow": mi.cast_shadow, "items": [], "coloured": true}
						groups[key]["items"].append([mi.mesh, xf, info[0]])
					else:
						var fmt: int = Mesh.ARRAY_FORMAT_INDEX  # primitive meshes: indexed, no colours
						if mi.mesh is ArrayMesh:
							fmt = (mi.mesh as ArrayMesh).surface_get_format(0)
						key = "%d_%d_%d_%s" % [mat.get_instance_id(), int(fmt & Mesh.ARRAY_FORMAT_INDEX != 0),
							int(fmt & Mesh.ARRAY_FORMAT_COLOR != 0), cell]
						if not groups.has(key):
							groups[key] = {"mat": mat, "shadow": mi.cast_shadow, "items": [], "coloured": false}
						groups[key]["items"].append([mi.mesh, xf])
					victims.append(mi)
		_collect(c, inv, groups, victims)


static func _plain_triangles(m: Mesh) -> bool:
	if not m is ArrayMesh:
		return true  # primitive meshes are always triangles
	for s in m.get_surface_count():
		if (m as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			return false
	return true
