class_name BookPickup
extends Interactable
## A book lying in the world. It can be read in the menu.

@export var title := "Old book"
@export_multiline var description := "Somebody's handwriting."
## One entry for each part. Long ones are spread over more pages by themselves.
@export_multiline var pages: Array[String] = ["The pages are empty."]


func interact(player: Player) -> void:
	var item := ItemInfo.create(title, description, ItemInfo.Kind.PAPER, "res://scenes/items/book.tscn")
	item.pages = pages
	player.take_item(item)
	queue_free()
