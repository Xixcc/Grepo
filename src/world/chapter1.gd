extends Node3D
## Chapter 1: Home garden. Builds the level, the sky/fog that follows oxygen,
## and bridges Game (simulation) <-> 3D nodes (trees, robots, plants, players).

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

const HUD_SCENE := preload("res://src/ui/hud.gd")
const GROUND_SHADER := preload("res://assets/shaders/ground.gdshader")
const GRASS_SHADER := preload("res://assets/shaders/grass.gdshader")
const GRASS_BLADES := 40000

var player: Player
var hud: Node
var _env: Environment
var _sky: ProceduralSkyMaterial
var _sun: DirectionalLight3D
var _tree_nodes := {}
var _robot_nodes: Array = []
var _plant_nodes: Array = []
var _gate_door: Node3D
var _gate: Interactable
var _breath_timer := 0.0
var _ground_mat: ShaderMaterial
var _grass_mat: ShaderMaterial
var _clouds: Node3D
var _machine_nodes: Array = []
var _cart: Node3D
var _fields: Array = []


func _ready() -> void:
	_build_environment()
	_build_ground()
	_build_house()
	_build_fence_and_gate()
	_build_counter()
	_build_fields()
	_build_scenery()
	Game.new_run(Game.slot)
	Game.robot_home = COUNTER_POS + Vector3(-2.0, 0, -2.0)
	Game.slot = Game.slot
	_spawn_trees()
	_spawn_field_trees()
	if GameLaunch.continue_save:
		Game.apply_save(Platform.load_game(Game.slot))
	if GameLaunch.oxygen_override >= 0.0:
		Game.oxygen = GameLaunch.oxygen_override
	if GameLaunch.wood_override >= 0.0:
		Game.wood = GameLaunch.wood_override
	if GameLaunch.money_override >= 0.0:
		Game.money = GameLaunch.money_override
	for id in Game.trees:
		var td: Dictionary = Game.trees[id]
		if td["locked"]:
			_tree_nodes[id].hide_locked()
		elif not td["alive"]:
			_tree_nodes[id].fell(Vector3.FORWARD, true)
	_spawn_player()
	hud = HUD_SCENE.new()
	add_child(hud)
	hud.bind(player)
	Game.tree_hit.connect(_on_tree_hit)
	Game.tree_felled.connect(_on_tree_felled)
	Game.tree_regrown.connect(func(id: int) -> void:
		if _tree_nodes.has(id):
			_tree_nodes[id].regrow())
	Game.sold.connect(func(_m: float) -> void: Music.sfx("coin", -6.0))
	Game.item_bought.connect(_on_item_bought)
	Game.changed.connect(_sync_visual_counts)
	Game.goal_reached.connect(_on_goal_reached)
	Game.team_wiped.connect(func() -> void: hud.toast(tr("HUD_TEAM_WIPE") % int(Balance.get_value("oxygen.team_wipe_reset_to", 20))))
	Game.start()
	_sync_visual_counts()
	_update_gate()
	Music.play("ambient")
	if GameLaunch.autoshot:
		_autoshot()


# ------------------------------------------------------------------ building

func _build_environment() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_sky = ProceduralSkyMaterial.new()
	_sky.sky_top_color = Color(0.35, 0.6, 0.95)
	_sky.sky_horizon_color = Color(0.95, 0.82, 0.62)
	_sky.ground_horizon_color = Color(0.85, 0.75, 0.6)
	_sky.ground_bottom_color = Color(0.3, 0.35, 0.25)
	_sky.sun_angle_max = 30.0
	var sky := Sky.new()
	sky.sky_material = _sky
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.9
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.tonemap_exposure = 1.1
	_env.fog_enabled = true
	_env.fog_light_color = Color(0.9, 0.85, 0.75)
	_env.fog_density = 0.004
	_env.fog_sky_affect = 0.3
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.15
	_env.ssao_enabled = true
	_env.ssao_intensity = 1.6
	_env.ssil_enabled = true
	_env.glow_enabled = true
	_env.glow_intensity = 0.4
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.rotation = Vector3(deg_to_rad(-32), deg_to_rad(-140), 0)
	_sun.light_color = Color(1.0, 0.88, 0.7)
	_sun.light_energy = 1.25
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 70.0
	_sun.shadow_blur = 1.5
	add_child(_sun)


func _build_ground() -> void:
	var ground := Node3D.new()
	add_child(ground)
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = GROUND_SHADER
	Shapes.mesh(ground, plane, Color.WHITE).material_override = _ground_mat
	_build_grass(ground)
	Shapes.solid(ground, Vector3(400, 1, 400), Vector3(0, -0.5, 0))
	# stone path from house to gate
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var z := HOUSE_POS.z + 5.0
	while z < GATE_POS.z:
		var c := CylinderMesh.new()
		c.top_radius = rng.randf_range(0.45, 0.6)
		c.bottom_radius = c.top_radius
		c.height = 0.06
		c.radial_segments = 7
		Shapes.mesh(ground, c, Color(0.75, 0.72, 0.66), Vector3(rng.randf_range(-0.4, 0.4), 0.03, z))
		z += 1.3


func _build_grass(parent: Node3D) -> void:
	# one blade = a thin tapered triangle pair; UV.y = 1 at the tip (used for wind + colour)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.028
	var h := 0.24
	var verts := [Vector3(-w, 0, 0), Vector3(w, 0, 0), Vector3(-w * 0.5, h * 0.55, 0), Vector3(w * 0.5, h * 0.55, 0), Vector3(0, h, 0)]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(0, 0.55), Vector2(1, 0.55), Vector2(0.5, 1)]
	for tri in [[0, 1, 2], [1, 3, 2], [2, 3, 4]]:
		for i in tri:
			st.set_normal(Vector3(0, 0.6, 1).normalized())
			st.set_uv(uvs[i])
			st.add_vertex(verts[i])
	var blade := st.commit()
	_grass_mat = ShaderMaterial.new()
	_grass_mat.shader = GRASS_SHADER
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = blade
	mm.instance_count = GRASS_BLADES
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var half := GARDEN_HALF + 14.0
	for i in GRASS_BLADES:
		var p := Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half))
		if absf(p.x - HOUSE_POS.x) < 5.2 and absf(p.z - HOUSE_POS.z) < 3.8:
			p.y = -1.0  # hide under the house
		if absf(p.x) < 0.9 and p.z > HOUSE_POS.z + 3.0:
			p.y = -1.0  # keep the path clear
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 1.25))
		mm.set_instance_transform(i, Transform3D(b, p))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _grass_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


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
	# the door is the upgrade menu
	var door := Interactable.new()
	door.hint_key = "HINT_HOUSE"
	door.position = HOUSE_POS + Vector3(0, 0, front + 0.5)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.6, 2.4, 0.6)
	cs.shape = shape
	cs.position.y = 1.2
	door.add_child(cs)
	add_child(door)
	door.used.connect(func(_p: Node) -> void: hud.open_house())


func _build_fence_and_gate() -> void:
	var f := Node3D.new()
	add_child(f)
	var col := Color(0.86, 0.75, 0.55)
	var half := GARDEN_HALF
	var sides := [[Vector3(-half, 0, -half), Vector3(half, 0, -half)], [Vector3(-half, 0, half), Vector3(half, 0, half)],
		[Vector3(-half, 0, -half), Vector3(-half, 0, half)], [Vector3(half, 0, -half), Vector3(half, 0, half)]]
	for s in sides:
		var a: Vector3 = s[0]
		var b: Vector3 = s[1]
		var length := a.distance_to(b)
		var n := int(length / 2.0)
		for i in n + 1:
			var p := a.lerp(b, float(i) / n)
			if p.distance_to(GATE_POS) < 2.2:
				continue
			Shapes.box(f, Vector3(0.18, 1.2, 0.18), col, p + Vector3(0, 0.6, 0))
		var mid := (a + b) / 2
		var rot := Vector3(0, PI / 2 if absf(a.x - b.x) < 0.1 else 0.0, 0)
		var is_gate_side := absf(a.z - half) < 0.1 and absf(b.z - half) < 0.1
		if is_gate_side:
			for seg in [[a, GATE_POS - Vector3(2, 0, 0)], [GATE_POS + Vector3(2, 0, 0), b]]:
				var m: Vector3 = (seg[0] + seg[1]) / 2
				var l: float = seg[0].distance_to(seg[1])
				for y in [0.45, 0.95]:
					Shapes.box(f, Vector3(l, 0.12, 0.06), col, m + Vector3(0, y, 0))
				Shapes.solid(f, Vector3(l, 2.5, 0.4), m + Vector3(0, 1.25, 0))
		else:
			for y in [0.45, 0.95]:
				Shapes.box(f, Vector3(length, 0.12, 0.06), col, mid + Vector3(0, y, 0), rot)
			Shapes.solid(f, Vector3(length, 2.5, 0.4), mid + Vector3(0, 1.25, 0), rot)
	# gate
	_gate = Interactable.new()
	_gate.position = GATE_POS
	_gate.hint_key = "HINT_GATE_LOCKED"
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(4, 2.5, 0.4)
	cs.shape = shape
	cs.position.y = 1.25
	_gate.add_child(cs)
	add_child(_gate)
	for x in [-2.0, 2.0]:
		Shapes.box(_gate, Vector3(0.3, 2.6, 0.3), col.darkened(0.2), Vector3(x, 1.3, 0))
	Shapes.box(_gate, Vector3(4.3, 0.3, 0.3), col.darkened(0.2), Vector3(0, 2.6, 0))
	Shapes.label(_gate, tr("GATE_LABEL"), Vector3(0, 3.1, 0.2), 48)
	_gate_door = Node3D.new()
	_gate.add_child(_gate_door)
	for i in 6:
		Shapes.box(_gate_door, Vector3(0.5, 1.6, 0.08), col, Vector3(-1.5 + i * 0.6, 0.9, 0))
	_gate.used.connect(func(_p: Node) -> void:
		if Game.goal_met():
			Game.request_finish_chapter())


func _build_counter() -> void:
	var c := Interactable.new()
	c.position = COUNTER_POS
	c.rotation.y = PI + 0.6
	c.hint_key = "HINT_SHOP"
	add_child(c)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.2, 1.1, 1.2)
	cs.shape = shape
	cs.position.y = 0.55
	c.add_child(cs)
	Shapes.use("planks")
	Shapes.box(c, Vector3(3.2, 1.0, 1.2), Color(0.78, 0.55, 0.33), Vector3(0, 0.5, 0))
	Shapes.box(c, Vector3(3.4, 0.1, 1.4), Color(0.92, 0.8, 0.58), Vector3(0, 1.05, 0))
	for x in [-1.5, 1.5]:
		Shapes.box(c, Vector3(0.14, 2.8, 0.14), Color(0.55, 0.38, 0.22), Vector3(x, 1.4, -0.5))
		Shapes.box(c, Vector3(0.14, 2.5, 0.14), Color(0.55, 0.38, 0.22), Vector3(x, 1.25, 0.6))
	# price board
	Shapes.box(c, Vector3(2.2, 0.8, 0.08), Color(0.25, 0.32, 0.26), Vector3(0, 2.2, -0.55))
	# striped cloth awning
	Shapes.use("cloth")
	for i in 6:
		var stripe := Color(0.95, 0.35, 0.3) if i % 2 == 0 else Color(0.98, 0.95, 0.9)
		Shapes.box(c, Vector3(0.6, 0.06, 1.9), stripe, Vector3(-1.5 + 0.6 * i, 2.85, 0.15), Vector3(0.22, 0, 0))
		Shapes.cyl(c, 0.3, 0.3, 0.06, stripe, Vector3(-1.5 + 0.6 * i, 2.62, 1.08)).rotation.x = PI / 2
	# crates with goods
	Shapes.use("planks")
	for k in 3:
		Shapes.box(c, Vector3(0.6, 0.5, 0.6), Color(0.72, 0.52, 0.3), Vector3(-2.2 - (k % 2) * 0.1, 0.25 + (k / 2) * 0.5, 0.4 - k * 0.35))
	Shapes.use("bark")
	Shapes.cyl(c, 0.15, 0.15, 0.6, Color(0.55, 0.36, 0.2), Vector3(-0.9, 1.25, 0.1)).rotation.z = PI / 2
	Shapes.cyl(c, 0.12, 0.12, 0.5, Color(0.6, 0.4, 0.22), Vector3(-0.8, 1.42, 0.1)).rotation.z = PI / 2
	Shapes.use("planks")
	for k in 4:
		Shapes.box(c, Vector3(0.9, 0.06, 0.22), Color(0.93, 0.78, 0.55), Vector3(0.7, 1.14 + k * 0.07, 0.1))
	Shapes.use("")
	Shapes.label(c, tr("SHOP_TITLE").to_upper(), Vector3(0, 3.4, 0), 72, Color(1, 0.95, 0.7)).billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	c.used.connect(func(_p: Node) -> void: hud.open_market())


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
			var t := ChopTree.new()
			t.position = spots[k]
			add_child(t)
			t.setup(id, "sapling", rng)
			_tree_nodes[id] = t
			Game.register_tree(id, "sapling", spots[k], i)


func _build_scenery() -> void:
	var s := Node3D.new()
	add_child(s)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	# distant forest ring and hills (decor only, not choppable)
	for i in 160:
		var a := rng.randf() * TAU
		var r := rng.randf_range(38.0, 90.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		var h := rng.randf_range(5, 11)
		Shapes.cyl(s, 0.25, 0.35, h * 0.5, Color(0.45, 0.3, 0.18), p + Vector3(0, h * 0.25, 0), 6)
		var shade := Color(0.25, 0.5, 0.25).lightened(float(rng.randi() % 4) * 0.05)
		Shapes.leaf_ball(s, h * 0.3, shade, p + Vector3(0, h * 0.6, 0), 1.1, 10.0)
		Shapes.leaf_ball(s, h * 0.2, shade.lightened(0.08), p + Vector3(h * 0.12, h * 0.78, 0), 1.0, 10.0)
	for i in 10:
		var a := rng.randf() * TAU
		var p := Vector3(cos(a) * 150, -12, sin(a) * 150)
		Shapes.ball(s, rng.randf_range(30, 50), Color(0.4, 0.58, 0.35), p, 0.6)
	# rocket on the horizon: the long-term goal is always visible
	var rocket := Node3D.new()
	rocket.position = Vector3(70, 0, 120)
	s.add_child(rocket)
	Shapes.box(rocket, Vector3(14, 1, 14), Color(0.6, 0.6, 0.62), Vector3(0, 0.5, 0))
	for x in [-5.0, 5.0]:
		for z in [-5.0, 5.0]:
			Shapes.box(rocket, Vector3(0.6, 34, 0.6), Color(0.85, 0.45, 0.2), Vector3(x, 17, z))
	Shapes.cyl(rocket, 2.6, 2.6, 16, Color(0.92, 0.92, 0.95), Vector3(0, 9, 0), 12)
	Shapes.label(rocket, "?", Vector3(0, 24, 0), 600, Color(1, 1, 1, 0.8)).billboard = BaseMaterial3D.BILLBOARD_ENABLED
	# bushes and rocks inside the garden
	for i in 26:
		var p := Vector3(rng.randf_range(-GARDEN_HALF + 1, GARDEN_HALF - 1), 0, rng.randf_range(-GARDEN_HALF + 1, GARDEN_HALF - 1))
		if absf(p.x - HOUSE_POS.x) < 6.0 and absf(p.z - HOUSE_POS.z) < 5.0 or absf(p.x) < 1.5:
			continue
		if i % 3 == 0:
			var rock := Shapes.ball(s, rng.randf_range(0.25, 0.55), Color(0.62, 0.6, 0.56).lightened(rng.randf() * 0.1), p, 0.6)
			rock.rotation = Vector3(rng.randf(), rng.randf() * TAU, rng.randf())
		else:
			var bc := Color(0.28, 0.55, 0.26).lightened(float(i % 3) * 0.06)
			for k in 3:
				Shapes.leaf_ball(s, rng.randf_range(0.35, 0.5), bc, p + Vector3(rng.randf_range(-0.35, 0.35), 0.3, rng.randf_range(-0.35, 0.35)), 0.8, 2.0)
	# drifting clouds
	_clouds = Node3D.new()
	s.add_child(_clouds)
	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.albedo_color = Color(1, 1, 1)
	cloud_mat.emission_enabled = true
	cloud_mat.emission = Color(0.9, 0.88, 0.85)
	cloud_mat.emission_energy_multiplier = 0.35
	cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	for i in 14:
		var c := Node3D.new()
		c.position = Vector3(rng.randf_range(-160, 160), rng.randf_range(45, 70), rng.randf_range(-160, 160))
		_clouds.add_child(c)
		for k in 4:
			var b := Shapes.ball(c, rng.randf_range(6, 11), Color.WHITE, Vector3(k * 7.0 - 10, rng.randf_range(-1, 2), rng.randf_range(-3, 3)), 0.55)
			b.material_override = cloud_mat
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# flowers inside the garden
	for i in 60:
		var p := Vector3(rng.randf_range(-GARDEN_HALF + 1, GARDEN_HALF - 1), 0, rng.randf_range(-GARDEN_HALF + 1, GARDEN_HALF - 1))
		var col: Color = [Color(1, 0.85, 0.3), Color(1, 0.5, 0.6), Color(0.95, 0.95, 1), Color(0.7, 0.5, 1)][i % 4]
		Shapes.ball(s, 0.08, col, p + Vector3(0, 0.18, 0))
		Shapes.cyl(s, 0.015, 0.015, 0.18, Color(0.3, 0.55, 0.25), p + Vector3(0, 0.09, 0), 4)


func _spawn_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = TREE_SEED
	var placed: Array[Vector3] = []
	var id := 0
	var attempts := 0
	while id < TREE_COUNT and attempts < 5000:
		attempts += 1
		var p := Vector3(rng.randf_range(-GARDEN_HALF + 2, GARDEN_HALF - 2), 0, rng.randf_range(-GARDEN_HALF + 2, GARDEN_HALF - 2))
		if _blocked(p, placed):
			continue
		var roll := rng.randf()
		var kind := "small" if roll < 0.4 else ("medium" if roll < 0.8 else "big")
		var t := ChopTree.new()
		t.position = p
		add_child(t)
		t.setup(id, kind, rng)
		_tree_nodes[id] = t
		Game.register_tree(id, kind, p)
		placed.append(p)
		id += 1


func _blocked(p: Vector3, placed: Array[Vector3]) -> bool:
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
	for q in placed:
		if p.distance_to(q) < 3.2:
			return true
	return false


func _spawn_player() -> void:
	player = Player.new()
	player.spawn_point = SPAWN
	add_child(player)
	player.global_position = SPAWN
	player.rotation.y = PI  # face the garden (+Z)


# ------------------------------------------------------------------ events

func _on_tree_hit(tree_id: int, wood: float, _by: int) -> void:
	var t: ChopTree = _tree_nodes.get(tree_id)
	if t == null:
		return
	t.shake()
	Effects.chips(self, t.global_position + Vector3(0, 1.1, 0))
	_float_text("+" + Num.fmt(wood), t.global_position + Vector3(randf_range(-0.4, 0.4), 1.8, randf_range(-0.4, 0.4)))


func _on_tree_felled(tree_id: int, dir: Vector3) -> void:
	var t: ChopTree = _tree_nodes.get(tree_id)
	if t == null:
		return
	t.fell(dir)
	Effects.leaves(self, t.global_position + Vector3(0, t.height * 0.7, 0), t.leaf_color)
	get_tree().create_timer(1.0).timeout.connect(func() -> void:
		Effects.dust(self, t.global_position + dir * t.height * 0.6))
	Music.sfx_at("fell", t.global_position + Vector3(0, 1, 0), self, -3.0)
	# a falling tree hurts whoever stands under it
	if Net.is_authority():
		var to_player := player.global_position - t.global_position
		to_player.y = 0
		var along := to_player.dot(dir)
		var side := (to_player - dir * along).length()
		if along > 0.8 and along < t.height and side < 1.1:
			Game.request_damage(Net.local_id(), 35.0)
			hud.flash_damage()


func _on_item_bought(item_id: String, _peer: int) -> void:
	Music.sfx("coin", -6.0)
	_sync_visual_counts()


func _on_goal_reached() -> void:
	Music.sfx("quest", -2.0)
	_update_gate()


func _sync_visual_counts() -> void:
	while _robot_nodes.size() < Game.robots.size():
		var r := RobotWorker.new()
		r.index = _robot_nodes.size()
		add_child(r)
		r.position = Game.robots[r.index]["pos"]
		_robot_nodes.append(r)
		Music.sfx_at("pop", r.position, self)
	var plants: int = Game.owned.get("potted_plant", 0)
	while _plant_nodes.size() < plants:
		var i := _plant_nodes.size()
		var p := PottedPlant.new()
		p.position = Vector3(-10.5 + (i % 6) * 1.2, 0, -14.2 + (i / 6) * 1.2)
		add_child(p)
		_plant_nodes.append(p)
	while _machine_nodes.size() < Game.machines.size():
		var i := _machine_nodes.size()
		var type: String = Game.machines[i]["type"]
		var slot := 0
		for k in i:
			if Game.machines[k]["type"] == type:
				slot += 1
		var mn := MachineNode.new()
		mn.position = (YARD_BENCH if type == "bench" else YARD_SAWMILL)[mini(slot, 2 if type == "bench" else 1)]
		mn.rotation.y = -PI / 2
		add_child(mn)
		mn.build(i, type)
		_machine_nodes.append(mn)
	if Game.level("cart") > 0 and _cart == null:
		_cart = _build_cart()
	_update_gate()


func _build_cart() -> Node3D:
	var c := Node3D.new()
	c.position = CART_POS
	c.rotation.y = 0.4
	add_child(c)
	Shapes.use("planks")
	Shapes.box(c, Vector3(1.6, 0.6, 1.0), Color(0.7, 0.48, 0.28), Vector3(0, 0.75, 0))
	Shapes.box(c, Vector3(0.08, 0.08, 1.4), Color(0.5, 0.34, 0.2), Vector3(-1.1, 0.6, 0), Vector3(0, 0, 0.3))
	for k in 3:
		Shapes.box(c, Vector3(1.2, 0.08, 0.25), Color(0.93, 0.78, 0.55), Vector3(0, 1.1 + k * 0.09, -0.2 + k * 0.15))
	Shapes.use("")
	for z in [-0.55, 0.55]:
		var wheel := Shapes.cyl(c, 0.38, 0.38, 0.1, Color(0.35, 0.25, 0.15), Vector3(0.2, 0.38, z), 12)
		wheel.rotation.x = PI / 2
	Shapes.label(c, tr("ITEM_CART"), Vector3(0, 1.9, 0), 36).billboard = BaseMaterial3D.BILLBOARD_ENABLED
	c.scale = Vector3.ONE * 0.01
	create_tween().tween_property(c, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	return c


func _update_gate() -> void:
	var open := Game.goal_met()
	_gate.hint_key = "HINT_GATE" if open else "HINT_GATE_LOCKED"
	if _gate_door:
		_gate_door.visible = not open


func _float_text(text: String, pos: Vector3) -> void:
	var l := Shapes.label(self, text, pos, 56, Color(1, 0.92, 0.45))
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	var tw := create_tween().set_parallel()
	tw.tween_property(l, "position:y", pos.y + 1.4, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)


# ------------------------------------------------------------------ oxygen look & feel

func _process(delta: float) -> void:
	var q := clampf(Game.oxygen / 100.0, 0.0, 1.0)
	var grey := Color(0.55, 0.55, 0.52)
	_sky.sky_top_color = grey.lerp(Color(0.35, 0.6, 0.95), q)
	_sky.sky_horizon_color = Color(0.6, 0.58, 0.52).lerp(Color(0.95, 0.82, 0.62), q)
	_env.fog_light_color = Color(0.55, 0.53, 0.48).lerp(Color(0.9, 0.85, 0.75), q)
	_env.fog_density = lerpf(0.09, 0.004, smoothstep(0.0, 0.7, q))
	_env.adjustment_saturation = lerpf(0.25, 1.15, q)
	_sun.light_energy = lerpf(0.45, 1.25, q)
	_sun.light_color = Color(0.85, 0.82, 0.75).lerp(Color(1.0, 0.88, 0.7), q)
	Music.set_air_quality((Game.oxygen - 10.0) / 60.0)
	_env.fog_light_color = _env.fog_light_color.lerp(Color(0.62, 0.6, 0.42), clampf((40.0 - Game.oxygen) / 40.0, 0.0, 1.0) * 0.6)
	var health := smoothstep(0.1, 0.6, q)
	_ground_mat.set_shader_parameter("health", health)
	_grass_mat.set_shader_parameter("health", health)
	_clouds.rotation.y += delta * 0.004
	if Game.oxygen < 30.0 and not Game.local_player().get("downed", false):
		_breath_timer -= delta
		if _breath_timer <= 0.0:
			_breath_timer = 4.5
			Music.sfx("breath", lerpf(-8.0, -20.0, Game.oxygen / 30.0))


func _exit_tree() -> void:
	Game.stop()
	Engine.time_scale = 1.0


func _autoshot() -> void:
	if GameLaunch.open_shop:
		await get_tree().create_timer(0.5).timeout
		hud.open_market()
	elif GameLaunch.open_house:
		await get_tree().create_timer(0.5).timeout
		hud.open_house()
	await get_tree().create_timer(2.5).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png(GameLaunch.autoshot)
	get_tree().quit()
