@tool
class_name MapSheet
extends MeshInstance3D
## One fold of the map: a tilted strip that shows its share of the picture.

@export var from := 0.0  ## Share of the picture's width where it starts,
@export var to := 0.33  ## and where it ends.
@export var size := Vector2(0.14, 0.26)
@export var rise := 0.02  ## How much higher the right edge is than the left one.


func _ready() -> void:
	var half := size * 0.5
	var low := -rise * 0.5
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners: Array[Vector3] = [Vector3(-half.x, low, -half.y), Vector3(half.x, -low, -half.y),
			Vector3(half.x, -low, half.y), Vector3(-half.x, low, half.y)]
	var uvs: Array[Vector2] = [Vector2(from, 0), Vector2(to, 0), Vector2(to, 1), Vector2(from, 1)]
	for back: bool in [false, true]:
		for i: int in ([0, 2, 1, 0, 3, 2] if back else [0, 1, 2, 0, 2, 3]):
			tool.set_uv(uvs[i] if not back else Vector2(0.01, 0.01))
			tool.add_vertex(corners[i])
	tool.generate_normals()
	mesh = tool.commit()
