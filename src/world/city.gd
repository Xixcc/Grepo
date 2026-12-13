class_name CityZone
extends Zone
## Chapter 3: the city garden, behind the park's north gate. Old streets, brick blocks and a
## scrap yard between the trees. Trees here are tough but give a lot of wood; scrap heaps give
## metal, which the new city machines need (electrolysis, cutting machines, lumber factory).
## Goal: build the lumber factory, chop the wood target and hold the air at 60% for 5 minutes.

const HALF := 36.0
const TREE_SEED := 20261215
const TREE_COUNT := 94
const FIRST_TREE_ID := 300
const SCRAP_FIRST_ID := 3000
const STREET_W := 6.0
const GATE_IN := Vector3(0, 0, -HALF)
const GATE_OUT := Vector3(0, 0, HALF)
const WORKSHOP_POS := Vector3(-17, 0, -26)
const KIOSK_POS := Vector3(8, 0, -27)
const FACTORY_POS := Vector3(16, 0, 15)
const ELECTRO_ORIGIN := Vector3(-24, 0, -11)
const GARDEN_POS := Vector3(-16, 0, 28)
## Big bio-domes (chapter 3+): two rows in the north-west block.
const DOME_SPOTS := [Vector3(-8.8, 0, 11.0), Vector3(-15.3, 0, 11.0), Vector3(-21.8, 0, 11.0),
	Vector3(-8.8, 0, 18.0), Vector3(-15.3, 0, 18.0), Vector3(-21.8, 0, 18.0)]
const DOME_YARD := Rect2(-25.2, 7.4, 19.8, 14.4)
const SCRAP_YARD := Rect2(10, -34, 17, 22)
const SCRAP := [Vector3(14, 0, -31), Vector3(19, 0, -29), Vector3(24, 0, -31), Vector3(16, 0, -24),
	Vector3(21, 0, -22), Vector3(25, 0, -26), Vector3(13, 0, -17), Vector3(19, 0, -15), Vector3(24, 0, -18),
	Vector3(-24, 0, 27), Vector3(-9, 0, 30), Vector3(10, 0, 30)]
const BLOCK_Z := [-24.0, -9.0, 7.0, 23.0]

var gate: ZoneGate
var _site: Node3D
var _electro_nodes: Array = []
var _bubbles: Array[CPUParticles3D] = []


func _init() -> void:
	number = 3
	half = Vector2(HALF, HALF)
	tree_styles = {"broad": 0.35, "poplar": 0.3, "birch": 0.2, "oak": 0.15}


func build() -> void:
	_build_streets()
	_build_blocks()
	_build_workshop()
	build_market(KIOSK_POS, PI)
	var col := Color(0.2, 0.22, 0.25)
	iron_fence(Vector3(-HALF, 0, -HALF), Vector3(HALF, 0, -HALF), col, GATE_IN)
	iron_fence(Vector3(-HALF, 0, HALF), Vector3(HALF, 0, HALF), col, GATE_OUT)
	iron_fence(Vector3(-HALF, 0, -HALF), Vector3(-HALF, 0, HALF), col)
	iron_fence(Vector3(HALF, 0, -HALF), Vector3(HALF, 0, HALF), col)
	_entrance_arch(GATE_IN)
	gate = ZoneGate.new()
	gate.position = GATE_OUT
	add_child(gate)
	gate.build(4, "GATE_LABEL_ROCKET", Color(0.32, 0.34, 0.38), true)
	_build_scrap_yard()
	_build_factory_site()
	_build_community_garden()
	build_pod_yard(DOME_SPOTS, true, "DOME_YARD_SIGN", Vector3(-15.3, 0, 6.2))
	_build_street_furniture()
	var rng := RandomNumberGenerator.new()
	rng.seed = 991
	for i in SCRAP.size():
		add_tree(SCRAP_FIRST_ID + i, "scrap", SCRAP[i], rng)
	spawn_trees(FIRST_TREE_ID, TREE_COUNT, Vector3.ZERO, Vector2(HALF - 3.0, HALF - 3.0), TREE_SEED, {"small": 0.3, "medium": 0.45, "big": 0.25}, 2.9)
	scatter_nature(24, 515, HALF - 3.0)


func factory_spot() -> Vector3:
	return to_global(FACTORY_POS)


func _on_street(p: Vector3, margin := 0.0) -> bool:
	var w := STREET_W / 2 + margin
	return absf(p.x) < w or absf(p.z) < w


func grass_blocked(p: Vector3) -> bool:
	if _on_street(p, 1.4):
		return true
	if absf(p.x) > HALF - 9.0:
		return true  # building rows
	if SCRAP_YARD.grow(0.5).has_point(Vector2(p.x, p.z)):
		return true
	if absf(p.x - WORKSHOP_POS.x) < 5.5 and absf(p.z - WORKSHOP_POS.z) < 4.5:
		return true
	if absf(p.x - FACTORY_POS.x) < 7.0 and absf(p.z - FACTORY_POS.z) < 6.0:
		return true
	if absf(p.x - ELECTRO_ORIGIN.x - 2.4) < 4.6 and absf(p.z - ELECTRO_ORIGIN.z - 1.2) < 3.4:
		return true
	if DOME_YARD.grow(0.6).has_point(Vector2(p.x, p.z)):
		return true
	return false


func tree_blocked(p: Vector3) -> bool:
	if _on_street(p, 2.2) or absf(p.x) > HALF - 9.5:
		return true
	if SCRAP_YARD.grow(2.0).has_point(Vector2(p.x, p.z)):
		return true
	for s in SCRAP:
		if p.distance_to(s) < 3.2:
			return true
	if absf(p.x - WORKSHOP_POS.x) < 7.0 and absf(p.z - WORKSHOP_POS.z) < 6.5:
		return true
	if p.distance_to(KIOSK_POS) < 5.0 or p.distance_to(GATE_IN) < 5.0 or p.distance_to(GATE_OUT) < 5.0:
		return true
	if absf(p.x - FACTORY_POS.x) < 8.5 and absf(p.z - FACTORY_POS.z) < 7.5:
		return true
	if absf(p.x - ELECTRO_ORIGIN.x - 2.4) < 6.0 and absf(p.z - ELECTRO_ORIGIN.z - 1.2) < 5.0:
		return true
	if absf(p.x - GARDEN_POS.x) < 6.5 and absf(p.z - GARDEN_POS.z) < 5.5:
		return true
	if DOME_YARD.grow(1.8).has_point(Vector2(p.x, p.z)):
		return true
	return false


# ------------------------------------------------------------------ building

func _build_streets() -> void:
	var asphalt := Color(0.3, 0.31, 0.33)
	var walk := Color(0.7, 0.68, 0.64)
	Shapes.use("stone")
	var length := HALF * 2.0
	# sidewalks under, asphalt on top
	Shapes.box(self, Vector3(STREET_W + 2.4, 0.06, length), walk, Vector3(0, 0.03, 0))
	Shapes.box(self, Vector3(length, 0.06, STREET_W + 2.4), walk, Vector3(0, 0.03, 0))
	Shapes.use("")
	Shapes.box(self, Vector3(STREET_W, 0.08, length), asphalt, Vector3(0, 0.05, 0))
	Shapes.box(self, Vector3(length, 0.08, STREET_W), asphalt, Vector3(0, 0.05, 0))
	# kerbs and lane dashes
	Shapes.use("stone")
	for side in [-1.0, 1.0]:
		for k in [-1.0, 1.0]:
			var along := HALF / 2 + STREET_W / 4
			Shapes.box(self, Vector3(0.22, 0.14, HALF - STREET_W / 2 - 0.4), walk.darkened(0.2), Vector3(k * STREET_W / 2, 0.07, side * along))
			Shapes.box(self, Vector3(HALF - STREET_W / 2 - 0.4, 0.14, 0.22), walk.darkened(0.2), Vector3(side * along, 0.07, k * STREET_W / 2))
	Shapes.use("")
	var paint := Color(0.95, 0.9, 0.7)
	var d := STREET_W / 2 + 1.5
	while d < HALF - 1.0:
		for side in [-1.0, 1.0]:
			Shapes.box(self, Vector3(0.16, 0.02, 1.4), paint, Vector3(0, 0.1, side * d))
			Shapes.box(self, Vector3(1.4, 0.02, 0.16), paint, Vector3(side * d, 0.1, 0))
		d += 3.0
	# zebra crossing at the junction
	for i in 6:
		var x := -2.2 + i * 0.88
		Shapes.box(self, Vector3(0.5, 0.02, 1.6), paint, Vector3(x, 0.1, -STREET_W / 2 - 1.0))


## Brick and plaster blocks of flats along both side fences: the city skyline of the zone.
func _build_blocks() -> void:
	var cols := [Color(0.72, 0.42, 0.32), Color(0.86, 0.78, 0.62), Color(0.6, 0.66, 0.72), Color(0.8, 0.58, 0.45)]
	var i := 0
	for side in [-1.0, 1.0]:
		for z in BLOCK_Z:
			var floors := 3 + (i * 7) % 3
			_block(Vector3(side * (HALF - 4.5), 0, z), floors, cols[i % cols.size()], side < 0, i % 2 == 0)
			i += 1


func _block(pos: Vector3, floors: int, col: Color, faces_east: bool, brick: bool) -> void:
	var b := Node3D.new()
	b.position = pos
	b.rotation.y = PI / 2 if faces_east else -PI / 2
	add_child(b)
	var w := 11.0
	var depth := 6.0
	var h := floors * 3.0 + 0.6
	Shapes.use("brick" if brick else "plaster")
	Shapes.box(b, Vector3(w, h, depth), col, Vector3(0, h / 2, 0))
	Shapes.use("stone")
	Shapes.box(b, Vector3(w + 0.3, 0.6, depth + 0.3), Color(0.55, 0.53, 0.5), Vector3(0, 0.3, 0))
	Shapes.box(b, Vector3(w + 0.4, 0.35, depth + 0.4), col.darkened(0.35), Vector3(0, h + 0.17, 0))
	Shapes.use("")
	var glass := Color(0.32, 0.45, 0.58)
	var frame := Color(0.92, 0.9, 0.85)
	for f in floors:
		for k in 4:
			var x := -3.9 + k * 2.6
			var y := 1.9 + f * 3.0
			if f == 0 and k == 1:
				# street door with a little canopy
				Shapes.box(b, Vector3(1.3, 2.3, 0.1), col.darkened(0.5), Vector3(x, 1.15 + 0.3, depth / 2 + 0.04))
				Shapes.box(b, Vector3(1.8, 0.1, 0.8), frame, Vector3(x, 2.9, depth / 2 + 0.4))
				continue
			Shapes.box(b, Vector3(1.4, 1.5, 0.06), frame, Vector3(x, y, depth / 2 + 0.02))
			Shapes.box(b, Vector3(1.2, 1.3, 0.06), glass.lightened(0.1 * ((f + k) % 3)), Vector3(x, y, depth / 2 + 0.05))
			if (f + k) % 3 == 0 and f > 0:
				# balcony box with a plant
				Shapes.box(b, Vector3(1.8, 0.12, 0.7), frame.darkened(0.1), Vector3(x, y - 0.8, depth / 2 + 0.35))
				Shapes.leaf_ball(b, 0.3, Color(0.35, 0.6, 0.3), Vector3(x + 0.5, y - 0.55, depth / 2 + 0.4), 0.8)
	# rooftop water tank / antenna
	Shapes.use("metal")
	Shapes.cyl(b, 0.8, 0.8, 1.4, Color(0.5, 0.48, 0.45), Vector3(-2.5, h + 1.0, 0), 12)
	Shapes.box(b, Vector3(0.06, 2.4, 0.06), Color(0.3, 0.3, 0.32), Vector3(3.0, h + 1.2, -1.0))
	Shapes.use("")
	Shapes.solid(b, Vector3(w, h, depth), Vector3(0, h / 2, 0))


func _build_workshop() -> void:
	var h := Node3D.new()
	h.position = WORKSHOP_POS
	add_child(h)
	var w := 8.0
	var d := 6.0
	Shapes.use("stone")
	Shapes.box(h, Vector3(w + 0.4, 0.3, d + 0.4), Color(0.58, 0.56, 0.52), Vector3(0, 0.15, 0))
	Shapes.use("brick")
	Shapes.box(h, Vector3(w, 4.2, d), Color(0.66, 0.38, 0.3), Vector3(0, 2.4, 0))
	Shapes.use("metal")
	# saw-tooth factory roof
	for k in 3:
		Shapes.prism(h, Vector3(d + 0.4, 1.2, w / 3.0), Color(0.45, 0.5, 0.55), Vector3(-w / 3.0 + k * w / 3.0, 5.1, 0), Vector3(0, PI / 2, 0))
	# roller door, side window, sign
	Shapes.box(h, Vector3(2.6, 2.8, 0.1), Color(0.55, 0.6, 0.62), Vector3(-1.5, 1.7, d / 2 + 0.05))
	for k in 8:
		Shapes.box(h, Vector3(2.6, 0.04, 0.04), Color(0.4, 0.44, 0.46), Vector3(-1.5, 0.5 + k * 0.33, d / 2 + 0.11))
	Shapes.use("")
	Shapes.box(h, Vector3(1.8, 1.2, 0.06), Color(0.55, 0.78, 0.95), Vector3(2.2, 2.4, d / 2 + 0.05))
	Shapes.use("paint")
	Shapes.box(h, Vector3(4.2, 0.8, 0.12), Color(0.2, 0.36, 0.3), Vector3(0, 4.0, d / 2 + 0.1))
	Shapes.use("")
	Shapes.label(h, tr("WORKSHOP_SIGN"), Vector3(0, 4.0, d / 2 + 0.2), 52, Color(1, 0.95, 0.75))
	Shapes.solid(h, Vector3(w, 5.0, d), Vector3(0, 2.5, 0))
	add_house_door(WORKSHOP_POS + Vector3(-1.5, 0, d / 2 + 0.5))


func _entrance_arch(pos: Vector3) -> void:
	Shapes.use("brick")
	for x in [-2.4, 2.4]:
		Shapes.box(self, Vector3(0.6, 3.8, 0.6), Color(0.66, 0.38, 0.3), pos + Vector3(x, 1.9, 0))
	Shapes.use("metal")
	Shapes.box(self, Vector3(5.4, 0.35, 0.3), Color(0.2, 0.22, 0.25), pos + Vector3(0, 3.7, 0))
	Shapes.use("")
	Shapes.label(self, tr("CITY_SIGN"), pos + Vector3(0, 4.25, 0.1), 64, Color(1, 0.95, 0.7))


func _build_scrap_yard() -> void:
	var r := SCRAP_YARD
	Shapes.use("dirt")
	Shapes.box(self, Vector3(r.size.x, 0.05, r.size.y), Color(0.5, 0.44, 0.36), Vector3(r.position.x + r.size.x / 2, 0.025, r.position.y + r.size.y / 2))
	Shapes.use("metal")
	# chain-link style fence on the street sides, open towards the middle
	var c := Color(0.45, 0.47, 0.5)
	for k in 9:
		var x := r.position.x + k * r.size.x / 8.0
		Shapes.box(self, Vector3(0.08, 1.8, 0.08), c, Vector3(x, 0.9, r.end.y))
	Shapes.box(self, Vector3(r.size.x * 0.45, 0.05, 0.05), c, Vector3(r.position.x + r.size.x * 0.225, 1.7, r.end.y))
	Shapes.box(self, Vector3(r.size.x * 0.45, 0.05, 0.05), c, Vector3(r.end.x - r.size.x * 0.225, 1.7, r.end.y))
	Shapes.use("")
	Shapes.label(self, tr("SCRAP_SIGN"), Vector3(r.position.x + r.size.x / 2, 2.6, r.end.y + 0.2), 48, Color(1, 0.85, 0.55)).billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	# rusty old cars
	for spot in [[Vector3(12.5, 0, -9.5), 0.3, Color(0.65, 0.3, 0.22)], [Vector3(26.0, 0, -12.5), -1.2, Color(0.35, 0.5, 0.6)], [Vector3(-27.0, 0, 14.0), 1.6, Color(0.8, 0.7, 0.35)]]:
		_car(spot[0], spot[1], spot[2])


func _car(p: Vector3, rot_y: float, col: Color) -> void:
	var car := Node3D.new()
	car.position = p
	car.rotation.y = rot_y
	add_child(car)
	Shapes.use("paint")
	Shapes.box(car, Vector3(3.8, 0.8, 1.7), col, Vector3(0, 0.65, 0))
	Shapes.box(car, Vector3(2.0, 0.65, 1.55), col.darkened(0.1), Vector3(-0.2, 1.35, 0))
	Shapes.use("")
	Shapes.box(car, Vector3(1.9, 0.5, 1.58), Color(0.2, 0.25, 0.3), Vector3(-0.2, 1.38, 0))
	for x in [-1.25, 1.25]:
		for z in [-0.85, 0.85]:
			var w := Shapes.cyl(car, 0.36, 0.36, 0.25, Color(0.1, 0.1, 0.11), Vector3(x, 0.36, z), 12)
			w.rotation.x = PI / 2
	Shapes.solid(car, Vector3(3.8, 1.7, 1.8), Vector3(0, 0.85, 0))


## Concrete pad with a "for sale" sign; the lumber factory itself is a machine node placed here.
func _build_factory_site() -> void:
	Shapes.use("stone")
	Shapes.box(self, Vector3(12, 0.12, 10), Color(0.62, 0.6, 0.57), FACTORY_POS + Vector3(0, 0.06, 0))
	Shapes.use("")
	_site = Node3D.new()
	_site.position = FACTORY_POS
	add_child(_site)
	Shapes.use("planks")
	Shapes.box(_site, Vector3(0.14, 2.2, 0.14), Color(0.55, 0.38, 0.22), Vector3(-4.5, 1.1, 4.4))
	Shapes.box(_site, Vector3(2.6, 1.3, 0.08), Color(0.95, 0.9, 0.8), Vector3(-4.5, 2.0, 4.45))
	Shapes.use("paint")
	for k in 4:
		Shapes.box(_site, Vector3(0.5, 0.5, 0.5), Color(0.95, 0.65, 0.15), Vector3(-5.5 + k * 3.6, 0.37, -4.5))
	Shapes.use("")
	Shapes.label(_site, tr("FACTORY_SITE"), Vector3(-4.5, 2.05, 4.52), 30, Color(0.25, 0.2, 0.15))


func _build_community_garden() -> void:
	var veg := [Color(0.9, 0.3, 0.2), Color(0.95, 0.6, 0.15), Color(0.45, 0.7, 0.25), Color(0.7, 0.3, 0.6)]
	for i in 4:
		var c := GARDEN_POS + Vector3(-3.0 + (i % 2) * 6.0, 0, -2.2 + (i / 2) * 4.4)
		Shapes.use("planks")
		Shapes.box(self, Vector3(4.6, 0.45, 0.16), Color(0.62, 0.45, 0.28), c + Vector3(0, 0.22, -1.3))
		Shapes.box(self, Vector3(4.6, 0.45, 0.16), Color(0.62, 0.45, 0.28), c + Vector3(0, 0.22, 1.3))
		Shapes.box(self, Vector3(0.16, 0.45, 2.6), Color(0.62, 0.45, 0.28), c + Vector3(-2.25, 0.22, 0))
		Shapes.box(self, Vector3(0.16, 0.45, 2.6), Color(0.62, 0.45, 0.28), c + Vector3(2.25, 0.22, 0))
		Shapes.use("dirt")
		Shapes.box(self, Vector3(4.4, 0.4, 2.5), Color(0.4, 0.3, 0.2), c + Vector3(0, 0.2, 0))
		Shapes.use("")
		for k in 8:
			var p := c + Vector3(-1.7 + (k % 4) * 1.15, 0.45, -0.6 + (k / 4) * 1.2)
			Shapes.leaf_ball(self, 0.28, Color(0.3, 0.58, 0.25), p, 0.7)
			Shapes.ball(self, 0.1, veg[(i + k) % veg.size()], p + Vector3(0.12, 0.15, 0.05))
		Shapes.solid(self, Vector3(4.6, 0.6, 2.7), c + Vector3(0, 0.3, 0))
	Shapes.label(self, tr("CITY_GARDEN_SIGN"), GARDEN_POS + Vector3(0, 1.6, 4.6), 40, Color(0.85, 1.0, 0.7)).billboard = BaseMaterial3D.BILLBOARD_FIXED_Y


func _build_street_furniture() -> void:
	var z := -HALF + 7.0
	var i := 0
	while z < HALF - 4.0:
		if absf(z) > STREET_W:
			var side := -1.0 if i % 2 == 0 else 1.0
			Props.place(self, "street_lamp_01", Vector3(side * (STREET_W / 2 + 0.8), 0, z), 0.0)
			Shapes.solid(self, Vector3(0.3, 3.0, 0.3), Vector3(side * (STREET_W / 2 + 0.8), 1.5, z))
		z += 9.0
		i += 1
	for p in [Vector3(-5.2, 0, 25.0), Vector3(5.2, 0, -14.0), Vector3(-12.0, 0, -5.2)]:
		Props.place(self, "painted_wooden_bench", p, PI / 2 if p.x > 0 else -PI / 2)
	# bins and a bus stop shelter by the junction
	Shapes.use("metal")
	for p in [Vector3(4.6, 0, 5.0), Vector3(-4.6, 0, -5.0), Vector3(4.6, 0, -24.0)]:
		Shapes.cyl(self, 0.28, 0.24, 0.85, Color(0.25, 0.35, 0.45), p + Vector3(0, 0.42, 0), 12)
	var stop := Vector3(-5.6, 0, -16.0)
	for dz in [-1.4, 1.4]:
		Shapes.box(self, Vector3(0.08, 2.4, 0.08), Color(0.3, 0.32, 0.35), stop + Vector3(0.6, 1.2, dz))
	Shapes.box(self, Vector3(1.6, 0.08, 3.2), Color(0.3, 0.32, 0.35), stop + Vector3(0, 2.4, 0))
	Shapes.use("")
	Shapes.solid(self, Vector3(1.4, 2.4, 3.0), stop + Vector3(0, 1.2, 0))


# ------------------------------------------------------------------ live visuals

func sync_visuals() -> void:
	gate.refresh()
	sync_pods("tree_dome", DOME_SPOTS, true)
	_site.visible = Game.level("lumber_factory") == 0
	while _electro_nodes.size() < Game.level("electrolysis"):
		var i := _electro_nodes.size()
		var t := Node3D.new()
		t.position = ELECTRO_ORIGIN + Vector3((i % 3) * 2.4, 0, (i / 3) * 2.6)
		add_child(t)
		Shapes.use("metal")
		Shapes.box(t, Vector3(1.6, 0.9, 0.9), Color(0.82, 0.84, 0.86), Vector3(0, 0.45, 0))
		Shapes.box(t, Vector3(0.5, 0.3, 0.04), Color(0.15, 0.3, 0.2), Vector3(0.35, 0.65, -0.46))
		Shapes.cyl(t, 0.05, 0.05, 1.0, Color(0.3, 0.3, 0.32), Vector3(0, 1.85, 0), 6)
		Shapes.use("")
		for x in [-0.4, 0.4]:
			var tube := Shapes.cyl(t, 0.28, 0.28, 1.3, Color(0.7, 0.9, 1.0), Vector3(x, 1.55, 0), 16)
			var gm := StandardMaterial3D.new()
			gm.albedo_color = Color(0.6, 0.88, 1.0, 0.35)
			gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gm.emission_enabled = true
			gm.emission = Color(0.3, 0.75, 1.0)
			gm.emission_energy_multiplier = 0.6
			tube.material_override = gm
		var b := CPUParticles3D.new()
		b.position = Vector3(0, 0.95, 0)
		b.amount = 14
		b.lifetime = 1.3
		b.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		b.emission_box_extents = Vector3(0.55, 0.05, 0.15)
		b.direction = Vector3.UP
		b.spread = 4.0
		b.gravity = Vector3(0, 0.9, 0)
		b.initial_velocity_min = 0.4
		b.initial_velocity_max = 0.7
		b.scale_amount_min = 0.5
		b.scale_amount_max = 1.0
		var bm := SphereMesh.new()
		bm.radius = 0.03
		bm.height = 0.06
		bm.radial_segments = 6
		bm.rings = 3
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.9, 0.97, 1.0)
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.material = bmat
		b.mesh = bm
		b.visibility_aabb = AABB(Vector3(-1, 0, -1), Vector3(2, 2, 2))
		t.add_child(b)
		_bubbles.append(b)
		Shapes.solid(t, Vector3(1.7, 2.2, 1.0), Vector3(0, 1.1, 0))
		Shapes.label(t, tr("ITEM_ELECTROLYSIS"), Vector3(0, 2.45, 0), 28, Color(0.8, 0.95, 1.0)).billboard = BaseMaterial3D.BILLBOARD_ENABLED
		t.scale = Vector3.ONE * 0.01
		create_tween().tween_property(t, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		_electro_nodes.append(t)


func zone_process(_delta: float, _q: float) -> void:
	var on := not Game.machines_blocked()
	for b in _bubbles:
		if b.emitting != on:
			b.emitting = on
