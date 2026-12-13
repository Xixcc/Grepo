class_name Player
extends CharacterBody3D
## First-person player: movement, look, axe swing, interaction.
## Sends chop / interact requests to Game; never changes the economy itself.

signal look_target_changed(text: String)
signal interacted(target: Node)

const WALK_SPEED := 4.6
const SPRINT_SPEED := 7.4
const JUMP_VELOCITY := 4.8
const GAMEPAD_LOOK := 2.6
const REACH := 3.2

var gravity: float = ProjectSetting_gravity()
var input_enabled := true
var spawn_point := Vector3.ZERO

var _camera: Camera3D
var _ray: RayCast3D
var _axe: Node3D
var _axe_rest := Transform3D()
var _swing_cd := 0.0
var _bob_t := 0.0
var _last_hint := ""
var _was_downed := false
var _time := 0.0
var _heads: Array = []
var _saw: Node3D
var _laser: Node3D


static func ProjectSetting_gravity() -> float:
	return float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))


func _ready() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.875
	add_child(cs)
	_camera = Camera3D.new()
	_camera.position.y = 1.6
	_camera.fov = Settings.fov
	_camera.current = true
	add_child(_camera)
	_ray = RayCast3D.new()
	_ray.target_position = Vector3(0, 0, -REACH)
	_ray.add_exception(self)
	_camera.add_child(_ray)
	_build_axe()
	Settings.changed.connect(func() -> void: _camera.fov = Settings.fov)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_axe() -> void:
	_axe = Node3D.new()
	_camera.add_child(_axe)
	_axe_rest = Transform3D(Basis.from_euler(Vector3(-0.15, -1.2, 0.3)).scaled(Vector3.ONE * 0.75), Vector3(0.4, -0.5, -0.6))
	_axe.transform = _axe_rest
	# handle: slightly tapered wood with a leather grip
	Shapes.use("planks")
	Shapes.cyl(_axe, 0.022, 0.028, 0.66, Color(0.6, 0.4, 0.22), Vector3(0, 0.12, 0), 10)
	Shapes.use("cloth")
	Shapes.cyl(_axe, 0.032, 0.032, 0.16, Color(0.3, 0.2, 0.14), Vector3(0, -0.1, 0), 10)
	Shapes.use("")
	_heads = []
	var looks := [[Color(0.5, 0.5, 0.47), "stone", 0.9], [Color(0.62, 0.64, 0.68), "metal", 1.0], [Color(0.42, 0.48, 0.58), "metal", 1.1]]
	for l in looks:
		var head := Node3D.new()
		head.position = Vector3(0, 0.39, 0)
		_axe.add_child(head)
		Shapes.use(l[1])
		Shapes.box(head, Vector3(0.075, 0.1, 0.09), l[0].darkened(0.15), Vector3(0, 0, 0.0))
		var blade := MeshInstance3D.new()
		blade.mesh = _blade_mesh(float(l[2]))
		blade.material_override = Shapes.mat(l[0], l[1])
		blade.position = Vector3(0, 0, -0.14)
		head.add_child(blade)
		# polished edge
		Shapes.use("metal")
		Shapes.box(head, Vector3(0.012, 0.2 * float(l[2]), 0.02), l[0].lightened(0.45), Vector3(0, 0, -0.235 * float(l[2]) + 0.0))
		Shapes.use("")
		_heads.append(head)
	# chainsaw (chapter 2 tool)
	_saw = Node3D.new()
	_saw.position = Vector3(0, 0.2, 0)
	_axe.add_child(_saw)
	Shapes.use("paint")
	Shapes.box(_saw, Vector3(0.14, 0.16, 0.26), Color(0.95, 0.5, 0.12), Vector3(0, 0.0, 0.05))
	Shapes.box(_saw, Vector3(0.05, 0.05, 0.16), Color(0.15, 0.15, 0.15), Vector3(0, 0.11, 0.08))
	Shapes.use("metal")
	Shapes.box(_saw, Vector3(0.02, 0.07, 0.48), Color(0.75, 0.77, 0.8), Vector3(0, -0.01, -0.3))
	Shapes.box(_saw, Vector3(0.026, 0.09, 0.46), Color(0.25, 0.25, 0.27), Vector3(0, -0.01, -0.3))
	Shapes.use("")
	# laser cutter (chapter 3 tool): white body, glowing cyan beam
	_laser = Node3D.new()
	_laser.position = Vector3(0, 0.2, 0)
	_axe.add_child(_laser)
	Shapes.use("paint")
	Shapes.box(_laser, Vector3(0.13, 0.15, 0.3), Color(0.92, 0.93, 0.95), Vector3(0, 0.0, 0.05))
	Shapes.box(_laser, Vector3(0.15, 0.04, 0.2), Color(0.2, 0.55, 0.85), Vector3(0, 0.08, 0.05))
	Shapes.use("metal")
	Shapes.cyl(_laser, 0.03, 0.04, 0.2, Color(0.3, 0.32, 0.35), Vector3(0, 0, -0.18), 10).rotation.x = PI / 2
	Shapes.use("")
	var beam := Shapes.cyl(_laser, 0.012, 0.012, 0.45, Color(0.4, 0.95, 1.0), Vector3(0, 0, -0.5), 6)
	beam.rotation.x = PI / 2
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.5, 0.95, 1.0)
	bm.emission_enabled = true
	bm.emission = Color(0.3, 0.9, 1.0)
	bm.emission_energy_multiplier = 4.0
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam.material_override = bm
	for c in _axe.get_children():
		_no_shadow(c)
	_update_axe_look()


func _no_shadow(n: Node) -> void:
	if n is GeometryInstance3D:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_no_shadow(c)


## Axe blade: flares from the eye to a wide, thin cutting edge.
static func _blade_mesh(scale_f: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = []
	for x in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			pts.append(Vector3(x * 0.03, y * 0.045, 0.09) * scale_f)
			pts.append(Vector3(x * 0.004, y * 0.11, -0.09) * scale_f)
	# faces of the convex wedge
	var faces := [[0, 2, 6, 4], [1, 3, 7, 5], [0, 1, 5, 4], [2, 3, 7, 6], [0, 1, 3, 2], [4, 5, 7, 6]]
	for f in faces:
		var poly: Array[Vector3] = []
		for i in f:
			poly.append(pts[i])
		Shapes._poly(st, poly)
	return st.commit()


func _update_axe_look() -> void:
	var t: int = Game.tool_tier.get(Net.local_id(), 0)
	for i in _heads.size():
		_heads[i].visible = i == mini(t, 2) and t < 3
	_saw.visible = t == 3
	_laser.visible = t >= 4
	_axe.get_child(0).visible = t < 3
	_axe.get_child(1).visible = t < 3


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and GameLaunch.autoshot == "":
		var s := Settings.mouse_sensitivity * 0.01
		rotate_y(-event.relative.x * s)
		_camera.rotate_x(-event.relative.y * s)
		_camera.rotation.x = clampf(_camera.rotation.x, -1.45, 1.45)
	if event.is_action_pressed("interact"):
		_try_interact()
	if event.is_action_pressed("dev_speed"):
		Game.dev_toggle_speed()


func _physics_process(delta: float) -> void:
	var me := Game.local_player()
	var downed: bool = me.get("downed", false)
	if downed != _was_downed:
		_on_downed_changed(downed)
	if not is_on_floor():
		velocity.y -= gravity * delta
	var can_move := input_enabled and not downed
	var dir := Vector3.ZERO
	if can_move:
		var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		if look.length() > 0.0:
			rotate_y(-look.x * GAMEPAD_LOOK * delta)
			_camera.rotate_x(-look.y * GAMEPAD_LOOK * delta)
			_camera.rotation.x = clampf(_camera.rotation.x, -1.45, 1.45)
		var move := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		dir = (transform.basis * Vector3(move.x, 0, move.y))
		if Input.is_action_just_pressed("jump") and is_on_floor():
			velocity.y = JUMP_VELOCITY
	var sprinting := can_move and Input.is_action_pressed("sprint") and Game.can_sprint()
	var speed := (SPRINT_SPEED if sprinting else WALK_SPEED) * Game.move_mult()
	velocity.x = move_toward(velocity.x, dir.x * speed, speed * delta * 10.0)
	velocity.z = move_toward(velocity.z, dir.z * speed, speed * delta * 10.0)
	move_and_slide()
	if global_position.y < -20.0:
		global_position = spawn_point
	# head bob + axe sway
	var horiz := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and horiz > 0.5:
		_bob_t += delta * horiz * 1.8
	_camera.position.y = 1.6 + sin(_bob_t) * 0.035 if not downed else lerpf(_camera.position.y, 0.4, delta * 3.0)
	# bad air: the view drifts and sways, and the field of view "breathes"
	_time += delta
	var bad := clampf((50.0 - Game.oxygen) / 45.0, 0.0, 1.0)
	if not downed:
		_camera.rotation.z = lerpf(_camera.rotation.z, sin(_time * 0.9) * 0.05 * bad, delta * 3.0)
		_camera.fov = Settings.fov + sin(_time * 1.6) * 3.0 * bad
	_swing_cd -= delta
	if can_move and Input.is_action_pressed("chop") and _swing_cd <= 0.0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_swing()
	_update_hint()


func _on_downed_changed(downed: bool) -> void:
	_was_downed = downed
	if downed:
		_camera.rotation.z = 0.5
	else:
		_camera.rotation.z = 0.0
		global_position = spawn_point
		velocity = Vector3.ZERO


func _swing() -> void:
	var t := Game.swing_time(Net.local_id())
	_swing_cd = t
	_update_axe_look()
	var tw := create_tween()
	var raised := Transform3D(Basis.from_euler(Vector3(-0.6, -0.2, 0.45)).scaled(Vector3.ONE * 0.75), Vector3(0.38, -0.3, -0.5))
	var struck := Transform3D(Basis.from_euler(Vector3(1.1, -0.1, 0.1)).scaled(Vector3.ONE * 0.75), Vector3(0.15, -0.55, -0.75))
	tw.tween_property(_axe, "transform", raised, t * 0.35).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_axe, "transform", struck, t * 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_apply_hit)
	tw.tween_property(_axe, "transform", _axe_rest, t * 0.4).set_trans(Tween.TRANS_SINE)


func _apply_hit() -> void:
	_ray.force_raycast_update()
	var col := _ray.get_collider()
	if col is ChopTree:
		Game.request_hit(col.tree_id, global_position)
		if col is ScrapPile:
			Music.sfx_at("chop", _ray.get_collision_point(), get_parent(), -9.0, randf_range(1.45, 1.6))
		else:
			Music.sfx_at("chop", _ray.get_collision_point(), get_parent(), -4.0, randf_range(0.92, 1.08))


func _try_interact() -> void:
	var col := _ray.get_collider()
	if col is Interactable:
		col.interact(self)
		interacted.emit(col)


func _update_hint() -> void:
	var col := _ray.get_collider()
	var text := ""
	if col is ScrapPile:
		text = tr("SCRAP_INFO") % [col.display_name(), Num.fmt(Game.metal_per_hit(Net.local_id()))] + "\n" + tr("HINT_CHOP")
	elif col is ChopTree:
		var per_hit := Game.wood_per_hit(Net.local_id(), col.kind)
		text = tr("TREE_INFO") % [col.display_name(), Num.fmt(per_hit)] + "\n" + tr("HINT_CHOP")
	elif col is Interactable:
		text = col.hint()
	if text != _last_hint:
		_last_hint = text
		look_target_changed.emit(text)


func set_input_enabled(on: bool) -> void:
	input_enabled = on
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE
