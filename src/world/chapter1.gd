extends LevelBase
## Chapter 1: Home garden. The house (upgrades), the market stall (automation, machines, land),
## the machine yard, buyable fields and a garden full of trees to clear.

const TREE_SEED := 20261213
const TREE_COUNT := 40
const GARDEN_HALF := 26.0
const HOUSE_POS := Vector3(0, 0, -20)
const COUNTER_POS := Vector3(5.5, 0, -4.5)
const GATE_POS := Vector3(0, 0, 26)
const SPAWN := Vector3(0, 0.2, -10)
const YARD_BENCH := [Vector3(12, 0, -11), Vector3(12, 0, -7), Vector3(12, 0, -3)]
const YARD_SAWMILL := [Vector3(18, 0, -10), Vector3(18, 0, -4)]
const CART_POS := Vector3(8.5, 0, -0.5)
const FIELD_POS := [Vector3(-17, 0, -4), Vector3(-17, 0, 6), Vector3(-17, 0, 16)]

var _fields: Array = []


func _init() -> void:
	chapter_number = 1
	area_half = GARDEN_HALF
	spawn = SPAWN
	spawn_yaw = PI
	robot_home = COUNTER_POS + Vector3(-2.0, 0, -2.0)
	yard_bench = YARD_BENCH
	yard_sawmill = YARD_SAWMILL
	cart_pos = CART_POS
	plant_origin = Vector3(-10.5, 0, -14.2)
	tree_styles = {"broad": 0.45, "pine": 0.35, "oak": 0.2}


func build_level() -> void:
	_build_path()
	_build_house()
	var half := GARDEN_HALF
	var col := Color(0.86, 0.75, 0.55)
	build_fence(Vector3(-half, 0, -half), Vector3(half, 0, -half), col)
	build_fence(Vector3(-half, 0, -half), Vector3(-half, 0, half), col)
	build_fence(Vector3(half, 0, -half), Vector3(half, 0, half), col)
	build_fence(Vector3(-half, 0, half), Vector3(half, 0, half), col, GATE_POS)
	build_gate(GATE_POS, "GATE_LABEL", col)
	build_market(COUNTER_POS, PI + 0.6)
	_build_fields()
	spawn_trees(0, TREE_COUNT, Vector3.ZERO, Vector2(GARDEN_HALF - 2, GARDEN_HALF - 2), TREE_SEED, {"small": 0.4, "medium": 0.4, "big": 0.2})
	_spawn_field_trees()
	scatter_nature(34, 4243, GARDEN_HALF - 1.5)
	Props.place(self, "painted_wooden_bench", HOUSE_POS + Vector3(-3.4, 0, 5.0), 0.0)
	Props.place(self, "planter_box_01", HOUSE_POS + Vector3(3.6, 0, 4.6), 0.0)


func grass_blocked(p: Vector3) -> bool:
	if absf(p.x - HOUSE_POS.x) < 5.3 and absf(p.z - HOUSE_POS.z) < 3.9:
		return true
	if absf(p.x) < 0.8 and p.z > HOUSE_POS.z + 3.0 and p.z < GATE_POS.z:
		return true
	for f in FIELD_POS:
		if absf(p.x - f.x) < 4.0 and absf(p.z - f.z) < 3.5:
			return true
	return false


func tree_blocked(p: Vector3) -> bool:
	if absf(p.x - HOUSE_POS.x) < 7.5 and absf(p.z - HOUSE_POS.z) < 6.5:
		return true
	if p.distance_to(COUNTER_POS) < 4.5 or p.distance_to(SPAWN) < 4.0 or p.distance_to(GATE_POS) < 4.0:
		return true
	if absf(p.x) < 1.6 and p.z > HOUSE_POS.z:
		return true  # keep the path free
	if absf(p.x + 7.0) < 4.0 and absf(p.z + 13.5) < 2.0:
		return true  # plant bed
	if p.x > 8.0 and p.x < 22.0 and p.z > -14.0 and p.z < 2.0:
		return true  # machine yard
	if p.x < -11.5 and p.z > -9.5 and p.z < 21.5:
		return true  # fields
	return false


func _build_path() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var z := HOUSE_POS.z + 5.0
	Shapes.use("stone")
	while z < GATE_POS.z:
		var c := CylinderMesh.new()
		c.top_radius = rng.randf_range(0.42, 0.58)
		c.bottom_radius = c.top_radius + 0.04
		c.height = 0.08
		c.radial_segments = 7
		Shapes.mesh(self, c, Color(0.72, 0.7, 0.66).lightened(rng.randf() * 0.08), Vector3(rng.randf_range(-0.4, 0.4), 0.03, z), Vector3(0, rng.randf() * TAU, 0))
		z += 1.3
	Shapes.use("")


func _build_house() -> void:
	var h := Node3D.new()
	h.position = HOUSE_POS
	add_child(h)
	var w := 10.0
	var d := 7.0
	var front := d / 2
	# walls: plaster with dark timber frame
	Shapes.use("plaster")
	Shapes.box(h, Vector3(w, 4, d), Color(0.97, 0.92, 0.8), Vector3(0, 2, 0))
	Shapes.solid(h, Vector3(w, 4, d), Vector3(0, 2, 0))
	Shapes.use("planks")
	var beam := Color(0.42, 0.27, 0.16)
	for x in [-w / 2, -1.6, 1.6, w / 2]:
		Shapes.box(h, Vector3(0.25, 4.0, 0.12), beam, Vector3(x, 2, front + 0.02))
	Shapes.box(h, Vector3(w + 0.1, 0.25, 0.14), beam, Vector3(0, 3.95, front + 0.02))
	Shapes.box(h, Vector3(w + 0.1, 0.25, 0.14), beam, Vector3(0, 0.15, front + 0.02))
	# stone foundation
	Shapes.use("stone")
	Shapes.box(h, Vector3(w + 0.3, 0.5, d + 0.3), Color(0.66, 0.63, 0.58), Vector3(0, 0.2, 0))
	# tiled roof: two slanted slabs + gable triangles
	Shapes.use("tiles")
	var roof := Color(0.85, 0.36, 0.24)
	var slope := atan2(2.4, d / 2 + 0.6)
	var slab := Vector3(w + 1.0, 0.22, sqrt(pow(d / 2 + 0.6, 2) + 2.4 * 2.4) + 0.2)
	Shapes.box(h, slab, roof, Vector3(0, 5.25, d / 4 + 0.3), Vector3(slope, 0, 0))
	Shapes.box(h, slab, roof.darkened(0.08), Vector3(0, 5.25, -d / 4 - 0.3), Vector3(-slope, 0, 0))
	Shapes.use("plaster")
	Shapes.prism(h, Vector3(d, 2.4, w - 0.05), Color(0.97, 0.92, 0.8), Vector3(0, 5.2, 0), Vector3(0, PI / 2, 0))
	Shapes.use("stone")
	Shapes.box(h, Vector3(0.9, 2.4, 0.9), Color(0.6, 0.4, 0.34), Vector3(3, 6.4, -1.2))
	# door, step and porch roof
	Shapes.use("planks")
	Shapes.box(h, Vector3(1.4, 2.4, 0.12), Color(0.52, 0.3, 0.17), Vector3(0, 1.45, front + 0.06))
	Shapes.ball(h, 0.07, Color(1, 0.85, 0.3), Vector3(0.5, 1.4, front + 0.15))
	Shapes.use("stone")
	Shapes.box(h, Vector3(3, 0.2, 1.6), Color(0.7, 0.67, 0.62), Vector3(0, 0.1, front + 0.8))
	Shapes.use("planks")
	Shapes.box(h, Vector3(3.2, 0.12, 1.8), beam, Vector3(0, 3.0, front + 0.9), Vector3(-0.2, 0, 0))
	for x in [-1.4, 1.4]:
		Shapes.box(h, Vector3(0.14, 3.0, 0.14), beam, Vector3(x, 1.5, front + 1.6))
	# windows with frames, shutters and flower boxes
	for x in [-3.3, 3.3]:
		Shapes.use("")
		Shapes.box(h, Vector3(1.5, 1.2, 0.08), Color(0.55, 0.8, 0.98), Vector3(x, 2.3, front + 0.06))
		Shapes.use("planks")
		Shapes.box(h, Vector3(1.7, 0.12, 0.16), Color(0.98, 0.96, 0.9), Vector3(x, 2.95, front + 0.08))
		Shapes.box(h, Vector3(0.1, 1.2, 0.14), Color(0.98, 0.96, 0.9), Vector3(x, 2.3, front + 0.08))
		for sx in [-1.05, 1.05]:
			Shapes.box(h, Vector3(0.5, 1.3, 0.08), Color(0.3, 0.55, 0.45), Vector3(x + sx, 2.3, front + 0.1))
		Shapes.box(h, Vector3(1.7, 0.3, 0.35), Color(0.6, 0.38, 0.22), Vector3(x, 1.55, front + 0.25))
		Shapes.use("")
		for k in 5:
			var fc: Color = [Color(1, 0.4, 0.45), Color(1, 0.85, 0.3), Color(0.95, 0.6, 1)][k % 3]
			Shapes.ball(h, 0.11, fc, Vector3(x - 0.6 + k * 0.3, 1.8, front + 0.3))
	Shapes.use("")
	Shapes.label(h, tr("HOUSE_SIGN"), Vector3(0, 3.5, front + 1.7), 56, Color(1, 0.95, 0.75)).billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	# firewood stack by the wall
	Shapes.use("bark")
	for i in 12:
		var lg := Shapes.cyl(h, 0.13, 0.13, 1.1, Color(0.55, 0.37, 0.22).lightened((i % 3) * 0.04), Vector3(-w / 2 - 0.5, 0.15 + (i / 4) * 0.25, 1.4 - (i % 4) * 0.27), 10)
		lg.rotation.x = PI / 2
	Shapes.use("planks")
	Shapes.box(h, Vector3(0.9, 0.08, 1.4), beam, Vector3(-w / 2 - 0.5, 1.05, 1.0), Vector3(0, 0, 0.25))
	Shapes.use("")
	# the door is the upgrade menu
	add_house_door(HOUSE_POS + Vector3(0, 0, front + 0.5))


func _build_fields() -> void:
	for i in FIELD_POS.size():
		var f := FieldPlot.new()
		f.position = FIELD_POS[i]
		add_child(f)
		f.build(i)
		_fields.append(f)


func _spawn_field_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = TREE_SEED + 7
	for i in _fields.size():
		var spots: Array[Vector3] = _fields[i].spots()
		for k in spots.size():
			var id := 1000 + i * 10 + k
			add_tree(id, "sapling", spots[k], rng, i)
