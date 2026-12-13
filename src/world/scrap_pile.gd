class_name ScrapPile
extends ChopTree
## A heap of city scrap (chapter 3). Hit it like a tree: it gives metal instead of wood, makes
## no oxygen, and a new heap is dumped in the same spot a while after it is cleared.
## Game treats it as a tree of kind "scrap".

const RUST := Color(0.62, 0.36, 0.2)
const STEEL := Color(0.58, 0.6, 0.62)


func _build_visual() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	height = 1.6
	leaf_color = Color(0.5, 0.45, 0.4)
	_pivot = Node3D.new()
	add_child(_pivot)
	Shapes.use("dirt")
	Shapes.ball(_pivot, 1.35, Color(0.42, 0.36, 0.3), Vector3(0, 0.05, 0), 0.38)
	Shapes.use("metal")
	# a jumble of rusty sheets, pipes, a barrel and a wheel
	for i in 7:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.1, 0.8)
		var col: Color = [RUST, STEEL, RUST.lerp(STEEL, 0.5)][rng.randi() % 3]
		var size := Vector3(rng.randf_range(0.4, 0.9), 0.05, rng.randf_range(0.3, 0.7))
		Shapes.box(_pivot, size, col, Vector3(cos(a) * r, 0.35 + rng.randf() * 0.4, sin(a) * r),
			Vector3(rng.randf_range(-0.7, 0.7), rng.randf() * TAU, rng.randf_range(-0.7, 0.7)))
	for i in 3:
		var a := rng.randf() * TAU
		var pipe := Shapes.cyl(_pivot, 0.07, 0.07, rng.randf_range(0.8, 1.3), STEEL.darkened(0.15), Vector3(cos(a) * 0.4, 0.55, sin(a) * 0.4), 8)
		pipe.rotation = Vector3(rng.randf_range(0.8, 1.4), rng.randf() * TAU, 0)
	Shapes.use("paint")
	var barrel := Shapes.cyl(_pivot, 0.28, 0.28, 0.8, [Color(0.25, 0.45, 0.7), Color(0.75, 0.25, 0.2), Color(0.85, 0.65, 0.2)][rng.randi() % 3], Vector3(rng.randf_range(-0.5, 0.5), 0.45, rng.randf_range(-0.5, 0.5)), 12)
	barrel.rotation = Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
	Shapes.use("")
	var wheel := Shapes.cyl(_pivot, 0.34, 0.34, 0.16, Color(0.12, 0.12, 0.13), Vector3(rng.randf_range(-0.6, 0.6), 0.5, rng.randf_range(-0.6, 0.6)), 14)
	wheel.rotation = Vector3(PI / 2 + rng.randf_range(-0.5, 0.5), rng.randf() * TAU, 0)
	StaticBatcher.bake(_pivot)  # one mesh per material instead of ~14 draw calls per heap
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 1.1
	shape.height = 1.4
	cs.shape = shape
	cs.position.y = 0.7
	add_child(cs)


func display_name() -> String:
	return tr("TREE_SCRAP")


## Cleared: the heap sinks away (no stump, no falling over).
func fell(_dir: Vector3, instant := false) -> void:
	if _felled:
		return
	_felled = true
	if _shake_tween:
		_shake_tween.kill()
	for c in get_children():
		if c is CollisionShape3D:
			c.disabled = true
	if instant:
		_pivot.queue_free()
		return
	var tw := create_tween()
	tw.tween_property(_pivot, "scale", Vector3(1.2, 0.02, 1.2), 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(_pivot.queue_free)
