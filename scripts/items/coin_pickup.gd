class_name CoinPickup
extends Interactable
## A small pile of coins.

@export var amount := 3


func interact(player: Player) -> void:
	player.take_coins(amount)
	queue_free()
