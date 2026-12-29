class_name PistolPickup
extends Interactable


func interact(player: Player) -> void:
	player.take_pistol()
	queue_free()
