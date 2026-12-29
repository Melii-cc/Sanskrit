@tool
class_name HockeyMask
extends MeshInstance3D
## An old hockey mask, bent around a face that looks along -Z. The origin is its middle.
## There are four of them, each with marks of its own shape and color: assets/textures/mask_1.png to mask_4.png.

const SIZE := Vector2(0.19, 0.25)
const DEPTH := 0.075  ## How far its middle sticks out.
const COLUMNS := 10
const ROWS := 12

@export_range(1, 4) var design := 1:
	set(value):
		design = value
		if is_node_ready():
			_paint()


func _ready() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	for back: bool in [false, true]:
		for y in ROWS:
			for x in COLUMNS:
				var corners := [Vector2i(x, y), Vector2i(x + 1, y), Vector2i(x + 1, y + 1), Vector2i(x, y + 1)]
				for i: int in ([0, 2, 1, 0, 3, 2] if back else [0, 1, 2, 0, 2, 3]):
					_add_point(tool, corners[i], back)
	tool.generate_normals()
	mesh = tool.commit()
	_paint()


## An egg shape, wider at the forehead than at the chin.
func _add_point(tool: SurfaceTool, at: Vector2i, back: bool) -> void:
	var share := Vector2(float(at.x) / COLUMNS, float(at.y) / ROWS)
	var up := 1.0 - share.y * 2.0
	var half := sqrt(maxf(1.0 - pow(absf(up), 2.6), 0.03)) * (1.0 + up * 0.1)
	var side := share.x * 2.0 - 1.0
	var bulge := (1.0 - side * side * 0.95) * (1.0 - up * up * 0.45)
	# The nose.
	bulge += 0.22 * exp(-side * side * 28.0) * exp(-pow(up + 0.12, 2.0) * 22.0)
	tool.set_uv(Vector2(share.x if not back else 0.5, share.y if not back else 0.02))
	# Seen from its front, the left side of the picture is on +X.
	tool.add_vertex(Vector3(-side * half * SIZE.x * 0.5, up * SIZE.y * 0.5, -bulge * DEPTH + (0.004 if back else 0.0)))


func _paint() -> void:
	var look := StandardMaterial3D.new()
	look.albedo_texture = load("res://assets/textures/mask_%d.png" % design)
	look.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	look.roughness = 0.7
	material_override = look
