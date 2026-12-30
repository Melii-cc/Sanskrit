@tool
class_name Forest
extends Node3D
## A dense wood around the map. It is only there to be looked at: the wall that keeps the player in
## stands in front of it, and the fog ends it. High enough that nobody sees over it from a roof.

const SQUARE := 10.0  ## Metres.

@export var clearing := Rect2(-24.0, -19.0, 47.0, 37.0)  ## X and Z of what stays free.
@export var garden := Rect2(-30.0, -30.0, 60.0, 60.0)  ## Where there is ground already.
@export var depth := 17.0
@export var gap := 1.9  ## Metres between two trees.
@export var least_size := 1.75  ## Compared to a tree in the garden, which is 7 metres high.
@export var most_size := 2.7
@export var tree: PackedScene
@export var ground: Material


func _ready() -> void:
	var spots: Array[Transform3D] = []
	var dice := RandomNumberGenerator.new()
	dice.seed = 6
	var area := clearing.grow(depth)
	var x := area.position.x
	while x < area.end.x:
		var z := area.position.y
		while z < area.end.y:
			var at := Vector2(x, z) + Vector2(dice.randf_range(-0.7, 0.7), dice.randf_range(-0.7, 0.7))
			var size := dice.randf_range(least_size, most_size)
			if not clearing.grow(0.6).has_point(at):
				var turn := Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3(size * 0.8, size, size * 0.8))
				spots.append(Transform3D(turn, Vector3(at.x, 0.0, at.y)))
			z += gap
		x += gap
	var model := tree.instantiate()
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for square: Array in _squares(spots):
			_plant(part.mesh, part.transform, square)
	model.free()
	_spread_ground(area.grow(40.0))


## Four strips around the ground of the garden.
func _spread_ground(area: Rect2) -> void:
	for strip: Rect2 in [
			Rect2(area.position, Vector2(area.size.x, garden.position.y - area.position.y)),
			Rect2(area.position.x, garden.end.y, area.size.x, area.end.y - garden.end.y),
			Rect2(area.position.x, garden.position.y, garden.position.x - area.position.x, garden.size.y),
			Rect2(garden.end.x, garden.position.y, area.end.x - garden.end.x, garden.size.y)]:
		var plane := PlaneMesh.new()
		plane.size = strip.size
		plane.material = ground
		var piece := MeshInstance3D.new()
		piece.mesh = plane
		piece.position = Vector3(strip.get_center().x, 0.0, strip.get_center().y)
		add_child(piece)


## Sorts the trees into squares, so that those out of sight are not drawn.
func _squares(spots: Array[Transform3D]) -> Array:
	var squares := {}
	for spot in spots:
		squares.get_or_add(Vector2i((Vector2(spot.origin.x, spot.origin.z) / SQUARE).floor()), []).append(spot)
	return squares.values()


func _plant(mesh: Mesh, offset: Transform3D, spots: Array) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_transform(i, spots[i] * offset)
	var wood := MultiMeshInstance3D.new()
	wood.multimesh = many
	wood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wood)
