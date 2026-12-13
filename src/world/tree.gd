class_name ChopTree
extends StaticBody3D
## A choppable tree. Purely visual + collision: hit points and wood live in Game (host).

## Tree mix used when a level doesn't ask for something specific.
const DEFAULT_STYLES := {"broad": 0.45, "pine": 0.35, "oak": 0.2}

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
var style := "broad"
var _bark := TreeArt.TRUNK
var _trunk_r := 0.3


func setup(id: int, p_kind: String, rng: RandomNumberGenerator, styles: Dictionary = {}) -> void:
	tree_id = id
	kind = p_kind
	_seed = rng.randi()
	style = TreeArt.random_style(rng, styles if not styles.is_empty() else DEFAULT_STYLES)
	if kind == "sapling" and style == "pine":
		style = "broad"
	if kind == "farm":
		style = ["broad", "poplar", "birch"][rng.randi() % 3]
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
	var info := TreeArt.build(_pivot, style, height, rng)
	# far zones' trees are skipped by the GPU (the open map has a few hundred of them)
	var view: float = [75.0, 100.0, 130.0][Settings.graphics]
	for c in _pivot.find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).visibility_range_end = view
		(c as GeometryInstance3D).visibility_range_end_margin = 10.0
	leaf_color = info["leaf_color"]
	_bark = info["bark_color"]
	_trunk_r = info["trunk_r"]
	var trunk_r: float = info["trunk_r"]
	var trunk_h: float = info["trunk_h"]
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
	_stump = Shapes.cyl(self, _trunk_r * 1.05, _trunk_r * 1.3, 0.35, _bark.darkened(0.1), Vector3(0, 0.17, 0), 10)
	Shapes.use("")
	Shapes.cyl(_stump, _trunk_r, _trunk_r, 0.02, Color(0.85, 0.68, 0.45), Vector3(0, 0.18, 0), 10)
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
