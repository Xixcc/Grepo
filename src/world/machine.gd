class_name MachineNode
extends Interactable
## A wood-processing machine (planing bench / sawmill). Press E to load the team's raw wood;
## it turns wood into a more valuable product over time (simulated in Game).

var index := 0
var type := "bench"
var _blade: Node3D
var _log_pile: Node3D
var _label: Label3D
var _feeder: Node3D


func build(p_index: int, p_type: String) -> void:
	index = p_index
	type = p_type
	var big := type == "sawmill"
	var w := 2.6 if big else 2.0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(w, 1.2, 1.3)
	cs.shape = shape
	cs.position.y = 0.6
	add_child(cs)
	Shapes.use("planks")
	Shapes.box(self, Vector3(w, 0.12, 1.2), Color(0.78, 0.58, 0.38), Vector3(0, 0.95, 0))
	for x in [-w / 2 + 0.12, w / 2 - 0.12]:
		for z in [-0.48, 0.48]:
			Shapes.box(self, Vector3(0.12, 0.95, 0.12), Color(0.55, 0.38, 0.22), Vector3(x, 0.47, z))
	Shapes.use("metal")
	if big:
		Shapes.box(self, Vector3(1.0, 1.1, 1.1), Color(0.85, 0.45, 0.2), Vector3(w / 2 - 0.55, 1.55, 0))
		Shapes.cyl(self, 0.12, 0.14, 1.4, Color(0.35, 0.35, 0.38), Vector3(w / 2 - 0.4, 2.6, -0.3), 8)
	else:
		Shapes.box(self, Vector3(0.5, 0.45, 0.7), Color(0.3, 0.6, 0.85), Vector3(w / 2 - 0.4, 1.24, 0))
	_blade = Node3D.new()
	_blade.position = Vector3(0, 1.15, 0)
	add_child(_blade)
	var disc := Shapes.cyl(_blade, 0.42 if big else 0.3, 0.42 if big else 0.3, 0.03, Color(0.82, 0.84, 0.88), Vector3.ZERO, 16)
	disc.rotation.x = PI / 2
	Shapes.box(_blade, Vector3(0.06, 0.7 if big else 0.5, 0.035), Color(0.5, 0.5, 0.55))
	Shapes.use("bark")
	_log_pile = Node3D.new()
	_log_pile.position = Vector3(-w / 2 - 0.5, 0, 0)
	add_child(_log_pile)
	for i in 6:
		var l := Shapes.cyl(_log_pile, 0.16, 0.16, 1.0, Color(0.55, 0.36, 0.2), Vector3(0, 0.17 + (i / 3) * 0.3, -0.35 + (i % 3) * 0.34), 8)
		l.rotation.x = PI / 2
	Shapes.use("")
	_feeder = Node3D.new()
	add_child(_feeder)
	Shapes.use("metal")
	Shapes.box(_feeder, Vector3(0.5, 0.08, 2.2), Color(0.25, 0.25, 0.28), Vector3(-w / 2 - 0.5, 0.65, 1.6))
	Shapes.box(_feeder, Vector3(0.6, 0.3, 0.6), Color(0.95, 0.75, 0.2), Vector3(-w / 2 - 0.5, 0.75, 2.8))
	Shapes.use("")
	_label = Shapes.label(self, "", Vector3(0, 2.6 if not big else 3.6, 0), 40)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	scale = Vector3.ONE * 0.01
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func hint() -> String:
	return tr("HINT_MACHINE") % Num.fmt(floorf(Game.wood))


func interact(_player: Node) -> void:
	var before := Game.wood
	Game.request_deposit(index)
	if Game.wood < before:
		Music.sfx("pop", -6.0)


func _process(delta: float) -> void:
	if index >= Game.machines.size():
		return
	var m: Dictionary = Game.machines[index]
	var q := float(m["queue"])
	var working := q >= 1.0
	if working:
		_blade.rotate_object_local(Vector3.FORWARD, delta * 18.0 * Game.chop_mult())
	var name_key := "ITEM_" + type.to_upper()
	var status := tr("MACHINE_QUEUE") % Num.fmt(floorf(q)) if working else tr("MACHINE_IDLE")
	_label.text = "%s\n%s" % [tr(name_key), status]
	_label.modulate = Color(0.75, 1.0, 0.7) if working else Color(1, 0.85, 0.6)
	for i in _log_pile.get_child_count():
		_log_pile.get_child(i).visible = q > i * 8.0
	_feeder.visible = Game.level("feeder") > 0
