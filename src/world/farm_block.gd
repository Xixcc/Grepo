class_name FarmBlock
extends Node3D
## One block of the tree factory: a fenced soil bed with 2 x 4 tree spots. Until it's built
## it shows a "for sale" sign with its price.

const SIZE := Vector2(12.4, 5.2)

## 0 = comes with the factory, 1.. = expansions (farm_plot levels).
var block := 0
var _sign: Node3D
var _sign_label: Label3D
var _soil: Node3D


func build(p_block: int) -> void:
	block = p_block
	_soil = Node3D.new()
	add_child(_soil)
	Shapes.use("dirt")
	Shapes.box(_soil, Vector3(SIZE.x, 0.1, SIZE.y), Color(0.42, 0.3, 0.2), Vector3(0, 0.05, 0))
	# furrows
	for z in [-1.5, 1.5]:
		Shapes.box(_soil, Vector3(SIZE.x - 0.6, 0.08, 0.5), Color(0.36, 0.25, 0.16), Vector3(0, 0.1, z))
	Shapes.use("planks")
	var edges := Node3D.new()
	add_child(edges)
	var edge := Color(0.6, 0.44, 0.27)
	for z in [-SIZE.y / 2, SIZE.y / 2]:
		Shapes.box(edges, Vector3(SIZE.x, 0.28, 0.18), edge, Vector3(0, 0.14, z))
	for x in [-SIZE.x / 2, SIZE.x / 2]:
		Shapes.box(edges, Vector3(0.18, 0.28, SIZE.y), edge, Vector3(x, 0.14, 0))
	_sign = Node3D.new()
	_sign.position = Vector3(SIZE.x / 2 + 0.7, 0, 0)
	add_child(_sign)
	Shapes.box(_sign, Vector3(0.12, 1.6, 0.12), edge, Vector3(0, 0.8, 0))
	Shapes.box(_sign, Vector3(0.1, 0.8, 1.4), Color(0.95, 0.85, 0.6), Vector3(0, 1.5, 0))
	Shapes.use("")
	_sign_label = Shapes.label(_sign, "", Vector3(0, 2.4, 0), 40, Color(1, 0.95, 0.7))
	_sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	StaticBatcher.bake(_soil)
	StaticBatcher.bake(edges)
	StaticBatcher.bake(_sign)
	refresh()


## Local positions of the tree spots.
static func spots() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in 8:
		out.append(Vector3(-4.5 + (i % 4) * 3.0, 0, -1.4 + (i / 4) * 2.8))
	return out


func refresh() -> void:
	var built := Game.farm_blocks() > block
	_sign.visible = not built
	_soil.visible = built or block == 0
	if built:
		return
	var price := 0.0
	if block == 0:
		price = Game.item_info("tree_farm", Net.local_id())["price"]
	elif Game.farm_built() and Game.level("farm_plot") == block - 1:
		price = Game.item_info("farm_plot", Net.local_id())["price"]
	_sign_label.text = tr("FARM_FOR_SALE") + ("\n" + Num.fmt(price) + " " + tr("CURRENCY") if price > 0.0 else "")
