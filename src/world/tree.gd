class_name ChopTree
extends StaticBody3D
## A choppable tree. Purely visual + collision: hit points and wood live in Game (host).

const TRUNK := Color(0.47, 0.31, 0.19)
const LEAF_COLORS := [Color(0.27, 0.62, 0.26), Color(0.33, 0.7, 0.3), Color(0.22, 0.55, 0.28), Color(0.42, 0.68, 0.25)]

var tree_id := -1
var kind := "medium"
var height := 6.0
var _pivot: Node3D
var _felled := false
var _shake_tween: Tween


func setup(id: int, p_kind: String, rng: RandomNumberGenerator) -> void:
	tree_id = id
	kind = p_kind
	height = float(Balance.get_value("trees.%s.height" % kind, 6.0)) * rng.randf_range(0.85, 1.15)
	add_to_group("trees")
	_pivot = Node3D.new()
	add_child(_pivot)
	var trunk_r := 0.18 + height * 0.025
	var trunk_h := height * 0.55
	Shapes.cyl(_pivot, trunk_r * 0.75, trunk_r, trunk_h, TRUNK, Vector3(0, trunk_h / 2, 0), 7)
	var leaf: Color = LEAF_COLORS[rng.randi() % LEAF_COLORS.size()]
	if rng.randf() < 0.35:
		# pine style: stacked cones
		for i in 3:
			var r := height * (0.32 - i * 0.07)
			var c := CylinderMesh.new()
			c.top_radius = 0.0
			c.bottom_radius = r
			c.height = height * 0.35
			c.radial_segments = 7
			Shapes.mesh(_pivot, c, leaf.darkened(0.1), Vector3(0, trunk_h * 0.7 + i * height * 0.2 + c.height / 2, 0))
	else:
		# round style: a few puffy balls
		var top := trunk_h + height * 0.1
		Shapes.ball(_pivot, height * 0.27, leaf, Vector3(0, top, 0), 0.85)
		for i in 3:
			var a := rng.randf() * TAU
			var off := Vector3(cos(a), rng.randf_range(-0.3, 0.4), sin(a)) * height * 0.17
			Shapes.ball(_pivot, height * rng.randf_range(0.15, 0.2), leaf.lightened(rng.randf_range(0.0, 0.12)), Vector3(0, top, 0) + off, 0.9)
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = trunk_r + 0.15
	shape.height = trunk_h + 1.0
	cs.shape = shape
	cs.position.y = (trunk_h + 1.0) / 2
	add_child(cs)
	rotation.y = rng.randf() * TAU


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
	Shapes.cyl(self, 0.28, 0.32, 0.35, TRUNK.darkened(0.1), Vector3(0, 0.17, 0), 7)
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
