class_name TreePod
extends Interactable
## A glass tree pod (park) or a big bio-dome (city): a sapling grows inside the glass, a saw arm
## swings in and cuts it, the tree tips over and shrinks away, logs roll out of the chute, and it
## starts again. Purely visual: the cycle itself (and the wood) lives in Game.pods.

var index := 0
var big := false
var level: LevelBase
var _tree: Node3D
var _arm: Node3D
var _disc: Node3D
var _label: Label3D
var _chute_end := Vector3.ZERO
var _lamp: MeshInstance3D
var _lamp_mat: StandardMaterial3D
var _tree_h := 2.6
var _fall_axis := Vector3.RIGHT
var _last_t := 0.0
var _label_timer := 0.0
var _burst_done := false

static var _glass_mat: StandardMaterial3D


func build(p_index: int, p_big: bool, p_level: LevelBase) -> void:
	index = p_index
	big = p_big
	level = p_level
	hint_key = "HINT_POD"
	var r := 2.3 if big else 1.1
	var h := 6.6 if big else 3.5
	_tree_h = 5.4 if big else 2.7
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = r + 0.4
	shape.height = h + 0.4
	cs.shape = shape
	cs.position.y = (h + 0.4) / 2
	add_child(cs)
	var st := Node3D.new()  # static parts, merged below
	add_child(st)
	var steel := Color(0.36, 0.4, 0.44)
	var sides := 16 if big else 12
	Shapes.use("metal")
	Shapes.cyl(st, r + 0.35, r + 0.5, 0.55, steel, Vector3(0, 0.27, 0), sides)
	Shapes.use("paint")
	# yellow/black hazard ring around the plinth
	Shapes.cyl(st, r + 0.36, r + 0.36, 0.1, Color(0.95, 0.75, 0.15), Vector3(0, 0.5, 0), sides)
	for k in sides:
		var a := (k + 0.5) * TAU / sides
		Shapes.box(st, Vector3(0.12, 0.11, 0.16), Color(0.12, 0.12, 0.13), Vector3(cos(a) * (r + 0.37), 0.5, sin(a) * (r + 0.37)), Vector3(0, -a, 0))
	Shapes.use("dirt")
	Shapes.cyl(st, r - 0.04, r - 0.04, 0.12, Color(0.36, 0.25, 0.16), Vector3(0, 0.6, 0), sides)
	Shapes.use("metal")
	# ribs holding the glass and the machine head on top
	var ribs := 6 if big else 4
	for k in ribs:
		var a := k * TAU / ribs
		Shapes.box(st, Vector3(0.12, h - 0.4, 0.12), steel.lightened(0.15), Vector3(cos(a) * (r + 0.04), 0.55 + (h - 0.4) / 2, sin(a) * (r + 0.04)), Vector3(0, -a, 0))
	Shapes.cyl(st, r + 0.25, r + 0.2, 0.35, steel, Vector3(0, h + 0.15, 0), sides)
	if big:
		Shapes.box(st, Vector3(1.4, 0.7, 1.0), Color(0.3, 0.55, 0.4), Vector3(0, h + 0.65, 0))
		Shapes.cyl(st, 0.22, 0.22, 1.2, steel, Vector3(0.9, h + 0.9, 0.5), 8)
	else:
		Shapes.box(st, Vector3(0.7, 0.35, 0.55), Color(0.3, 0.55, 0.4), Vector3(0, h + 0.45, 0))
	# output chute with a little crate catching the logs
	var cz := r + 0.3
	var chute_len := 1.6 if big else 1.0
	Shapes.box(st, Vector3(0.7 if big else 0.5, 0.08, chute_len), steel.darkened(0.2), Vector3(0, 0.62, cz + chute_len / 2 - 0.2), Vector3(0.25, 0, 0))
	for sx in [-1.0, 1.0]:
		Shapes.box(st, Vector3(0.05, 0.18, chute_len), Color(0.95, 0.75, 0.15), Vector3(sx * (0.35 if big else 0.25), 0.72, cz + chute_len / 2 - 0.2), Vector3(0.25, 0, 0))
	_chute_end = Vector3(0, 0.35, cz + chute_len - 0.1)
	Shapes.use("planks")
	var crate := 1.0 if big else 0.7
	Shapes.box(st, Vector3(crate, crate * 0.5, crate), Color(0.62, 0.45, 0.28), _chute_end + Vector3(0, crate * 0.25 - 0.35, crate * 0.4))
	Shapes.use("")
	# side control panel
	Shapes.box(st, Vector3(0.5, 0.9, 0.3), steel.darkened(0.1), Vector3(r + 0.55, 0.45, -0.4))
	Shapes.box(st, Vector3(0.36, 0.26, 0.04), Color(0.15, 0.35, 0.25), Vector3(r + 0.55, 0.72, -0.24))
	StaticBatcher.bake(st)
	# the glass (transparent: kept as its own mesh, no shadow)
	if _glass_mat == null:
		_glass_mat = StandardMaterial3D.new()
		_glass_mat.albedo_color = Color(0.78, 0.95, 1.0, 0.16)
		_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass_mat.roughness = 0.04
		_glass_mat.metallic_specular = 0.9
		_glass_mat.rim_enabled = true
		_glass_mat.rim = 0.35
	var gm := CylinderMesh.new()
	gm.top_radius = r
	gm.bottom_radius = r
	gm.height = h - 0.4
	gm.radial_segments = sides * 2
	gm.cap_top = false
	gm.cap_bottom = false
	var glass := MeshInstance3D.new()
	glass.mesh = gm
	glass.material_override = _glass_mat
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.position.y = 0.55 + (h - 0.4) / 2
	add_child(glass)
	if big:
		var dome := SphereMesh.new()
		dome.radius = r
		dome.height = r * 1.1
		dome.is_hemisphere = true
		dome.radial_segments = sides * 2
		dome.rings = 6
		var dmi := MeshInstance3D.new()
		dmi.mesh = dome
		dmi.material_override = _glass_mat
		dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dmi.position.y = h + 0.3
		add_child(dmi)
	# status lamp on the head
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.emission_enabled = true
	_lamp_mat.albedo_color = Color(0.3, 1.0, 0.4)
	_lamp_mat.emission = Color(0.3, 1.0, 0.4)
	_lamp_mat.emission_energy_multiplier = 1.5
	var lm := SphereMesh.new()
	lm.radius = 0.12 if not big else 0.18
	lm.height = lm.radius * 2
	lm.radial_segments = 8
	lm.rings = 4
	_lamp = MeshInstance3D.new()
	_lamp.mesh = lm
	_lamp.material_override = _lamp_mat
	_lamp.position = Vector3(0, h + (1.05 if big else 0.7), 0)
	add_child(_lamp)
	# the tree: built once, its growth and fall are scale / rotation animations
	_tree = Node3D.new()
	_tree.position.y = 0.62
	add_child(_tree)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7700 + index * 31 + (1000 if big else 0)
	var style: String = ["broad", "birch", "oak", "poplar"][index % 4] if big else ["broad", "birch", "poplar"][index % 3]
	TreeArt.build(_tree, style, _tree_h, rng, 0.7 if big else 0.55)
	_fall_axis = Vector3(1, 0, 0.3).normalized()
	# saw arm: pivots on a post at the side, swings in to the trunk
	_arm = Node3D.new()
	_arm.position = Vector3(-(r - 0.25), 0.62, -0.2)
	add_child(_arm)
	Shapes.use("metal")
	Shapes.box(_arm, Vector3(0.12, 0.7, 0.12), Color(0.95, 0.75, 0.15), Vector3(0, 0.35, 0))
	var reach := r - 0.35
	Shapes.box(_arm, Vector3(reach, 0.1, 0.1), Color(0.95, 0.75, 0.15), Vector3(reach / 2, 0.55, 0))
	_disc = Node3D.new()
	_disc.position = Vector3(reach, 0.45, 0)
	_arm.add_child(_disc)
	var blade := Shapes.cyl(_disc, 0.22 if not big else 0.36, 0.22 if not big else 0.36, 0.03, Color(0.85, 0.87, 0.9), Vector3.ZERO, 14)
	blade.rotation.x = 0.0
	Shapes.use("")
	_label = Shapes.label(self, "", Vector3(0, h + (1.6 if big else 1.15), 0), 30 if big else 24, Color(0.85, 1.0, 0.75))
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.visibility_range_end = 30.0
	scale = Vector3.ONE * 0.01
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	Game.pod_harvested.connect(_on_harvested)


func hint() -> String:
	if index >= Game.pods.size():
		return ""
	var type: String = Game.pods[index]["type"]
	return tr("HINT_POD") % [Num.fmt(Game.pod_yield(type)), int(round(Game.pod_cycle_seconds(type)))]


func interact(_player: Node) -> void:
	if level and level.hud:
		level.hud.open_farm()


func _process(delta: float) -> void:
	if index >= Game.pods.size():
		return
	var p: Dictionary = Game.pods[index]
	var d := Game.item_def(p["type"])
	var grow := float(d.get("grow_seconds", 20.0))
	var chop := float(d.get("chop_seconds", 2.0))
	var t := float(p["t"])
	if t < grow:
		# growing: from a sprout to full size, swaying a little
		var f := t / grow
		var s := lerpf(0.06, 1.0, 1.0 - pow(1.0 - f, 2.2))
		_tree.basis = Basis.IDENTITY.scaled(Vector3.ONE * s)
		_arm.rotation.y = lerpf(_arm.rotation.y, 0.0, minf(delta * 4.0, 1.0))
		_burst_done = false
		_lamp_mat.emission = Color(0.3, 1.0, 0.4)
	else:
		# cutting: the arm swings in (first 40%), then the tree tips over and shrinks away
		var c := clampf((t - grow) / chop, 0.0, 1.0)
		_arm.rotation.y = lerpf(0.0, -1.25, smoothstep(0.0, 0.35, c))
		_disc.rotate_y(delta * 30.0)
		var fall := smoothstep(0.38, 0.8, c)
		var shrink := 1.0 - smoothstep(0.7, 1.0, c)
		_tree.basis = Basis(_fall_axis, fall * 1.35).scaled(Vector3.ONE * maxf(shrink, 0.02))
		_lamp_mat.emission = Color(1.0, 0.6, 0.15)
		if c > 0.4 and not _burst_done:
			_burst_done = true
			if _near(30.0):
				Effects.leaves(level, global_position + Vector3(0, _tree_h * 0.6, 0), Color(0.35, 0.6, 0.25))
				Music.sfx_at("chop", global_position + Vector3(0, 1, 0), self, -14.0)
	_last_t = t
	_label_timer -= delta
	if _label_timer <= 0.0:
		_label_timer = 0.3
		var pct := int(clampf(t / grow, 0.0, 1.0) * 100.0)
		_label.text = "%s\n%s" % [tr("ITEM_" + String(p["type"]).to_upper()), tr("POD_GROWING") % pct if t < grow else tr("POD_CUTTING")]


func _near(dist: float) -> bool:
	return level != null and level.player != null and level.player.global_position.distance_to(global_position) < dist


## Logs roll down the chute into the crate.
func _on_harvested(i: int, gained: float) -> void:
	if i != index or not _near(40.0):
		return
	for k in 2:
		var lg := Node3D.new()
		add_child(lg)
		Shapes.use("bark")
		var l := Shapes.cyl(lg, 0.1 if not big else 0.16, 0.1 if not big else 0.16, 0.5 if not big else 0.8, Color(0.55, 0.36, 0.2), Vector3.ZERO, 8)
		l.rotation.z = PI / 2
		Shapes.use("")
		var start := Vector3(0, 0.9, _chute_end.z - 0.9)
		lg.position = start
		var tw := create_tween()
		tw.tween_interval(k * 0.25)
		tw.tween_property(lg, "position", _chute_end + Vector3(0, 0.1, 0.2), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_interval(0.8)
		tw.tween_property(lg, "scale", Vector3.ONE * 0.01, 0.3)
		tw.tween_callback(lg.queue_free)
	Music.sfx_at("pop", global_position + _chute_end, self, -12.0)
	level.float_text("+" + Num.fmt(gained), global_position + Vector3(0, 2.2 if not big else 4.0, 0))
