@tool
class_name KeyPickup
extends Interactable
## A key lying in the world. Its design decides which doors it opens.

@export var design: LockDesign:
	set(value):
		design = value
		if is_node_ready():
			_show_design()


func _ready() -> void:
	_show_design()


func interact(player: Player) -> void:
	player.add_key(design)
	queue_free()


func _show_design() -> void:
	if design:
		for quad: MeshInstance3D in [$Model/Front, $Model/Back]:
			quad.material_override = design.emblem_material()
