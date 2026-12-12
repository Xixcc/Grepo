class_name FieldPlot
extends Node3D
## A buyable field. Shows a "for sale" sign until bought; then its saplings grow and regrow.

var index := 0
var size := Vector2(8, 7)
var _sign: Node3D
var _sign_label: Label3D


func build(p_index: int) -> void:
	index = p_index
	Shapes.use("dirt")
	Shapes.box(self, Vector3(size.x, 0.06, size.y), Color(0.55, 0.4, 0.27), Vector3(0, 0.03, 0))
	Shapes.use("planks")
	var post := Color(0.6, 0.45, 0.28)
	for x in [-size.x / 2, size.x / 2]:
		for z in [-size.y / 2, size.y / 2]:
			Shapes.box(self, Vector3(0.14, 0.7, 0.14), post, Vector3(x, 0.35, z))
	for z in [-size.y / 2, size.y / 2]:
		Shapes.box(self, Vector3(size.x, 0.08, 0.06), post, Vector3(0, 0.5, z))
	for x in [-size.x / 2, size.x / 2]:
		Shapes.box(self, Vector3(0.06, 0.08, size.y), post, Vector3(x, 0.5, 0))
	_sign = Node3D.new()
	_sign.position = Vector3(size.x / 2 + 0.6, 0, 0)
	add_child(_sign)
	Shapes.box(_sign, Vector3(0.12, 1.6, 0.12), post, Vector3(0, 0.8, 0))
	Shapes.box(_sign, Vector3(0.1, 0.8, 1.4), Color(0.95, 0.85, 0.6), Vector3(0, 1.5, 0))
	Shapes.use("")
	_sign_label = Shapes.label(_sign, "", Vector3(0, 2.4, 0), 40, Color(1, 0.95, 0.7))
	_sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED


## World positions of this field's sapling spots (3 x 2 grid).
func spots() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in 6:
		out.append(global_position + Vector3(-2.6 + (i % 3) * 2.6, 0, -1.6 + (i / 3) * 3.2))
	return out


func _process(_d: float) -> void:
	var bought := Game.level("field") > index
	_sign.visible = not bought
	if not bought:
		var next := Game.level("field") == index
		var price: float = Game.item_info("field", Net.local_id())["price"] if next else 0.0
		_sign_label.text = tr("FIELD_FOR_SALE") + ("\n" + Num.fmt(price) + " " + tr("CURRENCY") if next else "")
