class_name ItemPickup
extends Interactable
## Something to take along that is described by a file in res://items, such as a bandage.

@export var info: ItemInfo


func interact(player: Player) -> void:
	player.take_item(info)
	if info.is_hat:
		player.change_hat()
	queue_free()
