@tool
class_name MaskPickup
extends ItemPickup
## A hockey mask that can be taken, mostly off the face of a mannequin. Whoever has none on wears it
## right away.


func _ready() -> void:
	wear_design(info.mask)


func wear_design(design: int) -> void:
	info = load("res://items/mask_%d.tres" % design)
	($Model as HockeyMask).design = design


func interact(player: Player) -> void:
	player.take_item(info)
	if not player.mask:
		player.change_mask(info)
	queue_free()
