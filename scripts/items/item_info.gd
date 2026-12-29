class_name ItemInfo
extends Resource
## Something the player carries, as the menu shows it.

enum Kind { HEALING, KEY, PAPER, GEAR }  ## In the order of the menu.
enum Treatment { NONE, BANDAGE, SYRINGE }

const HEADINGS: Array[String] = ["Healing", "Keys", "Papers", "Equipment"]

@export var name := ""
@export_multiline var description := ""
@export var kind := Kind.PAPER
@export_file("*.tscn") var model := ""  ## What it looks like in the menu.
@export var treatment := Treatment.NONE
@export var is_hat := false  ## Can be put on.

var pages: Array[String] = []  ## For books.
var picture: Texture2D  ## For maps.
var design: LockDesign  ## For keys.


static func create(item_name: String, text: String, item_kind: Kind, scene: String) -> ItemInfo:
	var item := ItemInfo.new()
	item.name = item_name
	item.description = text
	item.kind = item_kind
	item.model = scene
	return item


## Everything about it, for a file. Items that are files themselves are only named.
func to_data() -> Dictionary:
	if resource_path:
		return {"file": resource_path}
	return {"name": name, "text": description, "kind": kind, "model": model, "pages": pages,
			"picture": picture.resource_path if picture else "", "design": design.resource_path if design else ""}


static func from_data(data: Dictionary) -> ItemInfo:
	if data.has("file"):
		return load(data.file)
	var item := create(data.name, data.text, data.kind, data.model)
	item.pages.assign(data.pages)
	if data.picture:
		item.picture = load(data.picture)
	if data.design:
		item.design = load(data.design)
	return item


func is_book() -> bool:
	return not pages.is_empty()


func is_map() -> bool:
	return picture != null


## How much better the player gets, in levels of health.
func strength() -> int:
	return [0, 1, 2][treatment]


func make_model() -> Node3D:
	var node: Node3D = load(model).instantiate()
	if node is KeyPickup:
		node.design = design
	elif node is MapPickup:
		node.picture = picture
	return node
