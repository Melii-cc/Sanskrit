@tool
class_name Stairs
extends StaticBody3D
## Solid stairs. The origin is the middle of the bottom edge and they climb towards -Z.
## Feet move over a smooth ramp that touches the edge of every step.

@export var length := 4.0
@export var width := 1.0
@export var height := 3.4
@export var steps := 17
@export var material: Material


func _ready() -> void:
	add_to_group(&"stairs")
	var tread := length / steps
	var rise := height / steps
	for i in steps:
		var box := BoxMesh.new()
		box.size = Vector3(width, rise * (i + 1), tread)
		box.material = material
		var mesh := MeshInstance3D.new()
		mesh.mesh = box
		mesh.position = Vector3(0.0, rise * (i + 1) * 0.5, -tread * (i + 0.5))
		add_child(mesh)

	var points := PackedVector3Array()
	for x: float in [-width * 0.5, width * 0.5]:
		points.append_array([Vector3(x, 0.0, tread), Vector3(x, height, tread - length),
				Vector3(x, height, -length), Vector3(x, 0.0, -length)])
	var wedge := ConvexPolygonShape3D.new()
	wedge.points = points
	var collision := CollisionShape3D.new()
	collision.shape = wedge
	add_child(collision)


## The ground they cover, as X and Z in the world.
func area() -> Rect2:
	var a := to_global(Vector3(-width * 0.5, 0.0, 0.0))
	var b := to_global(Vector3(width * 0.5, 0.0, -length))
	return Rect2(Vector2(a.x, a.z), Vector2.ZERO).expand(Vector2(b.x, b.z))


## How high the stairs are at a point, in the world.
func height_at(point: Vector3) -> float:
	var along := clampf(-to_local(point).z / length, 0.0, 1.0)
	return global_position.y + along * height


## The ramp as triangles, [param margin] wider on each side.
func ramp_faces(margin: float) -> PackedVector3Array:
	var tread := length / steps
	var side := width * 0.5 + margin
	var a := Vector3(-side, 0.0, tread)
	var b := Vector3(side, 0.0, tread)
	var c := Vector3(side, height, tread - length)
	var d := Vector3(-side, height, tread - length)
	var e := Vector3(side, height, -length)
	var f := Vector3(-side, height, -length)
	return [a, d, c, a, c, b, d, f, e, d, e, c]
