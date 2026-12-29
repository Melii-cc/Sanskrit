@tool
class_name TextTrigger
extends Area3D
## An invisible box that shows yellow text at the bottom of the screen when the player walks in.
## The origin is the middle of its floor.

@export_multiline var pages: Array[String] = []
@export var size := Vector3(2, 2, 2):
	set(value):
		size = value
		if is_node_ready():
			_fit()
@export var only_once := true


func _ready() -> void:
	_fit()
	if not Engine.is_editor_hint():
		body_entered.connect(_show_text)


func _fit() -> void:
	var box := BoxShape3D.new()
	box.size = size
	$Collision.shape = box
	$Collision.position.y = size.y * 0.5


func _show_text(body: Node3D) -> void:
	if body is Player and not pages.is_empty():
		body.read_text(pages)
		if only_once:
			queue_free()
