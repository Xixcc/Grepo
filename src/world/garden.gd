class_name GardenZone
extends Zone
## Chapter 1: the home garden. The house (upgrades), the market stall (automation, machines),
## the machine yard, the tree factory and a garden full of trees. Its north gate leads into the
## park once the team can pay for it.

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
const PLANT_ORIGIN := Vector3(-10.5, 0, -14.2)
## Tree factory: office + four blocks of eight trees.
const FARM_OFFICE := Vector3(-18, 0, -7.5)
const FARM_BLOCKS := [Vector3(-18, 0, 0.5), Vector3(-18, 0, 7.3), Vector3(-18, 0, 14.1), Vector3(-18, 0, 20.9)]
const FARM_FIRST_ID := 2000

var gate: ZoneGate
var _blocks: Array = []
var _office_sign: Label3D
var _office_built: Node3D
var _office_site: Node3D


func _init() -> void:
	number = 1
	half = Vector2(GARDEN_HALF, GARDEN_HALF)
	tree_styles = {"broad": 0.45, "pine": 0.35, "oak": 0.2}


func build() -> void:
	_build_path()
	_build_house()
	var col := Color(0.86, 0.75, 0.55)
	var h := GARDEN_HALF
	build_fence(Vector3(-h, 0, -h), Vector3(h, 0, -h), col)
	build_fence(Vector3(-h, 0, -h), Vector3(-h, 0, h), col)
	build_fence(Vector3(h, 0, -h), Vector3(h, 0, h), col)
	build_fence(Vector3(-h, 0, h), Vector3(h, 0, h), col, GATE_POS, 2.6)
	gate = ZoneGate.new()
	gate.position = GATE_POS
	add_child(gate)
	gate.build(2, "GATE_LABEL_PARK", col)
	build_market(COUNTER_POS, PI + 0.6)
	_build_farm()
	spawn_trees(0, TREE_COUNT, Vector3.ZERO, Vector2(GARDEN_HALF - 2, GARDEN_HALF - 2), TREE_SEED, {"small": 0.4, "medium": 0.4, "big": 0.2})
	_spawn_farm_trees()
	scatter_nature(30, 4243, GARDEN_HALF - 1.5)
	Props.place(self, "painted_wooden_bench", HOUSE_POS + Vector3(-3.4, 0, 5.0), 0.0)
	Props.place(self, "planter_box_01", HOUSE_POS + Vector3(3.6, 0, 4.6), 0.0)


func sync_visuals() -> void:
	gate.refresh()
	for b in _blocks:
		b.refresh()
	var built := Game.farm_built()
	_office_built.visible = built
	_office_site.visible = not built


func grass_blocked(p: Vector3) -> bool:
	if absf(p.x - HOUSE_POS.x) < 5.3 and absf(p.z - HOUSE_POS.z) < 3.9:
		return true
	if absf(p.x) < 0.8 and p.z > HOUSE_POS.z + 3.0:
		return true
	for b in FARM_BLOCKS:
		if absf(p.x - b.x) < 6.4 and absf(p.z - b.z) < 2.8:
			return true
	if absf(p.x - FARM_OFFICE.x) < 3.4 and absf(p.z - FARM_OFFICE.z) < 2.4:
		return true
	return false


func tree_blocked(p: Vector3) -> bool:
	if absf(p.x - HOUSE_POS.x) < 7.5 and absf(p.z - HOUSE_POS.z) < 6.5:
		return true
	if p.distance_to(COUNTER_POS) < 4.5 or p.distance_to(SPAWN) < 4.0 or p.distance_to(GATE_POS) < 4.5:
		return true
	if absf(p.x) < 1.6 and p.z > HOUSE_POS.z:
		return true  # keep the path free
	if absf(p.x + 7.0) < 4.0 and absf(p.z + 13.5) < 2.0:
		return true  # plant bed
	if p.x > 8.0 and p.x < 22.0 and p.z > -14.0 and p.z < 2.0:
		return true  # machine yard
	if p.x < -10.5 and p.z > -11.5:
		return true  # tree factory
	return false


# ------------------------------------------------------------------ tree factory

func _build_farm() -> void:
	for i in FARM_BLOCKS.size():
		var b := FarmBlock.new()
		b.position = FARM_BLOCKS[i]
		add_child(b)
		b.build(i)
		_blocks.append(b)
	# office: an interactable kiosk; looks like a building site until the factory is bought
	var office := Interactable.new()
	office.position = FARM_OFFICE
	office.hint_key = "HINT_FARM"
	add_child(office)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(5.6, 3.0, 3.6)
	cs.shape = shape
	cs.position.y = 1.5
	office.add_child(cs)
	office.used.connect(func(_p: Node) -> void: level.hud.open_farm())
	_office_site = Node3D.new()
	office.add_child(_office_site)
	Shapes.use("planks")
	for i in 5:
		Shapes.box(_office_site, Vector3(3.0, 0.12, 0.3), Color(0.82, 0.66, 0.45), Vector3(-0.8, 0.1 + i * 0.13, -0.6 + (i % 2) * 0.1), Vector3(0, 0.05 * i, 0))
	Shapes.box(_office_site, Vector3(0.12, 1.8, 0.12), Color(0.55, 0.4, 0.25), Vector3(1.6, 0.9, 0.9))
	Shapes.box(_office_site, Vector3(1.8, 1.0, 0.1), Color(0.97, 0.88, 0.62), Vector3(1.6, 1.9, 0.92))
	Shapes.use("paint")
	for k in 4:
		Shapes.box(_office_site, Vector3(0.5, 0.7, 0.5), Color(1.0, 0.55, 0.15), Vector3(-2.4 + k * 1.6, 0.35, 1.6))
		Shapes.box(_office_site, Vector3(0.52, 0.1, 0.52), Color(0.98, 0.98, 0.95), Vector3(-2.4 + k * 1.6, 0.5, 1.6))
	Shapes.use("")
	_office_built = Node3D.new()
	office.add_child(_office_built)
	# greenhouse: glass box in a green frame, a water tank and a sapling conveyor
	Shapes.use("metal")
	var frame := Color(0.22, 0.45, 0.3)
	for x in [-2.6, 0.0, 2.6]:
		for z in [-1.6, 1.6]:
			Shapes.box(_office_built, Vector3(0.12, 2.6, 0.12), frame, Vector3(x, 1.3, z))
	for z in [-1.6, 1.6]:
		Shapes.box(_office_built, Vector3(5.4, 0.12, 0.12), frame, Vector3(0, 2.6, z))
	Shapes.prism(_office_built, Vector3(3.4, 0.9, 5.4), frame.lightened(0.1), Vector3(0, 3.05, 0), Vector3(0, PI / 2, 0))
	var glass := Shapes.box(_office_built, Vector3(5.2, 2.5, 3.1), Color(0.8, 0.95, 1.0), Vector3(0, 1.28, 0))
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.78, 0.95, 1.0, 0.22)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.roughness = 0.05
	glass.material_override = gm
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Shapes.cyl(_office_built, 0.7, 0.7, 2.2, Color(0.35, 0.55, 0.75), Vector3(3.6, 1.1, -0.6), 14)
	Shapes.use("planks")
	for k in 3:
		Shapes.box(_office_built, Vector3(4.4, 0.7, 0.7), Color(0.6, 0.44, 0.27), Vector3(0, 0.35, -0.9 + k * 0.9))
	Shapes.use("")
	for k in 9:
		var leaf := Shapes.ball(_office_built, 0.2, Color(0.35, 0.68, 0.28), Vector3(-1.8 + (k % 5) * 0.9, 0.85, -0.9 + (k / 5) * 1.8))
		leaf.material_override = Shapes.leaf_mat(Color(0.35, 0.68, 0.28), 2.0)
	StaticBatcher.bake(_office_built)
	StaticBatcher.bake(_office_site)
	_office_sign = Shapes.label(office, tr("FARM_SIGN"), Vector3(0, 4.1, 0), 56, Color(0.85, 1.0, 0.7))
	_office_sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	Game.farm_home = to_global(FARM_OFFICE + Vector3(-1.5, 0, 3.2))


func _spawn_farm_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = TREE_SEED + 7
	var id := FARM_FIRST_ID
	for i in FARM_BLOCKS.size():
		for s in FarmBlock.spots():
			add_tree(id, "farm", FARM_BLOCKS[i] + s, rng, i)
			id += 1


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
