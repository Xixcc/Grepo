class_name LevelBase
extends Node3D
## Shared code of every chapter area: sky, light and fog that follow the oxygen, the ground,
## grass and hills, background forest, the rocket on the horizon, the player and HUD, and the
## bridge between Game (simulation) and the 3D nodes (trees, robots, machines, plants).
## A chapter script extends this and fills in build_level() and its layout values.

const HUD_SCENE := preload("res://src/ui/hud.gd")
const GROUND_SHADER := preload("res://assets/shaders/ground.gdshader")
const GRASS_SHADER := preload("res://assets/shaders/grass.gdshader")
const SKY_SHADER := preload("res://assets/shaders/sky.gdshader")
const GRASS_TEX := preload("res://assets/polyhaven/textures/grass_detail.png")

# ---- layout, set by the chapter in _init()
var chapter_number := 1
var area_half := 26.0
var spawn := Vector3(0, 0.2, 0)
var spawn_yaw := PI
var robot_home := Vector3.ZERO
var yard_bench: Array = []
var yard_sawmill: Array = []
var cart_pos := Vector3.ZERO
var plant_origin := Vector3.ZERO
var tree_styles := {}
var grass_color := Color(0.4, 0.6, 0.26)

var player: Player
var hud: Node
var _env: Environment
var _sky_mat: ShaderMaterial
var _sun: DirectionalLight3D
var _tree_nodes := {}
var _robot_nodes: Array = []
var _plant_nodes: Array = []
var _machine_nodes: Array = []
var _cart: Node3D
var _gate: Interactable
var _gate_door: Node3D
var _breath_timer := 0.0


func _ready() -> void:
	_build_environment()
	_build_terrain()
	Game.new_run(Game.slot)
	Game.chapter = chapter_number
	Game.robot_home = robot_home
	build_level()
	_build_grass()
	_build_background_forest()
	_build_rocket()
	if GameLaunch.continue_save:
		Game.apply_save(Platform.load_game(Game.slot))
		Game.chapter = chapter_number
	if GameLaunch.oxygen_override >= 0.0:
		Game.oxygen = GameLaunch.oxygen_override
	if GameLaunch.wood_override >= 0.0:
		Game.wood = GameLaunch.wood_override
	if GameLaunch.money_override >= 0.0:
		Game.money = GameLaunch.money_override
	for id in Game.trees:
		var td: Dictionary = Game.trees[id]
		if not _tree_nodes.has(id):
			continue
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
	after_start()
	Music.play("ambient")
	if GameLaunch.autoshot:
		_autoshot()


## Chapter builds its buildings, props and trees here (Game.new_run already happened).
func build_level() -> void:
	pass


func after_start() -> void:
	pass


## True where grass should not grow (buildings, paths, water).
func grass_blocked(_p: Vector3) -> bool:
	return false


## Extra per-frame look for the chapter (q = oxygen 0..1).
func chapter_process(_delta: float, _q: float) -> void:
	pass


# ------------------------------------------------------------------ environment

func _build_environment() -> void:
	var gfx := Settings.graphics
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = SKY_SHADER
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 1.0
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.tonemap_exposure = 1.05
	_env.ssao_enabled = gfx >= 1
	_env.ssao_radius = 1.4
	_env.ssao_intensity = 1.8
	_env.ssao_power = 1.4
	_env.ssil_enabled = gfx >= 2
	_env.ssil_intensity = 0.8
	_env.glow_enabled = true
	_env.glow_intensity = 0.35
	_env.glow_bloom = 0.04
	_env.glow_hdr_threshold = 1.1
	_env.fog_enabled = true
	_env.fog_light_color = Color(0.86, 0.84, 0.78)
	_env.fog_density = 0.0025
	_env.fog_aerial_perspective = 0.4
	_env.fog_sky_affect = 0.15
	_env.volumetric_fog_enabled = gfx >= 1
	_env.volumetric_fog_density = 0.008
	_env.volumetric_fog_albedo = Color(0.95, 0.9, 0.82)
	_env.volumetric_fog_anisotropy = 0.65
	_env.volumetric_fog_length = 80.0
	_env.volumetric_fog_sky_affect = 0.0
	_env.volumetric_fog_ambient_inject = 0.3
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.08
	_env.adjustment_contrast = 1.04
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.rotation = Vector3(deg_to_rad(-38), deg_to_rad(-140), 0)
	_sun.light_color = Color(1.0, 0.9, 0.74)
	_sun.light_energy = 1.6
	_sun.light_angular_distance = 0.8
	_sun.shadow_enabled = true
	_sun.shadow_bias = 0.04
	_sun.shadow_normal_bias = 1.2
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if gfx >= 1 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = 90.0 if gfx >= 2 else 60.0
	_sun.directional_shadow_blend_splits = gfx >= 2
	_sun.light_volumetric_fog_energy = 1.4
	add_child(_sun)
	var vp := get_viewport()
	if vp:
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][gfx]
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if gfx == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
		vp.use_debanding = true


## Flat play area with rolling hills rising beyond it (decor; the fence keeps players inside).
func _build_terrain() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 1234 + chapter_number
	noise.frequency = 0.012
	var size := 420.0
	var n := 140
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var height := func(x: float, z: float) -> float:
		var d := maxf(absf(x), absf(z)) - (area_half + 10.0)
		var rise := smoothstep(0.0, 40.0, d)
		return rise * (noise.get_noise_2d(x, z) * 9.0 + 7.0 + d * 0.08) - 0.02
	for i in n:
		for k in n:
			var x0 := -size / 2 + size * i / n
			var z0 := -size / 2 + size * k / n
			var x1 := -size / 2 + size * (i + 1) / n
			var z1 := -size / 2 + size * (k + 1) / n
			var a := Vector3(x0, height.call(x0, z0), z0)
			var b := Vector3(x1, height.call(x1, z0), z0)
			var c := Vector3(x1, height.call(x1, z1), z1)
			var d := Vector3(x0, height.call(x0, z1), z1)
			for p in [a, b, c, a, c, d]:
				st.add_vertex(p)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = GROUND_SHADER
	mat.set_shader_parameter("detail", GRASS_TEX)
	mat.set_shader_parameter("base_color", grass_color)
	mat.set_shader_parameter("alt_color", grass_color.darkened(0.18))
	mi.material_override = mat
	add_child(mi)
	Shapes.solid(self, Vector3(400, 1, 400), Vector3(0, -0.5, 0))


func _build_grass() -> void:
	# one blade = a curved tapered strip; UV.y = 1 at the tip (wind + colour)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 4
	var h := 0.26
	var rows: Array = []
	for i in segs + 1:
		var t := float(i) / segs
		var w := 0.032 * (1.0 - t * 0.92)
		var bend := t * t * 0.08
		rows.append([Vector3(-w, t * h, bend), Vector3(w, t * h, bend), t])
	for i in segs:
		var r0: Array = rows[i]
		var r1: Array = rows[i + 1]
		for v in [[r0[0], r0[2], 0.0], [r1[0], r1[2], 0.0], [r0[1], r0[2], 1.0], [r0[1], r0[2], 1.0], [r1[0], r1[2], 0.0], [r1[1], r1[2], 1.0]]:
			st.set_normal(Vector3(0, 0.7, -1).normalized())
			st.set_uv(Vector2(v[2], v[1]))
			st.add_vertex(v[0])
	var blade := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = GRASS_SHADER
	mat.set_shader_parameter("tip_color", grass_color.lightened(0.18))
	mat.set_shader_parameter("root_color", grass_color.darkened(0.45))
	var count: int = [35000, 80000, 140000][Settings.graphics]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + chapter_number
	var half := area_half + 12.0
	var xforms: Array[Transform3D] = []
	var tries := 0
	while xforms.size() < count and tries < count * 2:
		tries += 1
		# clumps: pick a centre, scatter a few blades around it
		var p := Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half))
		if grass_blocked(p):
			continue
		for k in 4:
			var q := p + Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1, rng.randf_range(0.55, 1.35), 1) * rng.randf_range(0.8, 1.15))
			b = Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.0, 0.25)) * b
			xforms.append(Transform3D(b, q))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = blade
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	# wild flowers: tiny cross-shaped heads on stems
	var fl := Node3D.new()
	add_child(fl)
	var cols := [Color(1, 0.85, 0.3), Color(1, 0.5, 0.6), Color(0.97, 0.97, 1), Color(0.7, 0.5, 1), Color(1, 0.6, 0.25)]
	for i in 90:
		var p := Vector3(rng.randf_range(-area_half + 1, area_half - 1), 0, rng.randf_range(-area_half + 1, area_half - 1))
		if grass_blocked(p):
			continue
		var col: Color = cols[i % cols.size()]
		var hgt := rng.randf_range(0.2, 0.38)
		Shapes.cyl(fl, 0.012, 0.015, hgt, Color(0.3, 0.55, 0.25), p + Vector3(0, hgt / 2, 0), 4)
		for k in 5:
			var a := k * TAU / 5
			Shapes.ball(fl, 0.035, col, p + Vector3(cos(a) * 0.045, hgt, sin(a) * 0.045), 0.5)
		Shapes.ball(fl, 0.03, Color(1, 0.8, 0.2), p + Vector3(0, hgt + 0.01, 0), 0.7)


func _build_background_forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242 + chapter_number
	var holder := Node3D.new()
	add_child(holder)
	var count: int = [60, 110, 150][Settings.graphics]
	var styles := tree_styles if not tree_styles.is_empty() else ChopTree.DEFAULT_STYLES
	for i in count:
		var a := rng.randf() * TAU
		var r := rng.randf_range(area_half + 14.0, area_half + 75.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		var d := maxf(absf(p.x), absf(p.z)) - (area_half + 10.0)
		if d < 2.0:
			continue
		var t := Node3D.new()
		t.position = p + Vector3(0, -0.3, 0)
		t.rotation.y = rng.randf() * TAU
		holder.add_child(t)
		TreeArt.build(t, TreeArt.random_style(rng, styles), rng.randf_range(6.0, 12.0), rng, 0.3)
	# rocks on the hills
	Shapes.use("stone")
	for i in 30:
		var a := rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(area_half + 6.0, area_half + 40.0)
		var rock := Shapes.ball(holder, rng.randf_range(0.6, 1.6), Color(0.6, 0.58, 0.54), p, 0.6)
		rock.rotation = Vector3(rng.randf(), rng.randf() * TAU, rng.randf())
	Shapes.use("")


## The rocket on the horizon: the long-term goal is always visible.
func _build_rocket() -> void:
	var rocket := Node3D.new()
	rocket.position = Vector3(70, 0, 150)
	add_child(rocket)
	Shapes.use("metal")
	Shapes.box(rocket, Vector3(14, 1, 14), Color(0.6, 0.6, 0.62), Vector3(0, 0.5, 0))
	for x in [-5.0, 5.0]:
		for z in [-5.0, 5.0]:
			Shapes.box(rocket, Vector3(0.6, 34, 0.6), Color(0.85, 0.45, 0.2), Vector3(x, 17, z))
	Shapes.cyl(rocket, 2.6, 2.6, 16, Color(0.92, 0.92, 0.95), Vector3(0, 9, 0), 16)
	Shapes.use("")
	Shapes.label(rocket, "?", Vector3(0, 24, 0), 600, Color(1, 1, 1, 0.8)).billboard = BaseMaterial3D.BILLBOARD_ENABLED


# ------------------------------------------------------------------ building helpers

## Spawns `count` choppable trees in the rect (centre, half sizes), avoiding blocked().
func spawn_trees(first_id: int, count: int, center: Vector3, half: Vector2, seed_value: int, kinds: Dictionary, min_gap := 3.2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var placed: Array[Vector3] = []
	for t in _tree_nodes.values():
		placed.append(t.position)
	var id := first_id
	var attempts := 0
	while id < first_id + count and attempts < 8000:
		attempts += 1
		var p := center + Vector3(rng.randf_range(-half.x, half.x), 0, rng.randf_range(-half.y, half.y))
		if tree_blocked(p):
			continue
		var close := false
		for q in placed:
			if p.distance_to(q) < min_gap:
				close = true
				break
		if close:
			continue
		var kind := TreeArt.random_style(rng, kinds)
		add_tree(id, kind, p, rng)
		placed.append(p)
		id += 1


func add_tree(id: int, kind: String, p: Vector3, rng: RandomNumberGenerator, field := -1) -> ChopTree:
	var t := ChopTree.new()
	t.position = p
	add_child(t)
	t.setup(id, kind, rng, tree_styles)
	_tree_nodes[id] = t
	Game.register_tree(id, kind, p, field)
	return t


## Chapter decides where trees can't stand.
func tree_blocked(_p: Vector3) -> bool:
	return false


func build_market(pos: Vector3, rot_y: float) -> Interactable:
	var c := Interactable.new()
	c.position = pos
	c.rotation.y = rot_y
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
	# price board with chalk lines
	Shapes.box(c, Vector3(2.2, 0.8, 0.08), Color(0.2, 0.27, 0.22), Vector3(0, 2.2, -0.55))
	Shapes.use("")
	for k in 3:
		Shapes.box(c, Vector3(1.4 - k * 0.3, 0.04, 0.01), Color(0.92, 0.92, 0.85), Vector3(-0.2, 2.4 - k * 0.18, -0.5))
	# striped cloth awning
	Shapes.use("cloth")
	for i in 6:
		var stripe := Color(0.92, 0.32, 0.28) if i % 2 == 0 else Color(0.98, 0.95, 0.9)
		Shapes.box(c, Vector3(0.6, 0.06, 1.9), stripe, Vector3(-1.5 + 0.6 * i, 2.85, 0.15), Vector3(0.22, 0, 0))
		Shapes.cyl(c, 0.3, 0.3, 0.06, stripe, Vector3(-1.5 + 0.6 * i, 2.62, 1.08), 12).rotation.x = PI / 2
	# crates with goods
	Shapes.use("planks")
	for k in 3:
		Shapes.box(c, Vector3(0.6, 0.5, 0.6), Color(0.72, 0.52, 0.3), Vector3(-2.2 - (k % 2) * 0.1, 0.25 + (k / 2) * 0.5, 0.4 - k * 0.35))
	Shapes.use("bark")
	Shapes.cyl(c, 0.15, 0.15, 0.6, Color(0.55, 0.36, 0.2), Vector3(-0.9, 1.25, 0.1), 10).rotation.z = PI / 2
	Shapes.cyl(c, 0.12, 0.12, 0.5, Color(0.6, 0.4, 0.22), Vector3(-0.8, 1.42, 0.1), 10).rotation.z = PI / 2
	Shapes.use("planks")
	for k in 4:
		Shapes.box(c, Vector3(0.9, 0.06, 0.22), Color(0.93, 0.78, 0.55), Vector3(0.7, 1.14 + k * 0.07, 0.1))
	Shapes.use("")
	Shapes.label(c, tr("SHOP_TITLE").to_upper(), Vector3(0, 3.4, 0), 72, Color(1, 0.95, 0.7)).billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	c.used.connect(func(_p: Node) -> void: hud.open_market())
	return c


## Invisible [E] target in front of a door that opens the upgrades (house) menu.
func add_house_door(pos: Vector3, rot_y := 0.0) -> Interactable:
	var door := Interactable.new()
	door.hint_key = "HINT_HOUSE"
	door.position = pos
	door.rotation.y = rot_y
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.6, 2.4, 0.6)
	cs.shape = shape
	cs.position.y = 1.2
	door.add_child(cs)
	add_child(door)
	door.used.connect(func(_p: Node) -> void: hud.open_house())
	return door


## A wooden fence along a straight line (posts + two rails + collision).
func build_fence(a: Vector3, b: Vector3, col := Color(0.86, 0.75, 0.55), skip_near := Vector3(INF, 0, INF), skip_r := 2.2) -> void:
	var f := Node3D.new()
	add_child(f)
	Shapes.use("planks")
	var length := a.distance_to(b)
	var n := maxi(1, int(length / 2.0))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		if p.distance_to(skip_near) < skip_r:
			continue
		Shapes.box(f, Vector3(0.16, 1.2, 0.16), col, p + Vector3(0, 0.6, 0))
		Shapes.box(f, Vector3(0.2, 0.06, 0.2), col.lightened(0.1), p + Vector3(0, 1.22, 0))
	var dir := (b - a).normalized()
	var rot := Vector3(0, atan2(-dir.z, dir.x), 0)
	var segments := [[a, b]]
	if skip_near.x != INF:
		var t := clampf((skip_near - a).dot(dir), 0.0, length)
		segments = [[a, a + dir * maxf(t - skip_r + 0.2, 0.0)], [a + dir * minf(t + skip_r - 0.2, length), b]]
	for seg in segments:
		var s0: Vector3 = seg[0]
		var s1: Vector3 = seg[1]
		var l := s0.distance_to(s1)
		if l < 0.2:
			continue
		var m := (s0 + s1) / 2
		for y in [0.45, 0.95]:
			Shapes.box(f, Vector3(l, 0.11, 0.05), col, m + Vector3(0, y, 0), rot)
		Shapes.solid(f, Vector3(l, 2.5, 0.4), m + Vector3(0, 1.25, 0), rot)
	Shapes.use("")


## Gate that finishes the chapter once the goal is met.
func build_gate(pos: Vector3, label_key: String, col := Color(0.86, 0.75, 0.55)) -> void:
	_gate = Interactable.new()
	_gate.position = pos
	_gate.hint_key = "HINT_GATE_LOCKED"
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(4, 2.5, 0.4)
	cs.shape = shape
	cs.position.y = 1.25
	_gate.add_child(cs)
	add_child(_gate)
	Shapes.use("planks")
	for x in [-2.0, 2.0]:
		Shapes.box(_gate, Vector3(0.3, 2.6, 0.3), col.darkened(0.2), Vector3(x, 1.3, 0))
	Shapes.box(_gate, Vector3(4.3, 0.3, 0.3), col.darkened(0.2), Vector3(0, 2.6, 0))
	Shapes.use("")
	Shapes.label(_gate, tr(label_key), Vector3(0, 3.1, 0.2), 48)
	_gate_door = Node3D.new()
	_gate.add_child(_gate_door)
	Shapes.use("planks")
	for i in 6:
		Shapes.box(_gate_door, Vector3(0.5, 1.6, 0.08), col, Vector3(-1.5 + i * 0.6, 0.9, 0))
	Shapes.use("")
	_gate.used.connect(func(_p: Node) -> void:
		if Game.goal_met():
			Game.request_finish_chapter())


func _spawn_player() -> void:
	player = Player.new()
	player.spawn_point = spawn
	add_child(player)
	player.global_position = spawn
	player.rotation.y = spawn_yaw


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


func _on_item_bought(_item_id: String, _peer: int) -> void:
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
	var plants: int = Game.level("potted_plant")
	while _plant_nodes.size() < plants:
		var i := _plant_nodes.size()
		var p := PottedPlant.new()
		p.position = plant_origin + Vector3((i % 6) * 1.2, 0, (i / 6) * 1.2)
		add_child(p)
		_plant_nodes.append(p)
	while _machine_nodes.size() < Game.machines.size():
		var i := _machine_nodes.size()
		var type: String = Game.machines[i]["type"]
		var slot := 0
		for k in i:
			if Game.machines[k]["type"] == type:
				slot += 1
		var spots: Array = yard_bench if type == "bench" else yard_sawmill
		var mn := MachineNode.new()
		mn.position = spots[mini(slot, spots.size() - 1)]
		mn.rotation.y = -PI / 2
		add_child(mn)
		mn.build(i, type)
		_machine_nodes.append(mn)
	if Game.level("cart") > 0 and _cart == null:
		_cart = _build_cart()
	sync_extra()
	_update_gate()


## Chapter-specific visuals that follow Game state (e.g. moss tanks).
func sync_extra() -> void:
	pass


func _build_cart() -> Node3D:
	var c := Node3D.new()
	c.position = cart_pos
	c.rotation.y = 0.4
	add_child(c)
	Shapes.use("planks")
	Shapes.box(c, Vector3(1.6, 0.6, 1.0), Color(0.7, 0.48, 0.28), Vector3(0, 0.75, 0))
	Shapes.box(c, Vector3(0.08, 0.08, 1.4), Color(0.5, 0.34, 0.2), Vector3(-1.1, 0.6, 0), Vector3(0, 0, 0.3))
	for k in 3:
		Shapes.box(c, Vector3(1.2, 0.08, 0.25), Color(0.93, 0.78, 0.55), Vector3(0, 1.1 + k * 0.09, -0.2 + k * 0.15))
	Shapes.use("")
	for z in [-0.55, 0.55]:
		var wheel := Shapes.cyl(c, 0.38, 0.38, 0.1, Color(0.35, 0.25, 0.15), Vector3(0.2, 0.38, z), 14)
		wheel.rotation.x = PI / 2
	Shapes.label(c, tr("ITEM_CART"), Vector3(0, 1.9, 0), 36).billboard = BaseMaterial3D.BILLBOARD_ENABLED
	c.scale = Vector3.ONE * 0.01
	create_tween().tween_property(c, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	return c


func _update_gate() -> void:
	if _gate == null:
		return
	var open := Game.goal_met()
	_gate.hint_key = "HINT_GATE" if open else "HINT_GATE_LOCKED"
	if _gate_door:
		_gate_door.visible = not open


func _float_text(text: String, pos: Vector3, col := Color(1, 0.92, 0.45)) -> void:
	var l := Shapes.label(self, text, pos, 56, col)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	var tw := create_tween().set_parallel()
	tw.tween_property(l, "position:y", pos.y + 1.4, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)


# ------------------------------------------------------------------ oxygen look & feel

func _process(delta: float) -> void:
	var q := clampf(Game.oxygen / 100.0, 0.0, 1.0)
	var bad := clampf((55.0 - Game.oxygen) / 45.0, 0.0, 1.0)  # 0 above 55%, 1 at 10%
	_sky_mat.set_shader_parameter("smog", smoothstep(0.0, 1.0, bad) * 0.85)
	_sky_mat.set_shader_parameter("cloud_cover", lerpf(0.7, 0.42, q))
	_sky_mat.set_shader_parameter("top_color", Color(0.5, 0.52, 0.5).lerp(Color(0.28, 0.52, 0.9), q))
	_env.fog_light_color = Color(0.86, 0.84, 0.78).lerp(Color(0.6, 0.57, 0.4), bad)
	_env.fog_density = lerpf(0.0025, 0.05, bad * bad)
	_env.volumetric_fog_density = lerpf(0.008, 0.07, bad)
	_env.volumetric_fog_albedo = Color(0.95, 0.9, 0.82).lerp(Color(0.75, 0.7, 0.45), bad)
	_env.adjustment_saturation = lerpf(1.08, 0.3, bad)
	_env.adjustment_contrast = lerpf(1.04, 0.9, bad)
	_sun.light_energy = lerpf(1.6, 0.55, bad)
	_sun.light_color = Color(1.0, 0.9, 0.74).lerp(Color(0.9, 0.82, 0.6), bad)
	_env.ambient_light_energy = lerpf(1.0, 0.7, bad)
	RenderingServer.global_shader_parameter_set("air_health", smoothstep(0.1, 0.6, q))
	Music.set_air_quality((Game.oxygen - 10.0) / 60.0)
	chapter_process(delta, q)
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
	if GameLaunch.shot_pos != Vector3.INF:
		player.global_position = GameLaunch.shot_pos
		player.rotation.y = GameLaunch.shot_yaw
	await get_tree().create_timer(3.0).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png(GameLaunch.autoshot)
	get_tree().quit()


## Scatters ready-made shrubs, ferns, mossy rocks and stumps over free grass.
func scatter_nature(count: int, seed_value: int, half: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var holder := Node3D.new()
	add_child(holder)
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 20:
		tries += 1
		var p := Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half))
		if tree_blocked(p) or grass_blocked(p):
			continue
		var close := false
		for t in _tree_nodes.values():
			if p.distance_to(t.position) < 1.6:
				close = true
				break
		if close:
			continue
		var name: String = Props.NATURE[rng.randi() % Props.NATURE.size()]
		Props.place(holder, name, p, rng.randf() * TAU, rng.randf_range(0.8, 1.3))
		placed += 1
