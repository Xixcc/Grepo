class_name Interactable
extends StaticBody3D
## Something the player can look at and press [E] on (shop counter, gate, ...).

signal used(player: Node)

var hint_key := ""
var enabled := true


func hint() -> String:
	return tr(hint_key)


func interact(player: Node) -> void:
	if enabled:
		used.emit(player)
