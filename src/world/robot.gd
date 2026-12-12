class_name RobotWorker
extends Node3D
## Visual for one robot worker. Its position/target come from Game.robots (host simulated).

var index := 0
var _body: Node3D
var _arm: Node3D
var _t := 0.0
var _last_pos := Vector3.ZERO


func _ready() -> void:
	_body = Node3D.new()
	add_child(_body)
	Shapes.use("metal")
	Shapes.cyl(_body, 0.32, 0.38, 0.7, Color(0.95, 0.62, 0.2), Vector3(0, 0.55, 0), 10)
	Shapes.ball(_body, 0.3, Color(0.85, 0.87, 0.9), Vector3(0, 1.1, 0))
	Shapes.box(_body, Vector3(0.36, 0.1, 0.05), Color(0.15, 0.6, 0.9), Vector3(0, 1.13, -0.27))
	Shapes.cyl(_body, 0.02, 0.02, 0.3, Color(0.3, 0.3, 0.3), Vector3(0, 1.5, 0), 4)
	Shapes.ball(_body, 0.06, Color(1, 0.3, 0.2), Vector3(0, 1.66, 0))
	Shapes.cyl(_body, 0.22, 0.22, 0.2, Color(0.25, 0.25, 0.28), Vector3(0, 0.12, 0), 10)
	_arm = Node3D.new()
	_arm.position = Vector3(0.4, 0.8, 0)
	_body.add_child(_arm)
	Shapes.box(_arm, Vector3(0.08, 0.08, 0.6), Color(0.5, 0.35, 0.2), Vector3(0, 0, -0.3))
	Shapes.box(_arm, Vector3(0.05, 0.25, 0.18), Color(0.7, 0.72, 0.75), Vector3(0, 0.08, -0.58))
	Shapes.use("")
	_last_pos = position


func _process(delta: float) -> void:
	if index >= Game.robots.size():
		return
	var r: Dictionary = Game.robots[index]
	var target: Vector3 = r["pos"]
	position = position.lerp(Vector3(target.x, 0, target.z), minf(1.0, delta * 10.0))
	var moving := position.distance_to(_last_pos) > delta * 0.5
	_last_pos = position
	var look_at_pos := position
	if r["target"] != -1 and Game.trees.has(r["target"]):
		look_at_pos = Game.trees[r["target"]]["pos"]
	var flat := Vector3(look_at_pos.x, position.y, look_at_pos.z)
	if flat.distance_to(position) > 0.1:
		var want := atan2(-(flat - position).x, -(flat - position).z)
		rotation.y = lerp_angle(rotation.y, want, minf(1.0, delta * 8.0))
	_t += delta
	if moving:
		_body.position.y = absf(sin(_t * 10.0)) * 0.08
		_arm.rotation.x = 0.0
	else:
		_body.position.y = 0.0
		_arm.rotation.x = -absf(sin(_t * 3.0 * Game.chop_mult())) * 1.2
