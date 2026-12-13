class_name RocketZone
extends Zone
## Chapter 4: the rocket base, behind the city garden's north gate. A pine forest around a
## concrete launch site. The rocket is built here part by part at the assembly console (money,
## metal from the old rocket scrap, and biofuel from the refinery); the last step fuels it.
## Launching is Part 2: when everything is built the rocket stands ready on the pad.

const HALF := 40.0
const TREE_SEED := 20261216
const TREE_COUNT := 110
const FIRST_TREE_ID := 500
const SCRAP_FIRST_ID := 3100
const GATE_IN := Vector3(0, 0, -HALF)
const ROAD_W := 7.0
const PAD_POS := Vector3(0, 0, 16)
const PAD_R := 11.0
const TOWER_X := 7.5
const CONTROL_POS := Vector3(-20, 0, -27)
const KIOSK_POS := Vector3(10, 0, -31)
const REFINERY_POS := Vector3(21, 0, -10)
const ALGAE_ORIGIN := Vector3(-31, 0, -13)
const CONSOLE_POS := Vector3(-8.5, 0, 1.5)
const TANKS := [Vector3(30, 0, -16), Vector3(30, 0, -5)]
const SCRAP := [Vector3(24, 0, 26), Vector3(29, 0, 21), Vector3(33, 0, 28), Vector3(27, 0, 33), Vector3(20, 0, 34),
	Vector3(33, 0, 14), Vector3(-26, 0, 30), Vector3(-31, 0, 24), Vector3(-22, 0, 35), Vector3(-33, 0, 33)]
const DRONE_HOME := Vector3(26, 0, 24)

## Static parts that toggle or move: the batcher leaves script-carrying subtrees alone,
## so these holders merge their own children instead.
class Dyn:
	extends Node3D

var gate_label: Label3D
var _stages := {}
var _site: Dyn
var _ref_site: Dyn
var _radar: Dyn
var _vapor: CPUParticles3D
var _beacon_mat: StandardMaterial3D
var _algae_nodes: Array = []
var _drones: Array = []
var _time := 0.0


func _init() -> void:
	number = 4
	half = Vector2(HALF, HALF)
	tree_styles = {"pine": 0.55, "birch": 0.2, "broad": 0.25}


func build() -> void:
	_build_ground()
	_build_control()
	build_market(KIOSK_POS, PI)
	var col := Color(0.34, 0.36, 0.4)
	iron_fence(Vector3(-HALF, 0, -HALF), Vector3(HALF, 0, -HALF), col, GATE_IN)
	iron_fence(Vector3(-HALF, 0, HALF), Vector3(HALF, 0, HALF), col)
	iron_fence(Vector3(-HALF, 0, -HALF), Vector3(-HALF, 0, HALF), col)
	iron_fence(Vector3(HALF, 0, -HALF), Vector3(HALF, 0, HALF), col)
	_entrance_arch(GATE_IN)
	_build_launch_site()
	_build_console()
	_build_refinery_site()
	_build_floodlights()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4141
	for i in SCRAP.size():
		add_tree(SCRAP_FIRST_ID + i, "scrap", SCRAP[i], rng)
	spawn_trees(FIRST_TREE_ID, TREE_COUNT, Vector3.ZERO, Vector2(HALF - 3.0, HALF - 3.0), TREE_SEED, {"small": 0.3, "medium": 0.45, "big": 0.25}, 3.1)
	scatter_nature(30, 818, HALF - 3.0)


func refinery_spot() -> Vector3:
	return to_global(REFINERY_POS)


func _on_road(p: Vector3, margin := 0.0) -> bool:
	return absf(p.x) < ROAD_W / 2 + margin and p.z < PAD_POS.z - PAD_R + 2.0


func _near_pad(p: Vector3, margin := 0.0) -> bool:
	return Vector2(p.x - PAD_POS.x, p.z - PAD_POS.z).length() < PAD_R + margin


func grass_blocked(p: Vector3) -> bool:
	if _on_road(p, 1.0) or _near_pad(p, 0.5):
		return true
	if absf(p.x - CONTROL_POS.x) < 7.0 and absf(p.z - CONTROL_POS.z) < 5.0:
		return true
	if absf(p.x - REFINERY_POS.x) < 6.5 and absf(p.z - REFINERY_POS.z) < 5.0:
		return true
	if absf(p.x - ALGAE_ORIGIN.x - 2.6) < 4.2 and absf(p.z - ALGAE_ORIGIN.z - 1.3) < 3.0:
		return true
	return false


func tree_blocked(p: Vector3) -> bool:
	if _on_road(p, 2.0) or _near_pad(p, 2.5):
		return true
	if absf(p.x - CONTROL_POS.x) < 9.0 and absf(p.z - CONTROL_POS.z) < 7.0:
		return true
	if absf(p.x - REFINERY_POS.x) < 8.0 and absf(p.z - REFINERY_POS.z) < 7.0:
		return true
	if absf(p.x - ALGAE_ORIGIN.x - 2.6) < 5.5 and absf(p.z - ALGAE_ORIGIN.z - 1.3) < 4.5:
		return true
	if p.distance_to(KIOSK_POS) < 5.5 or p.distance_to(GATE_IN) < 5.0 or p.distance_to(CONSOLE_POS) < 4.0:
		return true
	for t in TANKS:
		if p.distance_to(t) < 4.0:
			return true
	for s in SCRAP:
		if p.distance_to(s) < 3.0:
			return true
	return false


# ------------------------------------------------------------------ building

func _build_ground() -> void:
	var conc := Color(0.66, 0.65, 0.62)
	Shapes.use("stone")
	var road_len := HALF + PAD_POS.z - PAD_R + 1.0
	Shapes.box(self, Vector3(ROAD_W + 1.6, 0.06, road_len), conc.darkened(0.08), Vector3(0, 0.03, -HALF + road_len / 2))
	Shapes.use("")
	Shapes.box(self, Vector3(ROAD_W, 0.08, road_len), Color(0.32, 0.33, 0.35), Vector3(0, 0.05, -HALF + road_len / 2))
	var z := -HALF + 2.0
	while z < PAD_POS.z - PAD_R - 1.0:
		Shapes.box(self, Vector3(0.18, 0.02, 1.6), Color(0.95, 0.85, 0.3), Vector3(0, 0.1, z))
		z += 3.2
	Shapes.use("stone")
	var pad := CylinderMesh.new()
	pad.top_radius = PAD_R
	pad.bottom_radius = PAD_R + 0.1
	pad.height = 0.14
	pad.radial_segments = 48
	Shapes.mesh(self, pad, conc, PAD_POS + Vector3(0, 0.07, 0))
	Shapes.use("paint")
	# painted ring and hazard marks on the pad
	for k in 24:
		var a := k * TAU / 24
		Shapes.box(self, Vector3(1.4, 0.02, 0.3), Color(0.95, 0.75, 0.15) if k % 2 == 0 else Color(0.15, 0.15, 0.16),
			PAD_POS + Vector3(cos(a) * (PAD_R - 0.8), 0.15, sin(a) * (PAD_R - 0.8)), Vector3(0, -a + PI / 2, 0))
	Shapes.use("")
	# apron in front of the mission control and refinery
	Shapes.use("stone")
	Shapes.box(self, Vector3(14, 0.06, 10), conc, CONTROL_POS + Vector3(0, 0.03, 1.0))
	Shapes.box(self, Vector3(12, 0.06, 9), conc, REFINERY_POS + Vector3(0, 0.03, 0))
	Shapes.use("")


func _entrance_arch(pos: Vector3) -> void:
	Shapes.use("metal")
	for x in [-2.6, 2.6]:
		Shapes.box(self, Vector3(0.5, 4.4, 0.5), Color(0.85, 0.85, 0.88), pos + Vector3(x, 2.2, 0))
		Shapes.box(self, Vector3(0.52, 0.3, 0.52), Color(0.85, 0.4, 0.2), pos + Vector3(x, 1.2, 0))
	Shapes.box(self, Vector3(6.0, 0.5, 0.4), Color(0.2, 0.22, 0.26), pos + Vector3(0, 4.3, 0))
	Shapes.use("")
	Shapes.label(self, tr("ROCKET_SIGN"), pos + Vector3(0, 4.3, 0.22), 64, Color(1, 0.95, 0.75))
	# boom barrier, raised
	Shapes.use("paint")
	Shapes.box(self, Vector3(0.4, 1.1, 0.4), Color(0.3, 0.32, 0.36), pos + Vector3(-3.3, 0.55, 2.0))
	var bar := Shapes.box(self, Vector3(0.12, 3.6, 0.12), Color(0.95, 0.3, 0.25), pos + Vector3(-3.3, 2.8, 2.0))
	bar.rotation.z = -0.25
	Shapes.use("")


## Mission control: a low concrete building with a glass front and a radar dish. Its door is
## the upgrades (house) menu, like the house, the lodge and the workshop.
func _build_control() -> void:
	var h := Node3D.new()
	h.position = CONTROL_POS
	add_child(h)
	var w := 12.0
	var d := 8.0
	Shapes.use("plaster")
	Shapes.box(h, Vector3(w, 4.0, d), Color(0.9, 0.9, 0.88), Vector3(0, 2.0, 0))
	Shapes.use("stone")
	Shapes.box(h, Vector3(w + 0.4, 0.4, d + 0.4), Color(0.55, 0.55, 0.56), Vector3(0, 0.2, 0))
	Shapes.box(h, Vector3(w + 0.6, 0.4, d + 0.6), Color(0.4, 0.42, 0.46), Vector3(0, 4.2, 0))
	Shapes.use("")
	var glass := Color(0.3, 0.45, 0.6)
	for k in 5:
		Shapes.box(h, Vector3(1.9, 2.2, 0.06), glass.lightened(0.05 * (k % 2)), Vector3(-4.6 + k * 2.3, 2.2, d / 2 + 0.03))
	Shapes.use("metal")
	for k in 6:
		Shapes.box(h, Vector3(0.12, 2.4, 0.12), Color(0.25, 0.27, 0.3), Vector3(-5.75 + k * 2.3, 2.2, d / 2 + 0.06))
	Shapes.box(h, Vector3(1.6, 2.6, 0.1), Color(0.3, 0.33, 0.36), Vector3(3.6, 1.5, d / 2 + 0.07))
	Shapes.use("paint")
	Shapes.box(h, Vector3(5.0, 0.8, 0.12), Color(0.18, 0.25, 0.4), Vector3(-1.5, 3.6, d / 2 + 0.1))
	Shapes.use("")
	Shapes.label(h, tr("CONTROL_SIGN"), Vector3(-1.5, 3.6, d / 2 + 0.18), 46, Color(0.9, 0.95, 1.0))
	Shapes.solid(h, Vector3(w, 4.4, d), Vector3(0, 2.2, 0))
	add_house_door(CONTROL_POS + Vector3(3.6, 0, d / 2 + 0.5))
	# radar dish on the roof, turning (its own merged holder so it can rotate)
	_radar = Dyn.new()
	_radar.position = CONTROL_POS + Vector3(-3.5, 4.4, -1.0)
	add_child(_radar)
	Shapes.use("metal")
	Shapes.cyl(_radar, 0.2, 0.3, 1.4, Color(0.5, 0.52, 0.55), Vector3(0, 0.7, 0), 8)
	var dish := Shapes.ball(_radar, 1.3, Color(0.92, 0.92, 0.94), Vector3(0, 1.9, 0.3), 0.35)
	dish.rotation.x = -1.1
	Shapes.cyl(_radar, 0.04, 0.04, 1.2, Color(0.3, 0.3, 0.32), Vector3(0, 2.1, 0.9), 6).rotation.x = -1.1
	Shapes.use("")
	StaticBatcher.bake(_radar)


func _build_console() -> void:
	var c := Interactable.new()
	c.position = CONSOLE_POS
	c.rotation.y = PI + 0.5
	c.hint_key = "HINT_ROCKET"
	add_child(c)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.0, 1.3, 1.4)
	cs.shape = shape
	cs.position.y = 0.65
	c.add_child(cs)
	Shapes.use("metal")
	Shapes.box(c, Vector3(3.0, 1.0, 1.2), Color(0.35, 0.38, 0.42), Vector3(0, 0.5, 0))
	Shapes.box(c, Vector3(3.0, 0.1, 1.0), Color(0.25, 0.27, 0.3), Vector3(0, 1.1, 0.1), Vector3(-0.35, 0, 0))
	for x in [-0.9, 0.0, 0.9]:
		Shapes.box(c, Vector3(0.8, 0.6, 0.08), Color(0.2, 0.22, 0.25), Vector3(x, 1.55, -0.35))
	Shapes.use("")
	for x in [-0.9, 0.0, 0.9]:
		var scr := Shapes.box(c, Vector3(0.7, 0.5, 0.02), Color(0.3, 0.8, 1.0), Vector3(x, 1.55, -0.4))
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.2, 0.55, 0.7)
		m.emission_enabled = true
		m.emission = Color(0.3, 0.85, 1.0)
		m.emission_energy_multiplier = 0.8
		scr.material_override = m
	for k in 6:
		Shapes.ball(c, 0.05, [Color(1, 0.3, 0.2), Color(0.3, 1, 0.4), Color(1, 0.85, 0.2)][k % 3], Vector3(-1.1 + k * 0.42, 1.18, 0.25))
	Shapes.label(c, tr("ROCKET_CONSOLE"), Vector3(0, 2.4, 0), 40, Color(1, 0.95, 0.7)).billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	c.used.connect(func(_p: Node) -> void: level.hud.open_rocket())


## The launch pad and the rocket, part by part. Each part is its own holder shown once bought;
## before the pad is bought the place is a building site.
func _build_launch_site() -> void:
	_site = Dyn.new()
	_site.position = PAD_POS
	add_child(_site)
	Shapes.use("metal")
	for i in 6:
		Shapes.box(_site, Vector3(5.0, 0.3, 0.3), Color(0.85, 0.42, 0.2), Vector3(-2.5, 0.2 + (i / 3) * 0.32, -1.0 + (i % 3) * 0.4))
	Shapes.use("paint")
	for k in 6:
		var a := k * TAU / 6
		Shapes.cyl(_site, 0.08, 0.28, 0.7, Color(1.0, 0.5, 0.15), Vector3(cos(a) * 5.0, 0.35, sin(a) * 5.0), 8)
	Shapes.use("planks")
	Shapes.box(_site, Vector3(0.14, 2.2, 0.14), Color(0.55, 0.38, 0.22), Vector3(3.0, 1.1, -3.0))
	Shapes.box(_site, Vector3(3.0, 1.4, 0.08), Color(0.95, 0.9, 0.8), Vector3(3.0, 2.0, -3.04))
	Shapes.use("")
	StaticBatcher.bake(_site)
	Shapes.label(_site, tr("PAD_SITE"), Vector3(3.0, 2.0, -3.12), 30, Color(0.25, 0.2, 0.15)).rotation.y = PI
	var white := Color(0.93, 0.93, 0.95)
	var steel := Color(0.4, 0.43, 0.47)
	var orange := Color(0.9, 0.45, 0.18)
	# 1. pad: mount, flame trench, service tower with arms
	var pad := _stage("rocket_pad")
	Shapes.use("stone")
	Shapes.cyl(pad, 4.4, 4.8, 1.6, Color(0.6, 0.6, 0.6), Vector3(0, 0.8, 0), 8)
	Shapes.use("")
	Shapes.box(pad, Vector3(2.6, 0.2, 10.0), Color(0.18, 0.18, 0.2), Vector3(0, 0.08, -6.0))
	Shapes.use("metal")
	for k in 4:
		var a := k * TAU / 4 + PI / 4
		Shapes.box(pad, Vector3(0.5, 1.0, 0.5), steel, Vector3(cos(a) * 2.6, 2.1, sin(a) * 2.6))
	var tx := TOWER_X
	for x in [tx - 1.3, tx + 1.3]:
		for zz in [-1.3, 1.3]:
			Shapes.box(pad, Vector3(0.35, 34.0, 0.35), orange, Vector3(x, 17.0, zz))
	var y := 2.0
	while y < 34.0:
		for zz in [-1.3, 1.3]:
			Shapes.box(pad, Vector3(2.6, 0.18, 0.18), orange.darkened(0.15), Vector3(tx, y, zz))
			Shapes.box(pad, Vector3(0.14, 3.6, 0.14), orange.darkened(0.25), Vector3(tx, y + 1.5, zz), Vector3(0, 0, 0.65))
		for x in [tx - 1.3, tx + 1.3]:
			Shapes.box(pad, Vector3(0.18, 0.18, 2.6), orange.darkened(0.15), Vector3(x, y, 0))
		y += 3.0
	for ay in [9.0, 18.0, 27.0]:
		Shapes.box(pad, Vector3(tx - 3.7, 0.35, 0.9), steel, Vector3((tx - 1.3 + 2.4) / 2.0, ay, 0))
		Shapes.box(pad, Vector3(tx - 3.7, 0.9, 0.06), steel.lightened(0.2), Vector3((tx - 1.3 + 2.4) / 2.0, ay + 0.6, 0.45))
	Shapes.box(pad, Vector3(3.2, 0.4, 3.2), steel, Vector3(tx, 34.2, 0))
	Shapes.cyl(pad, 0.06, 0.06, 4.0, Color(0.3, 0.3, 0.32), Vector3(tx, 36.4, 0), 6)
	Shapes.use("")
	_bake_stage(pad)
	Shapes.solid(pad, Vector3(8.4, 1.6, 8.4), Vector3(0, 0.8, 0))
	Shapes.solid(pad, Vector3(3.0, 34.0, 3.0), Vector3(tx, 17.0, 0))
	_beacon_mat = StandardMaterial3D.new()
	_beacon_mat.emission_enabled = true
	_beacon_mat.albedo_color = Color(1, 0.3, 0.2)
	_beacon_mat.emission = Color(1, 0.25, 0.15)
	_beacon_mat.emission_energy_multiplier = 2.0
	var beacon := Shapes.ball(pad, 0.3, Color(1, 0.3, 0.2), Vector3(tx, 38.5, 0))
	beacon.material_override = _beacon_mat
	# 2. engines: four bells, the skirt and fins
	var eng := _stage("rocket_engine")
	Shapes.use("metal")
	for k in 4:
		var a := k * TAU / 4 + PI / 4
		Shapes.cyl(eng, 0.35, 0.75, 1.2, Color(0.22, 0.22, 0.24), Vector3(cos(a) * 1.1, 2.2, sin(a) * 1.1), 14)
	Shapes.cyl(eng, 2.2, 2.4, 2.4, Color(0.3, 0.32, 0.35), Vector3(0, 4.0, 0), 24)
	Shapes.use("paint")
	for k in 4:
		var a := k * TAU / 4
		var fin := Shapes.box(eng, Vector3(0.18, 3.6, 2.0), orange, Vector3(cos(a) * 2.9, 4.6, sin(a) * 2.9))
		fin.rotation.y = -a
	Shapes.use("")
	_bake_stage(eng)
	Shapes.solid(eng, Vector3(4.6, 4.0, 4.6), Vector3(0, 3.6, 0))
	# 3. main tank
	var tank := _stage("rocket_tank")
	Shapes.use("paint")
	Shapes.cyl(tank, 2.2, 2.2, 10.0, white, Vector3(0, 10.2, 0), 28)
	for ry in [6.0, 14.4]:
		Shapes.cyl(tank, 2.23, 2.23, 0.5, Color(0.2, 0.22, 0.26), Vector3(0, ry, 0), 28)
	Shapes.cyl(tank, 2.24, 2.24, 1.2, orange, Vector3(0, 10.2, 0), 28)
	Shapes.use("")
	_bake_stage(tank)
	var name_label := Shapes.label(tank, tr("ROCKET_NAME"), Vector3(0, 12.4, -2.26), 260, Color(0.15, 0.2, 0.35))
	name_label.rotation = Vector3(0, PI, PI / 2)
	Shapes.solid(tank, Vector3(4.4, 10.0, 4.4), Vector3(0, 10.2, 0))
	# 4. upper body
	var body := _stage("rocket_body")
	Shapes.use("paint")
	Shapes.cyl(body, 2.0, 2.2, 1.2, Color(0.25, 0.27, 0.3), Vector3(0, 15.8, 0), 28)
	Shapes.cyl(body, 2.0, 2.0, 7.0, white, Vector3(0, 19.9, 0), 28)
	Shapes.cyl(body, 2.03, 2.03, 0.4, Color(0.2, 0.4, 0.75), Vector3(0, 18.0, 0), 28)
	Shapes.cyl(body, 2.03, 2.03, 0.4, Color(0.85, 0.2, 0.2), Vector3(0, 21.6, 0), 28)
	Shapes.use("")
	_bake_stage(body)
	Shapes.solid(body, Vector3(4.0, 8.2, 4.0), Vector3(0, 19.6, 0))
	# 5. capsule with the escape tower
	var cap := _stage("rocket_capsule")
	Shapes.use("paint")
	Shapes.cyl(cap, 0.5, 2.0, 4.6, white.darkened(0.03), Vector3(0, 25.7, 0), 28)
	Shapes.use("metal")
	Shapes.cyl(cap, 0.08, 0.5, 0.6, Color(0.35, 0.36, 0.4), Vector3(0, 28.3, 0), 12)
	Shapes.cyl(cap, 0.08, 0.08, 3.0, Color(0.85, 0.42, 0.2), Vector3(0, 30.0, 0), 6)
	Shapes.cyl(cap, 0.02, 0.3, 1.0, Color(0.85, 0.42, 0.2), Vector3(0, 31.6, 0), 10)
	Shapes.use("")
	for k in 3:
		var a := -PI / 2 + (k - 1) * 0.5
		Shapes.box(cap, Vector3(0.5, 0.4, 0.06), Color(0.2, 0.35, 0.55), Vector3(cos(a) * 1.55, 24.8, sin(a) * 1.55), Vector3(0, -a + PI / 2, 0.38))
	_bake_stage(cap)
	# 6. fuel: hose from the tower, venting vapour, green beacon
	var fuel := _stage("rocket_fuel")
	Shapes.use("metal")
	Shapes.cyl(fuel, 0.15, 0.15, tx - 2.4, Color(0.2, 0.2, 0.22), Vector3((tx + 2.2) / 2.0, 12.0, 0.5), 8).rotation.z = PI / 2
	Shapes.use("")
	_bake_stage(fuel)
	_vapor = CPUParticles3D.new()
	_vapor.position = Vector3(2.3, 12.0, 0.5)
	_vapor.amount = 40
	_vapor.lifetime = 3.0
	_vapor.direction = Vector3(1, -0.2, 0)
	_vapor.spread = 25.0
	_vapor.initial_velocity_min = 0.6
	_vapor.initial_velocity_max = 1.2
	_vapor.gravity = Vector3(0, -0.4, 0)
	_vapor.scale_amount_min = 0.6
	_vapor.scale_amount_max = 1.4
	var vm := SphereMesh.new()
	vm.radius = 0.4
	vm.height = 0.8
	vm.radial_segments = 8
	vm.rings = 4
	var vmat := StandardMaterial3D.new()
	vmat.albedo_color = Color(1, 1, 1, 0.25)
	vmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vm.material = vmat
	_vapor.mesh = vm
	_vapor.visibility_aabb = AABB(Vector3(-2, -6, -3), Vector3(10, 8, 6))
	fuel.add_child(_vapor)


func _stage(id: String) -> Dyn:
	var s := Dyn.new()
	s.position = PAD_POS
	add_child(s)
	_stages[id] = s
	return s


func _bake_stage(s: Dyn) -> void:
	StaticBatcher.bake(s)
	s.visible = false


func _build_refinery_site() -> void:
	_ref_site = Dyn.new()
	_ref_site.position = REFINERY_POS
	add_child(_ref_site)
	Shapes.use("planks")
	Shapes.box(_ref_site, Vector3(0.14, 2.2, 0.14), Color(0.55, 0.38, 0.22), Vector3(-3.5, 1.1, -3.6))
	Shapes.box(_ref_site, Vector3(2.8, 1.3, 0.08), Color(0.95, 0.9, 0.8), Vector3(-3.5, 2.0, -3.64))
	Shapes.use("paint")
	for k in 4:
		Shapes.box(_ref_site, Vector3(0.5, 0.5, 0.5), Color(0.95, 0.65, 0.15), Vector3(-4.5 + k * 3.0, 0.27, 3.6))
	Shapes.use("")
	StaticBatcher.bake(_ref_site)
	Shapes.label(_ref_site, tr("REFINERY_SITE"), Vector3(-3.5, 2.0, -3.72), 28, Color(0.25, 0.2, 0.15)).rotation.y = PI
	# fuel storage spheres
	for t in TANKS:
		Shapes.use("metal")
		Shapes.ball(self, 2.6, Color(0.92, 0.92, 0.94), t + Vector3(0, 3.6, 0))
		for k in 4:
			var a := k * TAU / 4 + PI / 4
			Shapes.box(self, Vector3(0.25, 3.0, 0.25), Color(0.5, 0.52, 0.55), t + Vector3(cos(a) * 1.8, 1.5, sin(a) * 1.8))
		Shapes.use("paint")
		Shapes.cyl(self, 2.62, 2.62, 0.4, Color(0.3, 0.6, 0.3), t + Vector3(0, 3.6, 0), 24)
		Shapes.use("")
		Shapes.solid(self, Vector3(4.2, 6.2, 4.2), t + Vector3(0, 3.1, 0))


func _build_floodlights() -> void:
	for p in [Vector3(-13, 0, 5), Vector3(13, 0, 5), Vector3(-13, 0, 28), Vector3(13, 0, 28)]:
		Shapes.use("metal")
		Shapes.box(self, Vector3(0.3, 9.0, 0.3), Color(0.45, 0.47, 0.5), p + Vector3(0, 4.5, 0))
		Shapes.box(self, Vector3(1.6, 0.8, 0.4), Color(0.3, 0.32, 0.35), p + Vector3(0, 9.2, 0))
		Shapes.use("")
		var lamp := Shapes.box(self, Vector3(1.4, 0.6, 0.05), Color(1, 1, 0.9), p + Vector3(0, 9.2, 0.23 * signf(PAD_POS.z - p.z)))
		var m := StandardMaterial3D.new()
		m.emission_enabled = true
		m.albedo_color = Color(1, 1, 0.92)
		m.emission = Color(1, 0.97, 0.85)
		m.emission_energy_multiplier = 1.2
		lamp.material_override = m
		Shapes.solid(self, Vector3(0.4, 9.0, 0.4), p + Vector3(0, 4.5, 0))


# ------------------------------------------------------------------ live visuals

func sync_visuals() -> void:
	for id in _stages:
		var on := Game.level(id) > 0
		var st: Dyn = _stages[id]
		st.visible = on
		for c in st.get_children():
			if c is CollisionObject3D:
				(c as CollisionObject3D).collision_layer = 1 if on else 0
	_site.visible = Game.level("rocket_pad") == 0
	_ref_site.visible = Game.level("bio_refinery") == 0
	_vapor.emitting = Game.level("rocket_fuel") > 0
	var green := Game.rocket_ready()
	_beacon_mat.emission = Color(0.3, 1.0, 0.4) if green else Color(1, 0.25, 0.15)
	_beacon_mat.albedo_color = _beacon_mat.emission
	while _algae_nodes.size() < mini(Game.level("algae_reactor"), 6):
		var i := _algae_nodes.size()
		var t := Node3D.new()
		t.position = ALGAE_ORIGIN + Vector3((i % 3) * 2.6, 0, (i / 3) * 2.6)
		add_child(t)
		Shapes.use("metal")
		Shapes.cyl(t, 0.9, 0.95, 0.4, Color(0.4, 0.42, 0.45), Vector3(0, 0.2, 0), 16)
		Shapes.cyl(t, 0.9, 0.9, 0.3, Color(0.4, 0.42, 0.45), Vector3(0, 2.75, 0), 16)
		Shapes.use("")
		var algae := Shapes.cyl(t, 0.78, 0.78, 2.2, Color(0.25, 0.75, 0.35), Vector3(0, 1.5, 0), 16)
		var am := StandardMaterial3D.new()
		am.albedo_color = Color(0.25, 0.75, 0.35, 0.75)
		am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		am.emission_enabled = true
		am.emission = Color(0.2, 0.8, 0.3)
		am.emission_energy_multiplier = 0.5
		algae.material_override = am
		algae.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Shapes.solid(t, Vector3(1.8, 3.0, 1.8), Vector3(0, 1.5, 0))
		Shapes.label(t, tr("ITEM_ALGAE_REACTOR"), Vector3(0, 3.4, 0), 26, Color(0.8, 1.0, 0.8)).billboard = BaseMaterial3D.BILLBOARD_ENABLED
		t.scale = Vector3.ONE * 0.01
		create_tween().tween_property(t, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		_algae_nodes.append(t)
	while _drones.size() < Game.level("salvage_drone"):
		var d := Dyn.new()
		add_child(d)
		Shapes.use("metal")
		Shapes.box(d, Vector3(0.7, 0.2, 0.7), Color(0.85, 0.86, 0.88), Vector3.ZERO)
		for k in 4:
			var a := k * TAU / 4 + PI / 4
			Shapes.box(d, Vector3(0.5, 0.06, 0.08), Color(0.3, 0.3, 0.32), Vector3(cos(a) * 0.5, 0.05, sin(a) * 0.5), Vector3(0, -a, 0))
			Shapes.cyl(d, 0.22, 0.22, 0.02, Color(0.2, 0.2, 0.22), Vector3(cos(a) * 0.7, 0.14, sin(a) * 0.7), 10)
		Shapes.use("paint")
		Shapes.box(d, Vector3(0.3, 0.12, 0.3), Color(0.95, 0.75, 0.15), Vector3(0, -0.15, 0))
		Shapes.use("")
		_drones.append(d)


func zone_process(delta: float, _q: float) -> void:
	_time += delta
	_radar.rotation.y += delta * 0.6
	if _beacon_mat:
		_beacon_mat.emission_energy_multiplier = 1.0 + 1.5 * absf(sin(_time * (1.2 if Game.rocket_ready() else 2.4)))
	# drones circle over the scrap heaps, dipping down now and then to grab metal
	for i in _drones.size():
		var a := _time * 0.35 + i * TAU / maxf(_drones.size(), 1.0)
		var target: Vector3 = SCRAP[i * 3 % SCRAP.size()]
		var center := DRONE_HOME.lerp(target, 0.5 + 0.5 * sin(_time * 0.2 + i))
		var d: Node3D = _drones[i]
		d.position = center + Vector3(cos(a) * 4.0, 5.0 + sin(_time * 1.7 + i) * 0.6 - maxf(0.0, sin(_time * 0.5 + i * 1.3)) * 3.0, sin(a) * 4.0)
		d.rotation.y = -a
