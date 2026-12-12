extends LevelBase
## Chapter 2: the neighbourhood park. Same economy as the garden, plus seeds: felled trees drop
## them, and planting them in the beds grows protected trees. Goal: plant saplings and reach
## the wood target while keeping the air breathable.

const HALF := 34.0
const TREE_SEED := 20261214
const TREE_COUNT := 56
const PLAZA_R := 7.0
const PATH_W := 2.6
const LODGE_POS := Vector3(-15, 0, -24)
const KIOSK_POS := Vector3(7, 0, -25)
const GATE_IN := Vector3(0, 0, -HALF)
const GATE_OUT := Vector3(0, 0, HALF)
const BEDS := [Vector3(-15, 0, 10), Vector3(15, 0, 10), Vector3(-15, 0, -9), Vector3(15, 0, -9)]
const MOSS_ORIGIN := Vector3(-24, 0, -16)
const WATER_SHADER := preload("res://assets/shaders/water.gdshader")

var _moss_nodes: Array = []
var _plots: Array = []
var _spray: CPUParticles3D


func _init() -> void:
	chapter_number = 2
	area_half = HALF
	spawn = Vector3(0, 0.2, -HALF + 4.0)
	spawn_yaw = PI
	robot_home = KIOSK_POS + Vector3(3, 0, 3)
	yard_bench = [Vector3(21, 0, -28), Vector3(21, 0, -24), Vector3(21, 0, -20)]
	yard_sawmill = [Vector3(28, 0, -27), Vector3(28, 0, -21)]
	cart_pos = Vector3(14, 0, -21)
	plant_origin = Vector3(-8, 0, -29)
	grass_color = Color(0.36, 0.58, 0.24)
	tree_styles = {"broad": 0.3, "oak": 0.25, "birch": 0.25, "poplar": 0.1, "pine": 0.1}


func build_level() -> void:
	_build_paths_and_plaza()
	_build_lodge()
	build_market(KIOSK_POS, PI)
	var col := Color(0.22, 0.3, 0.26)
	_iron_fence(Vector3(-HALF, 0, -HALF), Vector3(HALF, 0, -HALF), col, GATE_IN)
	_iron_fence(Vector3(-HALF, 0, HALF), Vector3(HALF, 0, HALF), col, GATE_OUT)
	_iron_fence(Vector3(-HALF, 0, -HALF), Vector3(-HALF, 0, HALF), col)
	_iron_fence(Vector3(HALF, 0, -HALF), Vector3(HALF, 0, HALF), col)
	_entrance_arch(GATE_IN)
	build_gate(GATE_OUT, "GATE_LABEL_2", Color(0.5, 0.55, 0.5))
	_build_beds()
	_build_furniture()
	_build_playground(Vector3(24, 0, 22))
	spawn_trees(0, TREE_COUNT, Vector3.ZERO, Vector2(HALF - 2.5, HALF - 2.5), TREE_SEED, {"small": 0.35, "medium": 0.45, "big": 0.2}, 3.4)
	scatter_nature(44, 777, HALF - 2.0)
	for k in 3:
		Props.place(self, "planter_box_01", LODGE_POS + Vector3(2.2 + k * 1.4, 0, 4.2), 0.0)
	Props.place(self, "dead_tree_trunk", Vector3(-26, 0, 24), 0.7)


func after_start() -> void:
	for plot in _plots:
		plot._refresh(false)
	if not GameLaunch.continue_save or Game.planted == 0 and Game.trees_cut == 0:
		hud.toast(tr("PARK_WELCOME"), Color(0.75, 1.0, 0.55))


func _on_path(p: Vector3, margin := 0.0) -> bool:
	var w := PATH_W / 2 + margin
	return absf(p.x) < w or absf(p.z) < w


func grass_blocked(p: Vector3) -> bool:
	if Vector2(p.x, p.z).length() < PLAZA_R + 0.3:
		return true
	if _on_path(p) and maxf(absf(p.x), absf(p.z)) < HALF + 1.0:
		return true
	if absf(p.x - LODGE_POS.x) < 4.2 and absf(p.z - LODGE_POS.z) < 3.6:
		return true
	for b in BEDS:
		if absf(p.x - b.x) < 4.2 and absf(p.z - b.z) < 3.2:
			return true
	return false


func tree_blocked(p: Vector3) -> bool:
	if Vector2(p.x, p.z).length() < PLAZA_R + 2.5:
		return true
	if _on_path(p, 1.6):
		return true
	if absf(p.x - LODGE_POS.x) < 6.5 and absf(p.z - LODGE_POS.z) < 6.0:
		return true
	if p.distance_to(KIOSK_POS) < 5.0 or p.distance_to(spawn) < 4.0:
		return true
	if p.x > 11.0 and p.z < -15.0:
		return true  # machine yard
	if p.x < -19.0 and p.z > -21.0 and p.z < -11.0:
		return true  # moss tanks
	if absf(p.x - plant_origin.x - 3.0) < 4.5 and absf(p.z - plant_origin.z) < 2.5:
		return true  # potted plants
	for b in BEDS:
		if absf(p.x - b.x) < 5.5 and absf(p.z - b.z) < 4.5:
			return true
	if p.distance_to(Vector3(24, 0, 22)) < 7.0:
		return true  # playground
	return false


# ------------------------------------------------------------------ building

func _build_paths_and_plaza() -> void:
	Shapes.use("stone")
	var pave := Color(0.74, 0.7, 0.64)
	# cross paths, slightly raised, with kerbs
	for axis in 2:
		for side in [-1.0, 1.0]:
			var length := HALF - PLAZA_R + 0.5
			var c := Vector3(0, 0.04, 0)
			c[axis * 2] = side * (PLAZA_R + length / 2 - 0.3)
			var size := Vector3(PATH_W, 0.08, length) if axis == 1 else Vector3(length, 0.08, PATH_W)
			Shapes.box(self, size, pave, c)
			for k in [-1.0, 1.0]:
				var kc := c + (Vector3(k * PATH_W / 2, 0.03, 0) if axis == 1 else Vector3(0, 0.03, k * PATH_W / 2))
				var ks := Vector3(0.18, 0.14, length) if axis == 1 else Vector3(length, 0.14, 0.18)
				Shapes.box(self, ks, pave.darkened(0.2), kc)
	# round plaza
	var plaza := CylinderMesh.new()
	plaza.top_radius = PLAZA_R
	plaza.bottom_radius = PLAZA_R
	plaza.height = 0.1
	plaza.radial_segments = 48
	Shapes.mesh(self, plaza, pave.lightened(0.05), Vector3(0, 0.05, 0))
	var ring := CylinderMesh.new()
	ring.top_radius = PLAZA_R + 0.15
	ring.bottom_radius = PLAZA_R + 0.15
	ring.height = 0.08
	ring.radial_segments = 48
	Shapes.mesh(self, ring, pave.darkened(0.25), Vector3(0, 0.03, 0))
	# fountain: stone basin, water, column and spray
	var basin := CylinderMesh.new()
	basin.top_radius = 3.0
	basin.bottom_radius = 3.2
	basin.height = 0.7
	basin.radial_segments = 32
	Shapes.mesh(self, basin, Color(0.8, 0.78, 0.72), Vector3(0, 0.35, 0))
	Shapes.solid(self, Vector3(5.2, 1.2, 5.2), Vector3(0, 0.6, 0))
	var water := CylinderMesh.new()
	water.top_radius = 2.75
	water.bottom_radius = 2.75
	water.height = 0.05
	water.radial_segments = 32
	var wmi := MeshInstance3D.new()
	wmi.mesh = water
	var wm := ShaderMaterial.new()
	wm.shader = WATER_SHADER
	wmi.material_override = wm
	wmi.position = Vector3(0, 0.68, 0)
	add_child(wmi)
	Shapes.cyl(self, 0.35, 0.5, 1.6, Color(0.82, 0.8, 0.74), Vector3(0, 1.2, 0), 16)
	Shapes.cyl(self, 1.1, 0.9, 0.2, Color(0.82, 0.8, 0.74), Vector3(0, 2.0, 0), 24)
	Shapes.use("")
	_spray = CPUParticles3D.new()
	_spray.position = Vector3(0, 2.2, 0)
	_spray.amount = 260
	_spray.lifetime = 1.4
	_spray.direction = Vector3.UP
	_spray.spread = 18.0
	_spray.initial_velocity_min = 3.0
	_spray.initial_velocity_max = 3.8
	_spray.gravity = Vector3(0, -6.5, 0)
	_spray.scale_amount_min = 0.04
	_spray.scale_amount_max = 0.08
	var drop := SphereMesh.new()
	drop.radius = 0.35
	drop.height = 0.9
	drop.radial_segments = 6
	drop.rings = 3
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.8, 0.92, 1.0, 0.7)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.roughness = 0.1
	drop.material = dm
	_spray.mesh = drop
	add_child(_spray)


func _build_lodge() -> void:
	var h := Node3D.new()
	h.position = LODGE_POS
	add_child(h)
	var w := 7.0
	var d := 5.0
	var front := d / 2
	var wood := Color(0.62, 0.42, 0.26)
	Shapes.use("stone")
	Shapes.box(h, Vector3(w + 0.3, 0.45, d + 0.3), Color(0.6, 0.58, 0.54), Vector3(0, 0.2, 0))
	Shapes.use("planks")
	# log-cabin walls: stacked horizontal planks
	for i in 9:
		var y := 0.6 + i * 0.36
		var tone := wood.lightened(0.04 if i % 2 == 0 else -0.02)
		Shapes.box(h, Vector3(w, 0.34, 0.22), tone, Vector3(0, y, front))
		Shapes.box(h, Vector3(w, 0.34, 0.22), tone, Vector3(0, y, -front))
		Shapes.box(h, Vector3(0.22, 0.34, d), tone, Vector3(-w / 2, y, 0))
		Shapes.box(h, Vector3(0.22, 0.34, d), tone, Vector3(w / 2, y, 0))
	Shapes.solid(h, Vector3(w, 3.6, d), Vector3(0, 1.8, 0))
	# green roof
	Shapes.use("tiles")
	var roof := Color(0.32, 0.5, 0.32)
	var slope := atan2(1.8, d / 2 + 0.5)
	var slab := Vector3(w + 0.9, 0.2, sqrt(pow(d / 2 + 0.5, 2) + 1.8 * 1.8) + 0.2)
	Shapes.box(h, slab, roof, Vector3(0, 4.35, d / 4 + 0.25), Vector3(slope, 0, 0))
	Shapes.box(h, slab, roof.darkened(0.08), Vector3(0, 4.35, -d / 4 - 0.25), Vector3(-slope, 0, 0))
	Shapes.use("planks")
	Shapes.prism(h, Vector3(d, 1.8, w - 0.1), wood, Vector3(0, 4.15, 0), Vector3(0, PI / 2, 0))
	# door, window, sign
	Shapes.box(h, Vector3(1.3, 2.3, 0.12), Color(0.38, 0.24, 0.14), Vector3(-1.2, 1.55, front + 0.12))
	Shapes.ball(h, 0.06, Color(1, 0.85, 0.3), Vector3(-0.75, 1.5, front + 0.2))
	Shapes.use("")
	Shapes.box(h, Vector3(1.6, 1.1, 0.06), Color(0.55, 0.8, 0.98), Vector3(1.6, 2.1, front + 0.12))
	Shapes.use("planks")
	Shapes.box(h, Vector3(1.8, 0.12, 0.2), Color(0.95, 0.92, 0.85), Vector3(1.6, 2.7, front + 0.14))
	Shapes.box(h, Vector3(1.8, 0.12, 0.3), Color(0.95, 0.92, 0.85), Vector3(1.6, 1.5, front + 0.16))
	Shapes.box(h, Vector3(2.6, 0.12, 1.6), wood.darkened(0.2), Vector3(-1.2, 3.0, front + 0.8), Vector3(-0.2, 0, 0))
	for x in [-2.4, 0.0]:
		Shapes.box(h, Vector3(0.14, 3.0, 0.14), wood.darkened(0.25), Vector3(x, 1.5, front + 1.5))
	Shapes.use("")
	Shapes.label(h, tr("LODGE_SIGN"), Vector3(0, 3.6, front + 1.6), 52, Color(1, 0.95, 0.75)).billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	add_house_door(LODGE_POS + Vector3(-1.2, 0, front + 0.5))


func _iron_fence(a: Vector3, b: Vector3, col: Color, gap := Vector3(INF, 0, INF)) -> void:
	var f := Node3D.new()
	add_child(f)
	Shapes.use("metal")
	var length := a.distance_to(b)
	var dir := (b - a).normalized()
	var rot := Vector3(0, atan2(-dir.z, dir.x), 0)
	var n := int(length / 0.5)
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		if p.distance_to(gap) < 2.4:
			continue
		var big := i % 6 == 0
		Shapes.box(f, Vector3(0.12 if big else 0.05, 1.6 if big else 1.4, 0.12 if big else 0.05), col, p + Vector3(0, 0.8 if big else 0.7, 0))
		if big:
			Shapes.ball(f, 0.1, col.lightened(0.1), p + Vector3(0, 1.65, 0))
	var segments := [[a, b]]
	if gap.x != INF:
		var t := clampf((gap - a).dot(dir), 0.0, length)
		segments = [[a, a + dir * (t - 2.3)], [a + dir * (t + 2.3), b]]
	for seg in segments:
		var s0: Vector3 = seg[0]
		var s1: Vector3 = seg[1]
		var m := (s0 + s1) / 2
		var l := s0.distance_to(s1)
		for y in [0.25, 1.25]:
			Shapes.box(f, Vector3(l, 0.06, 0.06), col, m + Vector3(0, y, 0), rot)
		Shapes.solid(f, Vector3(l, 2.5, 0.4), m + Vector3(0, 1.25, 0), rot)
	Shapes.use("")


func _entrance_arch(pos: Vector3) -> void:
	Shapes.use("metal")
	var col := Color(0.22, 0.3, 0.26)
	for x in [-2.2, 2.2]:
		Shapes.box(self, Vector3(0.25, 3.4, 0.25), col, pos + Vector3(x, 1.7, 0))
	Shapes.box(self, Vector3(4.8, 0.3, 0.25), col, pos + Vector3(0, 3.4, 0))
	Shapes.use("")
	Shapes.label(self, tr("PARK_SIGN"), pos + Vector3(0, 3.9, 0.1), 64, Color(1, 0.95, 0.7))


func _build_beds() -> void:
	var idx := 0
	for b in BEDS:
		Shapes.use("planks")
		var edge := Color(0.62, 0.45, 0.28)
		Shapes.box(self, Vector3(7.6, 0.3, 0.2), edge, b + Vector3(0, 0.15, -2.6))
		Shapes.box(self, Vector3(7.6, 0.3, 0.2), edge, b + Vector3(0, 0.15, 2.6))
		Shapes.box(self, Vector3(0.2, 0.3, 5.4), edge, b + Vector3(-3.7, 0.15, 0))
		Shapes.box(self, Vector3(0.2, 0.3, 5.4), edge, b + Vector3(3.7, 0.15, 0))
		Shapes.use("dirt")
		Shapes.box(self, Vector3(7.2, 0.12, 5.0), Color(0.45, 0.33, 0.22), b + Vector3(0, 0.06, 0))
		Shapes.use("")
		for k in 6:
			var pos: Vector3 = b + Vector3(-2.4 + (k % 3) * 2.4, 0.1, -1.25 + (k / 3) * 2.5)
			var plot := PlantPlot.new()
			plot.position = pos
			add_child(plot)
			Game.register_plot(pos)
			plot.build(idx)
			_plots.append(plot)
			idx += 1
		var bed_sign := Shapes.label(self, tr("BED_SIGN"), b + Vector3(0, 1.4, 2.9), 36, Color(0.85, 1.0, 0.7))
		bed_sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y


func _build_furniture() -> void:
	# benches and lamp posts along the paths
	for axis in 2:
		for side in [-1.0, 1.0]:
			for k in 3:
				var dist := PLAZA_R + 5.0 + k * 8.0
				var along := Vector3(0, 0, side * dist) if axis == 1 else Vector3(side * dist, 0, 0)
				var out := Vector3(PATH_W / 2 + 1.0, 0, 0) if axis == 1 else Vector3(0, 0, PATH_W / 2 + 1.0)
				var face := (PI / 2 if axis == 1 else 0.0)
				if k % 2 == 0:
					_bench(along + out, face + PI)
					_lamp(along - out)
				else:
					_lamp(along + out)
					_bench(along - out, face)
	# bins next to the plaza
	Shapes.use("metal")
	for a in [0.8, 2.4, 3.9, 5.5]:
		var p := Vector3(cos(a), 0, sin(a)) * (PLAZA_R + 1.2)
		Shapes.cyl(self, 0.28, 0.24, 0.8, Color(0.25, 0.42, 0.3), p + Vector3(0, 0.4, 0), 12)
	Shapes.use("")


func _bench(p: Vector3, rot_y: float) -> void:
	var b := Node3D.new()
	b.position = p
	b.rotation.y = rot_y
	add_child(b)
	Shapes.use("planks")
	var wood := Color(0.72, 0.5, 0.3)
	for k in 3:
		Shapes.box(b, Vector3(1.8, 0.05, 0.14), wood, Vector3(0, 0.48, -0.2 + k * 0.17))
	for k in 2:
		Shapes.box(b, Vector3(1.8, 0.14, 0.05), wood, Vector3(0, 0.75 + k * 0.2, -0.32), Vector3(-0.15, 0, 0))
	Shapes.use("metal")
	for x in [-0.75, 0.75]:
		Shapes.box(b, Vector3(0.06, 0.48, 0.5), Color(0.2, 0.22, 0.22), Vector3(x, 0.24, -0.05))
		Shapes.box(b, Vector3(0.06, 0.5, 0.06), Color(0.2, 0.22, 0.22), Vector3(x, 0.8, -0.35), Vector3(-0.15, 0, 0))
	Shapes.use("")
	Shapes.solid(b, Vector3(1.8, 1.0, 0.6), Vector3(0, 0.5, -0.05))


func _lamp(p: Vector3) -> void:
	Props.place(self, "street_lamp_01", p, randf() * 0.0)
	Shapes.solid(self, Vector3(0.3, 3.0, 0.3), p + Vector3(0, 1.5, 0))


func _build_playground(c: Vector3) -> void:
	Shapes.use("dirt")
	var sand := CylinderMesh.new()
	sand.top_radius = 5.5
	sand.bottom_radius = 5.5
	sand.height = 0.06
	sand.radial_segments = 32
	Shapes.mesh(self, sand, Color(0.9, 0.8, 0.6), c + Vector3(0, 0.03, 0))
	# slide
	Shapes.use("paint")
	var red := Color(0.9, 0.3, 0.25)
	var blue := Color(0.25, 0.5, 0.85)
	for x in [-0.5, 0.5]:
		for z in [-0.5, 0.5]:
			Shapes.box(self, Vector3(0.1, 2.0, 0.1), blue, c + Vector3(-2 + x, 1.0, z))
	Shapes.box(self, Vector3(1.2, 0.1, 1.2), red, c + Vector3(-2, 2.0, 0))
	Shapes.box(self, Vector3(0.9, 0.06, 3.2), Color(0.95, 0.8, 0.2), c + Vector3(-2, 1.05, 2.0), Vector3(0.62, 0, 0))
	for k in 6:
		Shapes.box(self, Vector3(0.9, 0.05, 0.12), blue, c + Vector3(-2, 0.3 + k * 0.3, -0.75 - k * 0.12))
	# swing
	for x in [1.0, 4.0]:
		Shapes.box(self, Vector3(0.12, 2.6, 0.12), red, c + Vector3(x, 1.3, -0.8), Vector3(0.25, 0, 0))
		Shapes.box(self, Vector3(0.12, 2.6, 0.12), red, c + Vector3(x, 1.3, 0.8), Vector3(-0.25, 0, 0))
	Shapes.box(self, Vector3(3.3, 0.12, 0.12), blue, c + Vector3(2.5, 2.55, 0))
	Shapes.use("metal")
	for x in [2.0, 3.0]:
		for dx in [-0.25, 0.25]:
			Shapes.box(self, Vector3(0.03, 1.8, 0.03), Color(0.6, 0.6, 0.62), c + Vector3(x + dx, 1.6, 0))
	Shapes.use("planks")
	for x in [2.0, 3.0]:
		Shapes.box(self, Vector3(0.6, 0.06, 0.3), Color(0.7, 0.5, 0.3), c + Vector3(x, 0.68, 0))
	Shapes.use("")
	Shapes.solid(self, Vector3(9, 2.5, 4), c + Vector3(0.5, 1.25, 0))


# ------------------------------------------------------------------ moss tanks

func sync_extra() -> void:
	while _moss_nodes.size() < Game.level("moss_tank"):
		var i := _moss_nodes.size()
		var t := Node3D.new()
		t.position = MOSS_ORIGIN + Vector3((i % 2) * 2.2, 0, (i / 2) * 2.2)
		add_child(t)
		Shapes.use("metal")
		Shapes.cyl(t, 0.62, 0.62, 0.25, Color(0.5, 0.52, 0.55), Vector3(0, 0.12, 0), 16)
		Shapes.cyl(t, 0.62, 0.62, 0.2, Color(0.5, 0.52, 0.55), Vector3(0, 2.0, 0), 16)
		Shapes.cyl(t, 0.08, 0.08, 0.5, Color(0.3, 0.3, 0.32), Vector3(0.3, 2.3, 0), 8)
		Shapes.use("")
		var moss := Shapes.cyl(t, 0.5, 0.5, 1.6, Color(0.3, 0.62, 0.22), Vector3(0, 1.05, 0), 16)
		moss.material_override = Shapes.leaf_mat(Color(0.3, 0.62, 0.22), 6.0)
		var glass := Shapes.cyl(t, 0.56, 0.56, 1.7, Color(0.8, 0.95, 1.0), Vector3(0, 1.05, 0), 20)
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(0.8, 0.95, 1.0, 0.25)
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.roughness = 0.05
		gm.metallic_specular = 0.9
		glass.material_override = gm
		Shapes.solid(t, Vector3(1.2, 2.2, 1.2), Vector3(0, 1.1, 0))
		t.scale = Vector3.ONE * 0.01
		create_tween().tween_property(t, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		_moss_nodes.append(t)


func chapter_process(_delta: float, q: float) -> void:
	_spray.emitting = q > 0.25
