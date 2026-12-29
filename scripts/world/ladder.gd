@tool
class_name Ladder
extends StaticBody3D
## A climbable ladder. The origin is the centre of its base, the climber is on the +Z side,
## and it lets the player off at the top on the -Z side.

const RUNG_SPACING := 0.3
const WIDTH := 0.5
const RAIL_ABOVE_TOP := 0.9
const STEP_OFF := 1.05  ## Climbing stops this far below the top, with the hands on the last rung.

## Height of the floor the ladder leads up to.
@export_range(1.0, 20.0, 0.1) var height := 3.0:
	set(value):
		height = value
		if is_node_ready():
			_build()

## Whether the enemy uses it. Wherever only such ladders lead, the player is safe from him.
@export var for_enemy := true

@export var material: Material


func _ready() -> void:
	add_to_group(&"ladders")
	_build()


## Feet position for climbing at [param y] above the base.
func climb_point(y: float) -> Vector3:
	return to_global(Vector3(0.0, y, 0.42))


## The highest the feet get before stepping off at the top.
func highest_step() -> float:
	return maxf(height - STEP_OFF, 0.3)


func top_exit() -> Vector3:
	return to_global(Vector3(0.0, height + 0.02, -0.6))


## Where the enemy gets on and off, on the floors below and above.
func bottom_point() -> Vector3:
	return to_global(Vector3(0.0, 0.0, 0.85))


func top_point() -> Vector3:
	return to_global(Vector3(0.0, height, -0.8))


func _build() -> void:
	for child in get_children():
		child.free()
	var rail := height + RAIL_ABOVE_TOP
	for side: float in [-0.5, 0.5]:
		_add_box(Vector3(0.05, rail, 0.05), Vector3(side * WIDTH, rail * 0.5, 0.0))
	var y := RUNG_SPACING
	while y <= height:
		_add_box(Vector3(WIDTH, 0.035, 0.035), Vector3(0.0, y, 0.0))
		y += RUNG_SPACING

	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(WIDTH + 0.05, rail, 0.06)
	collision.shape = box
	collision.position.y = rail * 0.5
	add_child(collision)


func _add_box(size: Vector3, at: Vector3) -> void:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	part.mesh = mesh
	part.position = at
	add_child(part)
