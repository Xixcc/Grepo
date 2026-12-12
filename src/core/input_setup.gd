extends Node
## Defines all input actions in code (keyboard + mouse + gamepad) so they can be
## remapped from settings later without editing project.godot.

const ACTIONS := {
	"move_forward": [KEY_W, JOY_AXIS_LEFT_Y, -1.0],
	"move_back": [KEY_S, JOY_AXIS_LEFT_Y, 1.0],
	"move_left": [KEY_A, JOY_AXIS_LEFT_X, -1.0],
	"move_right": [KEY_D, JOY_AXIS_LEFT_X, 1.0],
	"look_up": [null, JOY_AXIS_RIGHT_Y, -1.0],
	"look_down": [null, JOY_AXIS_RIGHT_Y, 1.0],
	"look_left": [null, JOY_AXIS_RIGHT_X, -1.0],
	"look_right": [null, JOY_AXIS_RIGHT_X, 1.0],
}

const BUTTONS := {
	"jump": [KEY_SPACE, JOY_BUTTON_A],
	"sprint": [KEY_SHIFT, JOY_BUTTON_LEFT_STICK],
	"interact": [KEY_E, JOY_BUTTON_X],
	"pause": [KEY_ESCAPE, JOY_BUTTON_START],
	"dev_speed": [KEY_F9, null],
}


func _ready() -> void:
	for action in ACTIONS:
		var spec: Array = ACTIONS[action]
		_ensure(action)
		if spec[0] != null:
			_add_key(action, spec[0])
		var ev := InputEventJoypadMotion.new()
		ev.axis = spec[1]
		ev.axis_value = spec[2]
		InputMap.action_add_event(action, ev)
	for action in BUTTONS:
		var spec: Array = BUTTONS[action]
		_ensure(action)
		if spec[0] != null:
			_add_key(action, spec[0])
		if spec[1] != null:
			var jb := InputEventJoypadButton.new()
			jb.button_index = spec[1]
			InputMap.action_add_event(action, jb)
	_ensure("chop")
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("chop", mb)
	var trig := InputEventJoypadMotion.new()
	trig.axis = JOY_AXIS_TRIGGER_RIGHT
	trig.axis_value = 1.0
	InputMap.action_add_event("chop", trig)


func _ensure(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)


func _add_key(action: String, keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	InputMap.action_add_event(action, ev)
