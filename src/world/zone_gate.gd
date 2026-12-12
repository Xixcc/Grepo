class_name ZoneGate
extends Interactable
## The gate into the next zone. Locked until the team buys it with money (and keeps the air
## breathable); then the doors swing open and stay open. A gate to a zone that doesn't exist
## yet just says "coming soon".

## Zone this gate leads into.
var to_zone := 2
var _doors: Array[Node3D] = []
var _shape: CollisionShape3D
var _sign: Label3D
var _open := false


func build(p_to_zone: int, title_key: String, col: Color, metal := false) -> void:
	to_zone = p_to_zone
	_shape = CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(4, 2.6, 0.4)
	_shape.shape = shape
	_shape.position.y = 1.3
	add_child(_shape)
	Shapes.use("metal" if metal else "planks")
	for x in [-2.1, 2.1]:
		Shapes.box(self, Vector3(0.32, 3.2, 0.32), col.darkened(0.25), Vector3(x, 1.6, 0))
		Shapes.box(self, Vector3(0.42, 0.14, 0.42), col.darkened(0.1), Vector3(x, 3.25, 0))
	Shapes.box(self, Vector3(4.6, 0.32, 0.3), col.darkened(0.25), Vector3(0, 3.05, 0))
	# two swinging door leaves, hinged at the posts
	for side in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.position = Vector3(side * 1.95, 0, 0)
		add_child(hinge)
		for i in 3:
			Shapes.box(hinge, Vector3(0.5, 1.9, 0.08), col, Vector3(-side * (0.32 + i * 0.6), 1.05, 0))
		Shapes.box(hinge, Vector3(1.85, 0.14, 0.12), col.darkened(0.15), Vector3(-side * 0.95, 1.6, 0.04))
		Shapes.box(hinge, Vector3(1.85, 0.14, 0.12), col.darkened(0.15), Vector3(-side * 0.95, 0.5, 0.04))
		_doors.append(hinge)
	Shapes.use("")
	Shapes.label(self, tr(title_key), Vector3(0, 3.75, 0.2), 52, Color(1, 0.95, 0.75))
	_sign = Shapes.label(self, "", Vector3(0, 2.35, 0.25), 34, Color(1, 0.9, 0.55))
	_sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	refresh(false)


func hint() -> String:
	if Game.zone_open(to_zone):
		return ""
	if not Balance.data["chapters"].has(str(to_zone)) or Game.chapter < to_zone - 1:
		return tr("HINT_GATE_SOON")
	if Game.can_open_gate():
		return tr("HINT_GATE_BUY") % [Num.fmt(Game.gate_price()), tr("CURRENCY")]
	if Game.oxygen < Game.oxygen_goal():
		return tr("HINT_GATE_AIR") % int(Game.oxygen_goal())
	return tr("HINT_GATE_MONEY") % [Num.fmt(Game.gate_price()), tr("CURRENCY")]


func interact(_player: Node) -> void:
	if Game.chapter == to_zone - 1 and Game.can_open_gate():
		Game.request_open_gate()


## Opens the doors once the zone is open (animated when it happens in front of the player).
func refresh(animate := true) -> void:
	var open: bool = Game.zone_open(to_zone)
	var exists: bool = Balance.data["chapters"].has(str(to_zone))
	if not open:
		var price: float = Game.gate_price() if Game.chapter == to_zone - 1 else 0.0
		_sign.text = (Num.fmt(price) + " " + tr("CURRENCY")) if exists and price > 0.0 else (tr("GATE_SOON") if not exists else "")
	if open == _open:
		return
	_open = open
	_sign.text = ""
	_shape.disabled = open
	for i in _doors.size():
		var target := Vector3(0, (1.0 if i == 0 else -1.0) * 1.7, 0) if open else Vector3.ZERO
		if animate:
			create_tween().tween_property(_doors[i], "rotation", target, 1.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			_doors[i].rotation = target
