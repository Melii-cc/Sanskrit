@tool
class_name MapPickup
extends Interactable
## A map lying in the world. The M key shows it once it has been taken.

@export var title := "Map"
@export_multiline var description := "Folded many times."
@export var picture: Texture2D:
	set(value):
		picture = value
		if is_node_ready():
			_show_picture()


func _ready() -> void:
	_show_picture()


func interact(player: Player) -> void:
	var item := ItemInfo.create(title, description, ItemInfo.Kind.PAPER, "res://scenes/items/map.tscn")
	item.picture = picture
	player.take_item(item)
	queue_free()


func _show_picture() -> void:
	var paper := StandardMaterial3D.new()
	paper.albedo_texture = picture
	paper.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	for sheet: MeshInstance3D in [$Left, $Middle, $Right]:
		sheet.material_override = paper
