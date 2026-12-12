class_name PottedPlant
extends Node3D
## Oxygen device: a potted plant. Pops in with a little bounce when bought.


func _ready() -> void:
	Shapes.cyl(self, 0.32, 0.24, 0.45, Color(0.78, 0.42, 0.28), Vector3(0, 0.22, 0), 10)
	Shapes.cyl(self, 0.3, 0.3, 0.05, Color(0.3, 0.2, 0.12), Vector3(0, 0.43, 0), 10)
	for i in 5:
		var a := i * TAU / 5.0
		Shapes.ball(self, 0.18, Color(0.3, 0.72, 0.32).lightened(i * 0.03), Vector3(cos(a) * 0.15, 0.7 + (i % 2) * 0.12, sin(a) * 0.15), 1.3)
	Shapes.ball(self, 0.07, Color(1.0, 0.85, 0.3), Vector3(0, 0.95, 0))
	scale = Vector3.ONE * 0.01
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
