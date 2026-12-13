class_name Zone
extends Node3D
## One chapter area of the open world (garden, park, ...). A zone builds its buildings, props
## and trees in its own local space; the world (LevelBase) places it and handles everything
## shared. Trees and plots are registered with the simulation in world coordinates.

var level: LevelBase
var number := 1
## Half size of the fenced area (x, z), in metres.
var half := Vector2(26, 26)
var tree_styles := {}
var _local_trees: Array[Vector3] = []
## Glass tree pods standing in this zone (see build_pod_yard / sync_pods).
var _pod_nodes: Array = []


## Build everything (the zone is already in the scene tree, so to_global works).
func build() -> void:
	pass


## After the run started (and a save was applied).
func after_start() -> void:
	pass


## Visuals that follow Game state (moss tanks, gates, ...). Called whenever Game changes.
func sync_visuals() -> void:
	pass


func zone_process(_delta: float, _q: float) -> void:
	pass


func on_chapter_started(_n: int) -> void:
	pass


## Local-space checks used for grass and trees.
func grass_blocked(_p: Vector3) -> bool:
	return false


func tree_blocked(_p: Vector3) -> bool:
	return false


## Signed distance (metres) of a world point outside this zone's fence; negative inside.
func outside(gp: Vector3) -> float:
	var p := gp - position
	return maxf(absf(p.x) - half.x, absf(p.z) - half.y)


# ------------------------------------------------------------------ building helpers

## Spawns `count` choppable trees in a local rect (centre, half sizes), avoiding tree_blocked().
func spawn_trees(first_id: int, count: int, center: Vector3, rect_half: Vector2, seed_value: int, kinds: Dictionary, min_gap := 3.2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var id := first_id
	var attempts := 0
	while id < first_id + count and attempts < 8000:
		attempts += 1
		var p := center + Vector3(rng.randf_range(-rect_half.x, rect_half.x), 0, rng.randf_range(-rect_half.y, rect_half.y))
		if tree_blocked(p):
			continue
		var close := false
		for q in _local_trees:
			if p.distance_to(q) < min_gap:
				close = true
				break
		if close:
			continue
		add_tree(id, TreeArt.random_style(rng, kinds), p, rng)
		id += 1


func add_tree(id: int, kind: String, p: Vector3, rng: RandomNumberGenerator, farm := -1) -> ChopTree:
	var t: ChopTree = ScrapPile.new() if kind == "scrap" else ChopTree.new()
	t.position = p
	add_child(t)
	t.setup(id, kind, rng, tree_styles)
	level.register_tree_node(id, t)
	Game.register_tree(id, kind, to_global(p), number, farm)
	_local_trees.append(p)
	return t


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
	Shapes.box(c, Vector3(2.2, 0.8, 0.08), Color(0.2, 0.27, 0.22), Vector3(0, 2.2, -0.55))
	Shapes.use("")
	for k in 3:
		Shapes.box(c, Vector3(1.4 - k * 0.3, 0.04, 0.01), Color(0.92, 0.92, 0.85), Vector3(-0.2, 2.4 - k * 0.18, -0.5))
	Shapes.use("cloth")
	for i in 6:
		var stripe := Color(0.92, 0.32, 0.28) if i % 2 == 0 else Color(0.98, 0.95, 0.9)
		Shapes.box(c, Vector3(0.6, 0.06, 1.9), stripe, Vector3(-1.5 + 0.6 * i, 2.85, 0.15), Vector3(0.22, 0, 0))
		Shapes.cyl(c, 0.3, 0.3, 0.06, stripe, Vector3(-1.5 + 0.6 * i, 2.62, 1.08), 12).rotation.x = PI / 2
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
	c.used.connect(func(_p: Node) -> void: level.hud.open_market())
	StaticBatcher.bake(c)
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
	door.used.connect(func(_p: Node) -> void: level.hud.open_house())
	return door


## A wooden fence along a straight local line (posts + two rails + collision).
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


## A park-style iron fence with an optional 4.6 m gap (posts + rails + collision).
func iron_fence(a: Vector3, b: Vector3, col: Color, gap := Vector3(INF, 0, INF)) -> void:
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


## Scatters ready-made shrubs, ferns, mossy rocks and stumps over free grass.
func scatter_nature(count: int, seed_value: int, rect_half: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var holder := Node3D.new()
	add_child(holder)
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 20:
		tries += 1
		var p := Vector3(rng.randf_range(-rect_half, rect_half), 0, rng.randf_range(-rect_half, rect_half))
		if tree_blocked(p) or grass_blocked(p):
			continue
		var close := false
		for q in _local_trees:
			if p.distance_to(q) < 1.6:
				close = true
				break
		if close:
			continue
		var name: String = Props.NATURE[rng.randi() % Props.NATURE.size()]
		Props.place(holder, name, p, rng.randf() * TAU, rng.randf_range(0.8, 1.3), 55.0)
		placed += 1


# ------------------------------------------------------------------ glass tree pods

## Concrete pads where the pods of this zone will stand, with a sign. Pods are bought at the market.
func build_pod_yard(spots: Array, big: bool, sign_key: String, sign_pos: Vector3) -> void:
	var holder := Node3D.new()
	add_child(holder)
	var r := 2.9 if big else 1.7
	Shapes.use("stone")
	var lo := Vector3(INF, 0, INF)
	var hi := Vector3(-INF, 0, -INF)
	for p in spots:
		lo = Vector3(minf(lo.x, p.x), 0, minf(lo.z, p.z))
		hi = Vector3(maxf(hi.x, p.x), 0, maxf(hi.z, p.z))
	var size := hi - lo + Vector3(r * 2 + 1.6, 0, r * 2 + 2.6)
	Shapes.box(holder, Vector3(size.x, 0.08, size.z), Color(0.62, 0.61, 0.58), (lo + hi) / 2 + Vector3(0, 0.04, 0.5))
	for p in spots:
		var pad := CylinderMesh.new()
		pad.top_radius = r
		pad.bottom_radius = r + 0.05
		pad.height = 0.12
		pad.radial_segments = 20
		Shapes.mesh(holder, pad, Color(0.5, 0.5, 0.5), p + Vector3(0, 0.08, 0))
	Shapes.use("paint")
	for p in spots:
		for k in 8:
			var a := k * TAU / 8
			Shapes.box(holder, Vector3(0.3, 0.02, 0.12), Color(0.95, 0.75, 0.15), p + Vector3(cos(a) * (r - 0.2), 0.15, sin(a) * (r - 0.2)), Vector3(0, -a, 0))
	Shapes.use("metal")
	Shapes.box(holder, Vector3(0.14, 2.6, 0.14), Color(0.3, 0.32, 0.35), sign_pos + Vector3(-1.4, 1.3, 0))
	Shapes.box(holder, Vector3(0.14, 2.6, 0.14), Color(0.3, 0.32, 0.35), sign_pos + Vector3(1.4, 1.3, 0))
	Shapes.use("paint")
	Shapes.box(holder, Vector3(3.2, 0.8, 0.1), Color(0.2, 0.4, 0.3), sign_pos + Vector3(0, 2.3, 0))
	Shapes.use("")
	Shapes.label(self, tr(sign_key), sign_pos + Vector3(0, 2.3, 0.08), 40, Color(0.85, 1.0, 0.75))
	Shapes.label(self, tr(sign_key), sign_pos + Vector3(0, 2.3, -0.08), 40, Color(0.85, 1.0, 0.75)).rotation.y = PI


## Adds a pod node for every pod of `type` the team owns (in purchase order, one per spot).
func sync_pods(type: String, spots: Array, big: bool) -> void:
	var idx: Array = Game.pod_indices(type)
	while _pod_nodes.size() < mini(idx.size(), spots.size()):
		var i := _pod_nodes.size()
		var pod := TreePod.new()
		pod.position = spots[i]
		add_child(pod)
		pod.build(int(idx[i]), big, level)
		_pod_nodes.append(pod)
