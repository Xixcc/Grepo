class_name LevelBase
extends Node3D
## The open world of Part 1: every chapter is a zone on the same map (garden, then the park
## behind its north gate, ...). This node builds the shared things (sky, light and fog that
## follow the oxygen, hills, grass, background forest, the rocket on the horizon, player, HUD),
## places the zones, and bridges Game (simulation) and the 3D nodes (trees, robots, machines).

const HUD_SCENE := preload("res://src/ui/hud.gd")
const GROUND_SHADER := preload("res://assets/shaders/ground.gdshader")
const GRASS_SHADER := preload("res://assets/shaders/grass.gdshader")
const SKY_SHADER := preload("res://assets/shaders/sky.gdshader")
const GRASS_TEX := preload("res://assets/polyhaven/textures/grass_detail.png")
const PARK_POS := Vector3(0, 0, 62)
const CITY_POS := Vector3(0, 0, 140)
const ROCKET_POS := Vector3(0, 0, 224)
## Robots cross between the zones through the gate corridors at these z values.
const ZONE_SPLITS := [27.0, 100.0, 180.0]
const GRASS_CELL := 16.0

var grass_color := Color(0.4, 0.6, 0.26)
var zones: Array[Zone] = []
var garden: GardenZone
var park: ParkZone
var city: CityZone
var rocket: RocketZone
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
var _breath_timer := 0.0
var _pos_timer := 1.0
var _bounds := Rect2()
var _corridor_list: Array = []


func _ready() -> void:
	var load_start := Time.get_ticks_msec()
	_build_environment()
	Game.new_run(Game.slot)
	Game.zone_splits = ZONE_SPLITS.duplicate()
	Game.robot_home = GardenZone.COUNTER_POS + Vector3(-2.0, 0, -2.0)
	garden = GardenZone.new()
	park = ParkZone.new()
	park.position = PARK_POS
	city = CityZone.new()
	city.position = CITY_POS
	rocket = RocketZone.new()
	rocket.position = ROCKET_POS
	for z in [garden, park, city, rocket]:
		z.level = self
		add_child(z)
		zones.append(z)
		z.build()
	_bounds = Rect2(-46, -38, 92, ROCKET_POS.z + RocketZone.HALF + 10.0 + 38.0)
	_build_corridor()
	_build_terrain()
	_build_grass()
	_build_background_forest()
	if GameLaunch.continue_save:
		Game.apply_save(Platform.load_game(Game.slot))
	elif GameLaunch.start_chapter > 1:
		Game.chapter = GameLaunch.start_chapter  # dev: start with the later gates open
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
	for z in zones:
		StaticBatcher.bake(z)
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
	Game.goal_reached.connect(func() -> void: Music.sfx("quest", -2.0))
	Game.chapter_started.connect(_on_chapter_started)
	Game.team_wiped.connect(func() -> void: hud.toast(tr("HUD_TEAM_WIPE") % int(Balance.get_value("oxygen.team_wipe_reset_to", 20))))
	Game.start()
	_sync_visual_counts()
	for z in zones:
		z.after_start()
	Music.play("ambient")
	if GameLaunch.bench:
		print("BENCH load_ms=%d" % (Time.get_ticks_msec() - load_start))
	if GameLaunch.autoshot:
		_autoshot()


func register_tree_node(id: int, t: ChopTree) -> void:
	_tree_nodes[id] = t


## Distance outside the nearest zone fence (negative = inside a zone).
func outside_zones(p: Vector3) -> float:
	var best := INF
	for z in zones:
		best = minf(best, z.outside(p))
	return best


func _zone_at(p: Vector3, margin := 0.3) -> Zone:
	for z in zones:
		if z.outside(p) < margin:
			return z
	return null


## The stone paths between two zones' gates: [south end z, north end z, zone it leads into].
## Built once (asked for every grass clump at load).
func _corridors() -> Array:
	if _corridor_list.is_empty():
		_corridor_list = [[GardenZone.GARDEN_HALF, PARK_POS.z - ParkZone.HALF, 2],
		[PARK_POS.z + ParkZone.HALF, CITY_POS.z - CityZone.HALF, 3],
		[CITY_POS.z + CityZone.HALF, ROCKET_POS.z - RocketZone.HALF, 4]]
	return _corridor_list


## Zone the corridor at p leads into (0 = not in a corridor).
func _corridor_zone(p: Vector3, w := 1.6) -> int:
	if absf(p.x) >= w:
		return 0
	for c in _corridors():
		if p.z > float(c[0]) - 1.0 and p.z < float(c[1]) + 1.0:
			return int(c[2])
	return 0


func _in_corridor(p: Vector3, w := 1.6) -> bool:
	return _corridor_zone(p, w) > 0


func _grass_ok(p: Vector3) -> bool:
	# same answer as: zone at p (0.3 m margin) -> its grass_blocked; corridor -> no;
	# else near a fence. Inlined because it runs for every one of ~150k grass clumps.
	var best := INF
	for z in zones:
		var zp := z.position
		var d := maxf(absf(p.x - zp.x) - z.half.x, absf(p.z - zp.z) - z.half.y)
		if d < 0.3:
			return not z.grass_blocked(p - zp)
		best = minf(best, d)
	if _in_corridor(p):
		return false
	return best < 12.0


## Short stone path between the garden gate and the park entrance.
func _build_corridor() -> void:
	var holder := Node3D.new()
	add_child(holder)
	Shapes.use("stone")
	for c in _corridors():
		var z := float(c[0]) - 0.5
		while z < float(c[1]) + 0.5:
			Shapes.box(holder, Vector3(1.6, 0.08, 0.9), Color(0.72, 0.7, 0.66), Vector3(0, 0.04, z))
			z += 1.0
	Shapes.use("")
	StaticBatcher.bake(holder)


func _on_chapter_started(n: int) -> void:
	Music.sfx("quest", -2.0)
	for z in zones:
		z.on_chapter_started(n)
	_sync_visual_counts()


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


## Flat play area with rolling hills rising beyond the fences (decor only).
func _build_terrain() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 1235
	noise.frequency = 0.012
	var size := 560.0
	var n := 160
	var center := Vector3(0, 0, 35)
	var verts := PackedVector3Array()
	verts.resize((n + 1) * (n + 1))
	for i in n + 1:
		for k in n + 1:
			var x := center.x - size / 2 + size * i / n
			var z := center.z - size / 2 + size * k / n
			var d := outside_zones(Vector3(x, 0, z)) - 10.0
			var rise := smoothstep(0.0, 40.0, d)
			var y := rise * (noise.get_noise_2d(x, z) * 9.0 + 7.0 + maxf(d, 0.0) * 0.08) - 0.02
			verts[i * (n + 1) + k] = Vector3(x, y, z)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in verts:
		st.add_vertex(v)
	for i in n:
		for k in n:
			var a := i * (n + 1) + k
			var b := (i + 1) * (n + 1) + k
			for idx in [a, b, b + 1, a, b + 1, a + 1]:
				st.add_index(idx)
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
	Shapes.solid(self, Vector3(800, 1, 800), Vector3(0, -0.5, 35))


## Grass blades in 16 m chunks: each chunk is culled on its own and fades out with distance,
## so the GPU only draws the grass around the player.
func _build_grass() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 3
	var h := 0.26
	var rows: Array = []
	for i in segs + 1:
		var t := float(i) / segs
		var w := 0.034 * (1.0 - t * 0.92)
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
	var gfx := Settings.graphics
	var density: float = [9.0, 15.0, 22.0][gfx]
	var view: float = [38.0, 52.0, 68.0][gfx]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var cells := {}
	var clumps := int(_bounds.get_area() * density / 4.0)
	for i in clumps:
		var p := Vector3(rng.randf_range(_bounds.position.x, _bounds.end.x), 0, rng.randf_range(_bounds.position.y, _bounds.end.y))
		if not _grass_ok(p):
			continue
		var key := Vector2i(floori(p.x / GRASS_CELL), floori(p.z / GRASS_CELL))
		if not cells.has(key):
			cells[key] = []
		var list: Array = cells[key]
		for k in 4:
			var q := p + Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1, rng.randf_range(0.55, 1.35), 1) * rng.randf_range(0.8, 1.15))
			b = Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.0, 0.25)) * b
			list.append(Transform3D(b, q))
	for key in cells:
		var list: Array = cells[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = blade
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = view
		mmi.visibility_range_end_margin = 4.0
		add_child(mmi)
	# wild flowers: tiny heads on stems, merged into a few meshes
	var fl := Node3D.new()
	add_child(fl)
	var cols := [Color(1, 0.85, 0.3), Color(1, 0.5, 0.6), Color(0.97, 0.97, 1), Color(0.7, 0.5, 1), Color(1, 0.6, 0.25)]
	var placed := 0
	var tries := 0
	while placed < 220 and tries < 3000:
		tries += 1
		var p := Vector3(rng.randf_range(_bounds.position.x, _bounds.end.x), 0, rng.randf_range(_bounds.position.y, _bounds.end.y))
		if outside_zones(p) > -1.0 or not _grass_ok(p):
			continue
		placed += 1
		var col: Color = cols[placed % cols.size()]
		var hgt := rng.randf_range(0.2, 0.38)
		Shapes.cyl(fl, 0.012, 0.015, hgt, Color(0.3, 0.55, 0.25), p + Vector3(0, hgt / 2, 0), 4)
		for k in 5:
			var a := k * TAU / 5
			Shapes.ball(fl, 0.035, col, p + Vector3(cos(a) * 0.045, hgt, sin(a) * 0.045), 0.5)
		Shapes.ball(fl, 0.03, Color(1, 0.8, 0.2), p + Vector3(0, hgt + 0.01, 0), 0.7)
	StaticBatcher.bake(fl, view)


func _build_background_forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var holder := Node3D.new()
	add_child(holder)
	var count: int = [80, 130, 180][Settings.graphics]
	var styles := {"broad": 0.35, "pine": 0.35, "oak": 0.15, "birch": 0.15}
	var outer := _bounds.grow(80.0)
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 30:
		tries += 1
		var p := Vector3(rng.randf_range(outer.position.x, outer.end.x), 0, rng.randf_range(outer.position.y, outer.end.y))
		var d := outside_zones(p)
		if d < 13.0 or d > 80.0:
			continue
		placed += 1
		var t := Node3D.new()
		t.position = p + Vector3(0, -0.3, 0)
		t.rotation.y = rng.randf() * TAU
		holder.add_child(t)
		TreeArt.build(t, TreeArt.random_style(rng, styles), rng.randf_range(6.0, 12.0), rng, 0.3)
	Shapes.use("stone")
	for i in 40:
		var p := Vector3(rng.randf_range(outer.position.x, outer.end.x), 0, rng.randf_range(outer.position.y, outer.end.y))
		var d := outside_zones(p)
		if d < 6.0 or d > 45.0:
			continue
		var rock := Shapes.ball(holder, rng.randf_range(0.6, 1.6), Color(0.6, 0.58, 0.54), p, 0.6)
		rock.rotation = Vector3(rng.randf(), rng.randf() * TAU, rng.randf())
	Shapes.use("")
	StaticBatcher.bake(holder)


func _spawn_player() -> void:
	player = Player.new()
	var spawn := GardenZone.SPAWN
	var yaw := PI
	var saved := Game.player_pos
	if saved != Vector3.INF:
		var z := _zone_at(saved, 0.0)
		var cz := _corridor_zone(saved, 2.0)
		if z != null and Game.zone_open(z.number) or cz > 0 and Game.zone_open(cz):
			spawn = saved + Vector3(0, 0.3, 0)
			yaw = Game.player_yaw
	player.spawn_point = spawn
	add_child(player)
	player.global_position = spawn
	player.rotation.y = yaw


# ------------------------------------------------------------------ events

func _on_tree_hit(tree_id: int, wood: float, _by: int) -> void:
	var t: ChopTree = _tree_nodes.get(tree_id)
	if t == null:
		return
	t.shake()
	if t is ScrapPile:
		Effects.dust(self, t.global_position + Vector3(0, 0.8, 0))
		_float_text("+" + Num.fmt(wood) + " " + tr("PRODUCT_METAL"), t.global_position + Vector3(randf_range(-0.4, 0.4), 1.6, randf_range(-0.4, 0.4)), Color(0.8, 0.88, 1.0))
		return
	Effects.chips(self, t.global_position + Vector3(0, 1.1, 0))
	_float_text("+" + Num.fmt(wood), t.global_position + Vector3(randf_range(-0.4, 0.4), 1.8, randf_range(-0.4, 0.4)))


func _on_tree_felled(tree_id: int, dir: Vector3) -> void:
	var t: ChopTree = _tree_nodes.get(tree_id)
	if t == null:
		return
	t.fell(dir)
	if t is ScrapPile:
		Effects.dust(self, t.global_position + Vector3(0, 0.4, 0))
		Music.sfx_at("pop", t.global_position + Vector3(0, 1, 0), self, -4.0)
		return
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
		p.position = GardenZone.PLANT_ORIGIN + Vector3((i % 6) * 1.2, 0, (i / 6) * 1.2)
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
		if type == "lumber_factory":
			mn.position = city.factory_spot()
			mn.rotation.y = PI
		elif type == "bio_refinery":
			mn.position = rocket.refinery_spot() + Vector3(0, 0, -3.0 + slot * 6.0)
			mn.rotation.y = PI
		else:
			var spots: Array = GardenZone.YARD_BENCH if type == "bench" else GardenZone.YARD_SAWMILL
			mn.position = spots[mini(slot, spots.size() - 1)]
			mn.rotation.y = -PI / 2
		add_child(mn)
		mn.build(i, type)
		_machine_nodes.append(mn)
	if Game.level("cart") > 0 and _cart == null:
		_cart = _build_cart()
	for z in zones:
		z.sync_visuals()


func _build_cart() -> Node3D:
	var c := Node3D.new()
	c.position = GardenZone.CART_POS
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


func float_text(text: String, pos: Vector3, col := Color(1, 0.92, 0.45)) -> void:
	_float_text(text, pos, col)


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
	for z in zones:
		z.zone_process(delta, q)
	_pos_timer -= delta
	if _pos_timer <= 0.0 and player:
		_pos_timer = 1.0
		Game.player_pos = player.global_position
		Game.player_yaw = player.rotation.y
	if Game.oxygen < 30.0 and not Game.local_player().get("downed", false):
		_breath_timer -= delta
		if _breath_timer <= 0.0:
			_breath_timer = 4.5
			Music.sfx("breath", lerpf(-8.0, -20.0, Game.oxygen / 30.0))


func _exit_tree() -> void:
	Game.stop()
	Engine.time_scale = 1.0


func _autoshot() -> void:
	if GameLaunch.dev_setup == "farm":
		Game.money = 50000.0
		for id in ["tree_farm", "farm_plot", "robot", "robot", "robot", "robot", "robot", "bench", "sawmill", "potted_plant", "potted_plant"]:
			Game.request_buy(id)
		Game.request_assign(1)
		Game.request_assign(1)
		Game.request_assign(1)
		Game.money = 1234.0
	if GameLaunch.dev_setup == "pods" or GameLaunch.dev_setup == "rocket":
		Game.money = 1.0e9
		Game.products["metal"] = 1.0e6
		Game.products["biofuel"] = 1.0e6
		var ids := ["tree_pod", "tree_pod", "tree_pod", "tree_pod", "tree_pod", "tree_pod", "tree_dome", "tree_dome", "tree_dome"]
		if GameLaunch.dev_setup == "rocket":
			ids = Game.ROCKET_PARTS + ["bio_refinery", "bio_refinery", "salvage_drone", "salvage_drone", "algae_reactor", "algae_reactor", "algae_reactor"]
		for id in ids:
			Game.request_buy(id)
		Game.money = 123456.0
	if GameLaunch.dev_ui == "rocket":
		await get_tree().create_timer(0.5).timeout
		hud.open_rocket()
	elif GameLaunch.dev_ui == "farm":
		await get_tree().create_timer(0.5).timeout
		hud.open_farm()
	elif GameLaunch.dev_ui == "zone":
		await get_tree().create_timer(0.5).timeout
		hud._show_zone_opened(Game.chapter)
	if GameLaunch.open_shop:
		await get_tree().create_timer(0.5).timeout
		hud.open_market()
		if GameLaunch.dev_ui != "":
			hud._shop._show_section(GameLaunch.dev_ui)
	elif GameLaunch.open_house:
		await get_tree().create_timer(0.5).timeout
		hud.open_house()
	if GameLaunch.shot_pos != Vector3.INF:
		player.global_position = GameLaunch.shot_pos
		player.rotation.y = GameLaunch.shot_yaw
	await get_tree().create_timer(3.0).timeout
	if GameLaunch.bench:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		var vrid := get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(vrid, true)
		await get_tree().create_timer(0.5).timeout
		var frames := 0
		var t0 := Time.get_ticks_usec()
		while Time.get_ticks_usec() - t0 < 4000000:
			await get_tree().process_frame
			frames += 1
		var secs := (Time.get_ticks_usec() - t0) / 1000000.0
		print("BENCH fps=%.1f draws=%d objects=%d prims=%d nodes=%d" % [frames / secs,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			get_tree().get_node_count()])
		var vp := get_viewport()
		print("BENCH pass visible_draws=%d shadow_draws=%d cpu_ms=%.2f gpu_ms=%.2f" % [
			vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			RenderingServer.viewport_get_measured_render_time_cpu(vrid) + RenderingServer.get_frame_setup_time_cpu(),
			RenderingServer.viewport_get_measured_render_time_gpu(vrid)])
	var img := get_viewport().get_texture().get_image()
	img.save_png(GameLaunch.autoshot)
	get_tree().quit()


