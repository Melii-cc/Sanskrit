class_name FireSource
extends Interactable
## Any fire the lantern can be lit from: torches, campfires, fireplaces.


func can_interact(player: Player) -> bool:
	return player.equipment.needs_fire()


func label(_player: Player) -> String:
	return "[E] Light lantern"


func interact(player: Player) -> void:
	player.equipment.light_lantern()
