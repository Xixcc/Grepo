class_name ChopTree
extends StaticBody3D
## A choppable tree. Purely visual + collision: hit points and wood live in Game (host).

const TRUNK := Color(0.47, 0.31, 0.19)
const LEAF_COLORS := [Color(0.27, 0.62, 0.26), Color(0.33, 0.7, 0.3), Color(0.22, 0.55, 0.28), Color(0.42, 0.68, 0.25)]

var tree_id := -1
var kind := "medium"
var height := 6.0
var leaf_color := Color.GREEN
var _pivot: Node3D
var _felled := false
var _shake_tween: Tween


var _seed := 0
var _stump: Node3D
var _height_scale := 1.0


func setup(id: int, p_kind: String, rng: RandomNumberGenerator) -> void:
	tree_id = id
	kind = p_kind
	_seed = rng.randi()
	_height_scale = rng.randf_range(0.85, 1.15)
	add_to_group("trees")
	rotation.y = rng.randf() * TAU
	_build_visual()


func _build_visual() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	height = float(Balance.get_value("trees.%s.height" % kind, 6.0)) * _height_scale
	_pivot = Node3D.new()
	add_child(_pivot)
	Shapes.use("bark")
	var trunk_r := 0.18 + height * 0.025
	var trunk_h := height * 0.55
	var bark := TRUNK.lightened(rng.randf_range(-0.05, 0.08))
	Shapes.cyl(_pivot, trunk_r * 0.7, trunk_r, trunk_h, bark, Vector3(0, trunk_h / 2, 0), 9)
	Shapes.cyl(_pivot, trunk_r, trunk_r * 1.5, 0.35, bark.darkened(0.08), Vector3(0, 0.17, 0), 9)  # root flare
	Shapes.use("")
	leaf_color = LEAF_COLORS[rng.randi() % LEAF_COLORS.size()]
	if rng.randf() < 0.35:
		# pine: stacked cones that sway
		var tiers := 4
		for i in tiers:
			var r := height * (0.34 - i * 0.065)
			var c := CylinderMesh.new()
			c.top_radius = 0.0
			c.bottom_radius = r
			c.height = height * 0.32
			c.radial_segments = 9
			var mi := Shapes.mesh(_pivot, c, leaf_color, Vector3(0, trunk_h * 0.55 + i * height * 0.15 + c.height / 2, 0))
			mi.material_override = Shapes.leaf_mat(leaf_color.darkened(0.12 - i * 0.04), height)
	else:
		# broadleaf: a fluffy crown of overlapping blobs, lighter on top
		var top := trunk_h + height * 0.08
		Shapes.leaf_ball(_pivot, height * 0.25, leaf_color, Vector3(0, top, 0), 0.85, height)
		var blobs := 6 + rng.randi() % 3
		for i in blobs:
			var a := i * TAU / blobs + rng.randf_range(-0.3, 0.3)
			var up := rng.randf_range(-0.25, 0.45)
			var off := Vector3(cos(a) * 0.2, up * 0.6, sin(a) * 0.2) * height
			var col := leaf_color.lightened(clampf(up, 0.0, 0.4) * 0.35).darkened(clampf(-up, 0.0, 0.3) * 0.4)
			Shapes.leaf_ball(_pivot, height * rng.randf_range(0.13, 0.18), col, Vector3(0, top, 0) + off, 0.85, height)
		Shapes.leaf_ball(_pivot, height * 0.16, leaf_color.lightened(0.15), Vector3(0, top + height * 0.2, 0), 0.8, height)
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = trunk_r + 0.15
	shape.height = trunk_h + 1.0
	cs.shape = shape
	cs.position.y = (trunk_h + 1.0) / 2
	add_child(cs)


func display_name() -> String:
	return tr("TREE_" + kind.to_upper())


func shake() -> void:
	if _felled:
		return
	if _shake_tween:
		_shake_tween.kill()
	_shake_tween = create_tween()
	var axis := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	_shake_tween.tween_property(_pivot, "rotation", axis * 0.06, 0.05)
	_shake_tween.tween_property(_pivot, "rotation", -axis * 0.035, 0.08)
	_shake_tween.tween_property(_pivot, "rotation", Vector3.ZERO, 0.12)


func fell(dir: Vector3, instant := false) -> void:
	if _felled:
		return
	_felled = true
	if _shake_tween:
		_shake_tween.kill()
	for c in get_children():
		if c is CollisionShape3D:
			c.disabled = true
	Shapes.use("bark")
	_stump = Shapes.cyl(self, 0.28, 0.32, 0.35, TRUNK.darkened(0.1), Vector3(0, 0.17, 0), 7)
	Shapes.use("")
	if instant:
		_pivot.queue_free()
		return
	# rotate the pivot so the tree falls along dir (world space -> local)
	var local_dir := global_transform.basis.inverse() * dir
	var axis := Vector3.UP.cross(local_dir).normalized()
	var target := Basis(axis, PI / 2 * 0.97)
	var start := _pivot.basis
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void: _pivot.basis = start.slerp(target, t), 0.0, 1.0, 1.1).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.0)
	tw.tween_property(_pivot, "scale", Vector3(0.01, 0.01, 0.01), 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(_pivot.queue_free)


## Field trees grow back (or appear when the field is bought).
func regrow() -> void:
	if not _felled:
		return
	_felled = false
	if _stump:
		_stump.queue_free()
		_stump = null
	for c in get_children():
		if c is CollisionShape3D:
			c.queue_free()
	if is_instance_valid(_pivot):
		_pivot.queue_free()
	_build_visual()
	_pivot.scale = Vector3.ONE * 0.05
	create_tween().tween_property(_pivot, "scale", Vector3.ONE, 1.2).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Hidden (field not bought yet): no tree, no stump, no collision.
func hide_locked() -> void:
	_felled = true
	for c in get_children():
		if c is CollisionShape3D:
			c.disabled = true
	if is_instance_valid(_pivot):
		_pivot.queue_free()
