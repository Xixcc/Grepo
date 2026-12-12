class_name PlantPlot
extends Interactable
## Chapter 2: a planting spot in a park bed. With a seed, [E] plants a sapling; it grows for a
## while and becomes a protected tree that keeps producing oxygen (it can't be chopped).

var index := 0
var _mound: Node3D
var _sapling: Node3D
var _tree: Node3D
var _shown_state := -1
var _rng_seed := 0


func build(p_index: int) -> void:
	index = p_index
	_rng_seed = 5150 + p_index * 31
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.2, 0.6, 1.2)
	cs.shape = shape
	cs.position.y = 0.3
	add_child(cs)
	_mound = Node3D.new()
	add_child(_mound)
	Shapes.use("dirt")
	Shapes.ball(_mound, 0.55, Color(0.42, 0.3, 0.2), Vector3(0, 0.0, 0), 0.35)
	Shapes.use("stone")
	for k in 8:
		var a := k * TAU / 8
		Shapes.ball(_mound, 0.12, Color(0.7, 0.68, 0.62), Vector3(cos(a) * 0.62, 0.04, sin(a) * 0.62), 0.6)
	Shapes.use("")
	StaticBatcher.bake(_mound)
	Game.plot_changed.connect(func(i: int) -> void:
		if i == index:
			_refresh(true))
	_refresh(false)


func hint() -> String:
	if index >= Game.plots.size():
		return ""
	match int(Game.plots[index]["state"]):
		0:
			if Game.seeds < 1.0:
				return tr("HINT_PLANT_NO_SEED")
			return tr("HINT_PLANT") % int(Game.seeds)
		1:
			return tr("HINT_GROWING") % int(ceil(float(Game.plots[index]["t"])))
	return tr("HINT_GROWN")


func interact(_player: Node) -> void:
	if index < Game.plots.size() and int(Game.plots[index]["state"]) == 0 and Game.seeds >= 1.0:
		Game.request_plant(index)
		Music.sfx("pop", -4.0)


func _refresh(animate: bool) -> void:
	if index >= Game.plots.size():
		return
	var state := int(Game.plots[index]["state"])
	if state == _shown_state:
		return
	_shown_state = state
	if _sapling:
		_sapling.queue_free()
		_sapling = null
	if state == 1:
		_sapling = Node3D.new()
		add_child(_sapling)
		var rng := RandomNumberGenerator.new()
		rng.seed = _rng_seed
		TreeArt.build(_sapling, "broad", 1.4, rng, 0.5)
		_sapling.scale = Vector3.ONE * 0.3
	elif state == 2 and _tree == null:
		_tree = Node3D.new()
		add_child(_tree)
		var rng := RandomNumberGenerator.new()
		rng.seed = _rng_seed
		TreeArt.build(_tree, ["birch", "broad", "oak"][index % 3], rng.randf_range(4.5, 5.5), rng, 0.8)
		# protective stakes: this one stays
		Shapes.use("planks")
		for k in 3:
			var a := k * TAU / 3 + 0.4
			Shapes.box(_tree, Vector3(0.06, 1.3, 0.06), Color(0.75, 0.6, 0.4), Vector3(cos(a) * 0.45, 0.65, sin(a) * 0.45), Vector3(cos(a) * 0.15, 0, -sin(a) * 0.15))
		Shapes.use("")
		var cs := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = 0.35
		shape.height = 2.5
		cs.shape = shape
		cs.position.y = 1.25
		add_child(cs)
		if animate:
			_tree.scale = Vector3.ONE * 0.3
			create_tween().tween_property(_tree, "scale", Vector3.ONE, 1.2).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	if animate and state == 1:
		var tw := create_tween()
		_sapling.scale = Vector3.ONE * 0.05
		tw.tween_property(_sapling, "scale", Vector3.ONE * 0.3, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(_delta: float) -> void:
	if _sapling == null or index >= Game.plots.size():
		return
	var p: Dictionary = Game.plots[index]
	if int(p["state"]) != 1:
		return
	var total := maxf(Game.grow_seconds(), 1.0)
	var grown := clampf(1.0 - float(p["t"]) / total, 0.0, 1.0)
	var s := lerpf(0.3, 1.6, grown)
	_sapling.scale = _sapling.scale.lerp(Vector3.ONE * s, 0.05)
