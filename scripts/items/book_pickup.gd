class_name BookPickup
extends Interactable
## A book lying in the world. It can't be read yet.

@export var title := "Old book"


func interact(player: Player) -> void:
	player.take_book(title)
	queue_free()
