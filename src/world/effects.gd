class_name Effects
## One-shot particle bursts: wood chips, falling leaves, dust.


static func _burst(parent: Node, pos: Vector3, amount: int, mesh: Mesh, color: Color, life: float,
		velocity: Vector2, spread: float, gravity: Vector3, scale_range: Vector2) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = amount
	p.lifetime = life
	p.mesh = mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	m.vertex_color_use_as_albedo = true
	p.material_override = m
	p.direction = Vector3.UP
	p.spread = spread
	p.initial_velocity_min = velocity.x
	p.initial_velocity_max = velocity.y
	p.gravity = gravity
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.scale_amount_min = scale_range.x
	p.scale_amount_max = scale_range.y
	p.color = color
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = ramp
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)


static func chips(parent: Node, pos: Vector3) -> void:
	var b := BoxMesh.new()
	b.size = Vector3(0.06, 0.025, 0.1)
	_burst(parent, pos, 10, b, Color(0.82, 0.62, 0.4), 0.7, Vector2(2.0, 3.5), 55.0, Vector3(0, -9.8, 0), Vector2(0.6, 1.3))


static func leaves(parent: Node, pos: Vector3, color: Color) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(0.14, 0.1)
	_burst(parent, pos, 28, q, color, 2.2, Vector2(1.0, 3.0), 120.0, Vector3(0.4, -1.2, 0.2), Vector2(0.7, 1.4))


static func dust(parent: Node, pos: Vector3) -> void:
	var s := SphereMesh.new()
	s.radius = 0.25
	s.height = 0.5
	s.radial_segments = 6
	s.rings = 3
	_burst(parent, pos, 14, s, Color(0.85, 0.8, 0.7, 0.6), 1.2, Vector2(0.6, 1.6), 80.0, Vector3(0, 0.3, 0), Vector2(0.8, 2.0))
