class_name Interactable
extends StaticBody3D
## Something the player can look at and use with the interact key.


func can_interact(_player: Player) -> bool:
	return true


## Text for the bottom right corner. When empty, the hand icon is shown instead.
func label(_player: Player) -> String:
	return ""


func interact(_player: Player) -> void:
	pass
