class_name RobotWorker
extends Node3D
## Visual for one lumberjack robot: a little tracked machine with a screen face, an axe arm and
## a log rack on its back. Factory robots wear a green hard hat, free ones a yellow one.
## Position/target come from Game.robots (host simulated).

const PAINT := Color(0.95, 0.56, 0.18)
const DARK := Color(0.16, 0.17, 0.19)
const LIGHT := Color(0.9, 0.91, 0.92)

static var _eye_mat: StandardMaterial3D
static var _visor_mat: StandardMaterial3D

var index := 0
var _body: Node3D
var _head: Node3D
var _arm: Node3D
var _hat_mat: ShaderMaterial
var _hat: MeshInstance3D
var _brim: MeshInstance3D
var _logs: Node3D
var _eyes: Array[MeshInstance3D] = []
var _wheels: Array[Node3D] = []
var _t := 0.0
var _blink := 2.0
var _last_pos := Vector3.ZERO
var _farm := false
## Chapter 3 cutting machine: bigger, red, with a circular saw instead of an axe.
var _cutter := false


func _ready() -> void:
	if _eye_mat == null:
		_eye_mat = StandardMaterial3D.new()
		_eye_mat.albedo_color = Color(0.45, 0.95, 1.0)
		_eye_mat.emission_enabled = true
		_eye_mat.emission = Color(0.35, 0.9, 1.0)
		_eye_mat.emission_energy_multiplier = 2.2
		_visor_mat = StandardMaterial3D.new()
		_visor_mat.albedo_color = Color(0.06, 0.08, 0.1)
		_visor_mat.roughness = 0.15
		_visor_mat.metallic_specular = 0.8
	_cutter = index < Game.robots.size() and bool(Game.robots[index].get("cutter", false))
	var paint := Color(0.82, 0.24, 0.2) if _cutter else PAINT
	if _cutter:
		scale = Vector3.ONE * 1.45
	# tracks
	Shapes.use("metal")
	for side in [-1.0, 1.0]:
		Shapes.box(self, Vector3(0.2, 0.26, 0.78), DARK, Vector3(side * 0.3, 0.15, 0))
		for z in [-0.26, 0.0, 0.26]:
			var w := Shapes.cyl(self, 0.1, 0.1, 0.06, Color(0.55, 0.56, 0.58), Vector3(side * 0.41, 0.15, z), 10)
			w.rotation.z = PI / 2
			_wheels.append(w)
	_body = Node3D.new()
	add_child(_body)
	# chunky body with a hazard stripe and a log rack on the back
	Shapes.use("paint")
	Shapes.box(_body, Vector3(0.62, 0.5, 0.56), paint, Vector3(0, 0.52, 0))
	Shapes.box(_body, Vector3(0.64, 0.08, 0.58), paint.darkened(0.25), Vector3(0, 0.3, 0))
	for i in 4:
		Shapes.box(_body, Vector3(0.1, 0.06, 0.02), Color(0.98, 0.85, 0.2) if i % 2 == 0 else DARK, Vector3(-0.16 + i * 0.11, 0.42, -0.285), Vector3(0, 0, 0.6))
	Shapes.use("metal")
	for x in [-0.22, 0.22]:
		Shapes.box(_body, Vector3(0.05, 0.5, 0.05), DARK, Vector3(x, 0.72, 0.31))
	_logs = Node3D.new()
	_body.add_child(_logs)
	Shapes.use("bark")
	for i in 3:
		var l := Shapes.cyl(_logs, 0.07, 0.07, 0.5, Color(0.55, 0.37, 0.22), Vector3(0, 0.62 + i * 0.13, 0.36), 8)
		l.rotation.z = PI / 2
	# head with a dark visor and glowing eyes
	_head = Node3D.new()
	_head.position = Vector3(0, 0.86, -0.02)
	_body.add_child(_head)
	Shapes.use("paint")
	Shapes.box(_head, Vector3(0.44, 0.32, 0.36), LIGHT, Vector3(0, 0.12, 0))
	var visor := Shapes.box(_head, Vector3(0.36, 0.18, 0.02), DARK, Vector3(0, 0.13, -0.18))
	visor.material_override = _visor_mat
	for x in [-0.08, 0.08]:
		var e := Shapes.ball(_head, 0.035, Color.WHITE, Vector3(x, 0.14, -0.195), 1.3)
		e.material_override = _eye_mat
		_eyes.append(e)
	_hat = Shapes.ball(_head, 0.25, Color(1.0, 0.8, 0.15), Vector3(0, 0.29, 0), 0.55)
	_brim = Shapes.box(_head, Vector3(0.5, 0.03, 0.46), Color(1.0, 0.8, 0.15), Vector3(0, 0.27, -0.03))
	Shapes.use("metal")
	Shapes.cyl(_head, 0.012, 0.012, 0.2, DARK, Vector3(0.14, 0.45, 0.08), 4)
	Shapes.ball(_head, 0.035, Color(0.3, 1.0, 0.4), Vector3(0.14, 0.56, 0.08))
	# arms: a claw on the left, an axe on the right
	Shapes.box(_body, Vector3(0.1, 0.1, 0.34), DARK, Vector3(-0.36, 0.6, -0.14))
	Shapes.box(_body, Vector3(0.12, 0.08, 0.1), LIGHT, Vector3(-0.36, 0.6, -0.34))
	_arm = Node3D.new()
	_arm.position = Vector3(0.38, 0.66, 0)
	_body.add_child(_arm)
	Shapes.box(_arm, Vector3(0.1, 0.1, 0.3), DARK, Vector3(0, 0, -0.14))
	if _cutter:
		Shapes.use("metal")
		Shapes.box(_arm, Vector3(0.06, 0.06, 0.5), DARK, Vector3(0, 0, -0.45))
		var disc := Shapes.cyl(_arm, 0.22, 0.22, 0.02, Color(0.8, 0.82, 0.86), Vector3(0, 0, -0.72), 16)
		disc.rotation.z = PI / 2
	else:
		Shapes.use("bark")
		Shapes.box(_arm, Vector3(0.05, 0.05, 0.55), Color(0.55, 0.37, 0.22), Vector3(0, 0, -0.5))
		Shapes.use("metal")
		Shapes.box(_arm, Vector3(0.03, 0.22, 0.16), Color(0.75, 0.78, 0.82), Vector3(0, 0.08, -0.74))
	Shapes.use("")
	_last_pos = position
	_set_farm(false)


func _set_farm(on: bool) -> void:
	_farm = on
	var col := Color(0.35, 0.8, 0.35) if on else Color(1.0, 0.8, 0.15)
	_hat.material_override = Shapes.mat(col, "paint")
	_brim.material_override = Shapes.mat(col, "paint")


func _process(delta: float) -> void:
	if index >= Game.robots.size():
		return
	var r: Dictionary = Game.robots[index]
	if bool(r.get("farm", false)) != _farm:
		_set_farm(bool(r.get("farm", false)))
	var target: Vector3 = r["pos"]
	position = position.lerp(Vector3(target.x, 0, target.z), minf(1.0, delta * 10.0))
	var step := position - _last_pos
	var moving := step.length() / maxf(delta, 0.0001) > 0.4
	_last_pos = position
	var look_at_pos := position + step * 10.0
	if r["target"] != -1 and Game.trees.has(r["target"]):
		look_at_pos = Game.trees[r["target"]]["pos"]
	var flat := Vector3(look_at_pos.x, position.y, look_at_pos.z)
	if flat.distance_to(position) > 0.1:
		var want := atan2(-(flat - position).x, -(flat - position).z)
		rotation.y = lerp_angle(rotation.y, want, minf(1.0, delta * 8.0))
	_t += delta
	_logs.visible = moving
	if moving:
		_body.position.y = absf(sin(_t * 14.0)) * 0.025
		_body.rotation.x = -0.06
		_arm.rotation.x = lerpf(_arm.rotation.x, 0.0, delta * 8.0)
		for w in _wheels:
			w.rotate_object_local(Vector3.UP, delta * 12.0)
	else:
		_body.position.y = 0.0
		_body.rotation.x = 0.0
		var chopping: bool = r["target"] != -1
		_arm.rotation.x = -absf(sin(_t * 3.5 * Game.chop_mult())) * 1.3 if chopping else lerpf(_arm.rotation.x, 0.0, delta * 6.0)
		_head.rotation.y = 0.0 if chopping else sin(_t * 0.7) * 0.5
	_blink -= delta
	var closed := _blink < 0.0
	for e in _eyes:
		e.scale.y = 0.15 if closed else 1.0
	if _blink < -0.12:
		_blink = randf_range(2.0, 5.0)
