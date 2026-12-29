class_name MagazinePickup
extends Interactable
## Spare rounds for the pistol. Can be picked up before the pistol is found.


func interact(player: Player) -> void:
	player.take_magazine()
	queue_free()
