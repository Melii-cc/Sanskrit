class_name ItemPickup
extends Interactable
## Something to take along that is described by a file in res://items, such as a bandage.

@export var info: ItemInfo


func interact(player: Player) -> void:
	player.take_item(info)
	queue_free()
