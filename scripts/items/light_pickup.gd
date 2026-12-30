class_name LightPickup
extends Interactable
## The lantern or the flashlight, lying in the world. Only one can be carried, so taking
## one leaves the other in its place.

const NAMES := {
	Equipment.Item.LANTERN: "lantern",
	Equipment.Item.FLASHLIGHT: "flashlight",
}
const SCENES := {
	Equipment.Item.LANTERN: "res://scenes/items/lantern.tscn",
	Equipment.Item.FLASHLIGHT: "res://scenes/items/flashlight.tscn",
}

@export var item := Equipment.Item.LANTERN


func label(player: Player) -> String:
	var carried := player.equipment.item
	if carried == Equipment.Item.NONE:
		return "[E] Take %s" % NAMES[item]
	return "[E] Swap %s for %s" % [NAMES[carried], NAMES[item]]


func interact(player: Player) -> void:
	var left_behind := player.take_light(item)
	if left_behind != Equipment.Item.NONE:
		var pickup: Node3D = load(SCENES[left_behind]).instantiate()
		pickup.name = RunSave.DROPPED
		get_parent().add_child(pickup)
		pickup.global_transform = global_transform
	queue_free()
