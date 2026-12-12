class_name StaticBatcher
## Merges the many small static meshes of a built area (fences, houses, paths, background
## trees...) into a few big ones: one per material per 24 m cell. Thousands of draw calls
## become a few hundred, and the cells still let the camera skip what it can't see.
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
		var st := SurfaceTool.new()
		for it in g["items"]:
			var m: Mesh = it[0]
			for s in m.get_surface_count():
				st.append_from(m, s, it[1])
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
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
					var fmt: int = Mesh.ARRAY_FORMAT_INDEX  # primitive meshes: indexed, no colours
					if mi.mesh is ArrayMesh:
						fmt = (mi.mesh as ArrayMesh).surface_get_format(0)
					var key := "%d_%d_%d_%d_%d_%d" % [mat.get_instance_id(), mi.cast_shadow,
						int(fmt & Mesh.ARRAY_FORMAT_INDEX != 0), int(fmt & Mesh.ARRAY_FORMAT_COLOR != 0),
						floori(xf.origin.x / CELL), floori(xf.origin.z / CELL)]
					if not groups.has(key):
						groups[key] = {"mat": mat, "shadow": mi.cast_shadow, "items": []}
					groups[key]["items"].append([mi.mesh, xf])
					victims.append(mi)
		_collect(c, inv, groups, victims)
