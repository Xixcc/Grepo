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
	if type == "lumber_factory":
		_build_factory()
		return
	if type == "bio_refinery":
		_build_refinery()
		return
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


## Chapter 3 lumber factory: an open steel hall with a conveyor, a big band saw and stacks of
## beams. Same [E] to load wood as the small machines.
func _build_factory() -> void:
	var w := 9.0
	var d := 7.0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(w, 1.3, 2.2)
	cs.shape = shape
	cs.position = Vector3(0, 0.65, 0)
	add_child(cs)
	var steel := Color(0.42, 0.46, 0.5)
	var st := Node3D.new()  # static parts, merged into a few meshes below
	add_child(st)
	Shapes.use("metal")
	for x in [-w / 2, 0.0, w / 2]:
		for z in [-d / 2, d / 2]:
			Shapes.box(st, Vector3(0.3, 5.2, 0.3), steel, Vector3(x, 2.6, z))
	Shapes.box(st, Vector3(w + 0.6, 0.3, d + 0.6), steel.darkened(0.2), Vector3(0, 5.3, 0))
	for k in 4:
		Shapes.prism(st, Vector3(d + 0.6, 0.9, w / 4.0), Color(0.75, 0.42, 0.25), Vector3(-w * 3 / 8 + k * w / 4.0, 5.9, 0), Vector3(0, PI / 2, 0))
	# back wall (corrugated) and side walls half height
	for k in 12:
		Shapes.box(st, Vector3(w / 12.0 - 0.04, 3.2, 0.08), Color(0.6, 0.63, 0.66).darkened(0.05 * (k % 2)), Vector3(-w / 2 + (k + 0.5) * w / 12.0, 1.6, -d / 2))
	Shapes.solid(self, Vector3(w, 5.0, 0.3), Vector3(0, 2.5, -d / 2))
	# conveyor table with rollers
	Shapes.box(st, Vector3(w - 0.6, 0.12, 1.6), Color(0.25, 0.26, 0.28), Vector3(0, 1.05, 0))
	for k in 14:
		var r := Shapes.cyl(st, 0.07, 0.07, 1.5, Color(0.7, 0.72, 0.75), Vector3(-w / 2 + 0.7 + k * 0.6, 1.16, 0), 8)
		r.rotation.x = PI / 2
	for x in [-3.6, -1.2, 1.2, 3.6]:
		for z in [-0.7, 0.7]:
			Shapes.box(st, Vector3(0.12, 1.0, 0.12), Color(0.25, 0.26, 0.28), Vector3(x, 0.5, z))
	# band saw housing
	Shapes.use("paint")
	Shapes.box(st, Vector3(1.4, 2.6, 0.5), Color(0.95, 0.72, 0.18), Vector3(0.8, 2.3, -1.0))
	Shapes.box(st, Vector3(1.4, 0.5, 2.4), Color(0.95, 0.72, 0.18), Vector3(0.8, 3.4, 0))
	Shapes.use("metal")
	Shapes.cyl(st, 0.35, 0.4, 2.6, Color(0.35, 0.35, 0.38), Vector3(w / 2 - 1.0, 6.4, -d / 2 + 1.0), 10)
	Shapes.use("")
	_blade = Node3D.new()
	_blade.position = Vector3(0.8, 1.9, 0)
	add_child(_blade)
	Shapes.use("metal")
	var disc := Shapes.cyl(_blade, 0.75, 0.75, 0.04, Color(0.82, 0.84, 0.88), Vector3.ZERO, 24)
	disc.rotation.x = PI / 2
	Shapes.box(_blade, Vector3(0.1, 1.3, 0.05), Color(0.5, 0.5, 0.55))
	# finished beams stacked at the end
	Shapes.use("planks")
	for i in 9:
		Shapes.box(st, Vector3(2.2, 0.22, 0.22), Color(0.88, 0.72, 0.5), Vector3(w / 2 - 1.6, 0.15 + (i / 3) * 0.24, 2.4 + (i % 3) * 0.26))
	Shapes.use("bark")
	_log_pile = Node3D.new()
	_log_pile.position = Vector3(-w / 2 - 1.0, 0, 0)
	add_child(_log_pile)
	for i in 9:
		var l := Shapes.cyl(_log_pile, 0.22, 0.22, 1.6, Color(0.55, 0.36, 0.2), Vector3(0, 0.23 + (i / 3) * 0.4, -0.5 + (i % 3) * 0.46), 8)
		l.rotation.x = PI / 2
	Shapes.use("")
	_feeder = Node3D.new()
	add_child(_feeder)
	Shapes.use("metal")
	Shapes.box(_feeder, Vector3(0.6, 0.08, 2.6), Color(0.25, 0.25, 0.28), Vector3(-w / 2 - 1.0, 0.7, 2.2))
	Shapes.box(_feeder, Vector3(0.7, 0.35, 0.7), Color(0.95, 0.75, 0.2), Vector3(-w / 2 - 1.0, 0.8, 3.6))
	Shapes.use("")
	StaticBatcher.bake(st)
	_label = Shapes.label(self, "", Vector3(0, 7.2, 0), 48)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	scale = Vector3.ONE * 0.01
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Rocket base biofuel refinery: a wood hopper, two green fermentation tanks, a distillation
## column with a turning fan on top. Same [E] to load wood.
func _build_refinery() -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(6.0, 3.0, 4.0)
	cs.shape = shape
	cs.position = Vector3(0, 1.5, 0)
	add_child(cs)
	var st := Node3D.new()
	add_child(st)
	var steel := Color(0.5, 0.53, 0.57)
	Shapes.use("stone")
	Shapes.box(st, Vector3(6.4, 0.3, 4.4), Color(0.55, 0.55, 0.56), Vector3(0, 0.15, 0))
	Shapes.use("metal")
	for x in [-1.6, 0.2]:
		Shapes.cyl(st, 0.85, 0.85, 3.2, steel.lightened(0.2), Vector3(x, 1.9, -0.4), 16)
		Shapes.cyl(st, 0.9, 0.9, 0.25, steel.darkened(0.2), Vector3(x, 3.55, -0.4), 16)
	Shapes.cyl(st, 0.45, 0.5, 6.0, steel, Vector3(2.0, 3.2, -0.6), 12)
	for k in 4:
		Shapes.cyl(st, 0.55, 0.55, 0.12, steel.darkened(0.25), Vector3(2.0, 1.4 + k * 1.3, -0.6), 12)
	Shapes.box(st, Vector3(4.0, 0.16, 0.16), Color(0.35, 0.36, 0.38), Vector3(0.2, 3.1, 0.6))
	Shapes.box(st, Vector3(0.16, 2.8, 0.16), Color(0.35, 0.36, 0.38), Vector3(-2.6, 1.7, 0.6))
	# hopper the wood goes into
	Shapes.box(st, Vector3(1.4, 0.9, 1.4), Color(0.85, 0.6, 0.18), Vector3(-2.3, 1.9, 1.2))
	Shapes.box(st, Vector3(1.0, 1.0, 1.0), steel.darkened(0.1), Vector3(-2.3, 0.8, 1.2))
	Shapes.use("paint")
	for x in [-1.6, 0.2]:
		Shapes.cyl(st, 0.87, 0.87, 0.5, Color(0.3, 0.62, 0.3), Vector3(x, 2.2, -0.4), 16)
	Shapes.use("")
	StaticBatcher.bake(st)
	_blade = Node3D.new()
	_blade.position = Vector3(2.0, 6.4, -0.6)
	add_child(_blade)
	Shapes.use("metal")
	for k in 3:
		Shapes.box(_blade, Vector3(1.2, 0.04, 0.22), Color(0.85, 0.86, 0.9), Vector3.ZERO, Vector3(0, k * TAU / 3, 0)).position = Vector3(cos(k * TAU / 3), 0, -sin(k * TAU / 3)) * 0.5
	Shapes.use("bark")
	_log_pile = Node3D.new()
	_log_pile.position = Vector3(-2.3, 0, 2.6)
	add_child(_log_pile)
	for i in 6:
		var l := Shapes.cyl(_log_pile, 0.18, 0.18, 1.2, Color(0.55, 0.36, 0.2), Vector3(-0.4 + (i % 3) * 0.4, 0.2 + (i / 3) * 0.34, 0), 8)
		l.rotation.z = PI / 2
	Shapes.use("")
	_feeder = Node3D.new()
	add_child(_feeder)
	Shapes.use("metal")
	Shapes.box(_feeder, Vector3(0.5, 0.08, 2.0), Color(0.25, 0.25, 0.28), Vector3(-3.4, 0.7, 1.6))
	Shapes.use("")
	_label = Shapes.label(self, "", Vector3(0, 7.4, 0), 44)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	scale = Vector3.ONE * 0.01
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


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
		_blade.rotate_object_local(Vector3.UP if type == "bio_refinery" else Vector3.FORWARD, delta * 18.0 * Game.chop_mult())
	var name_key := "ITEM_" + type.to_upper()
	var status := tr("MACHINE_QUEUE") % Num.fmt(floorf(q)) if working else tr("MACHINE_IDLE")
	_label.text = "%s\n%s" % [tr(name_key), status]
	_label.modulate = Color(0.75, 1.0, 0.7) if working else Color(1, 0.85, 0.6)
	var step: float = {"lumber_factory": 300.0, "bio_refinery": 2000.0}.get(type, 8.0)
	for i in _log_pile.get_child_count():
		_log_pile.get_child(i).visible = q > i * step
	_feeder.visible = Game.level("feeder") > 0
