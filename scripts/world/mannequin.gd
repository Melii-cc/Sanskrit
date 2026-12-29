@tool
class_name Mannequin
extends StaticBody3D
## A shop window doll with a hockey mask that can be taken off its face.

@export_range(1, 4) var design := 1:
	set(value):
		design = value
		if is_node_ready():
			_dress()


func _ready() -> void:
	_dress()


func _dress() -> void:
	var mask := get_node_or_null(^"Mask") as MaskPickup
	if mask:
		mask.wear_design(design)
