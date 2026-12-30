@tool
class_name Undergrowth
extends Node3D
## Grass, bushes and small trees between and in front of the large ones. They are always spread the same
## way. Only the small trees in the garden are solid, everything else can be walked through.

@export var garden := Rect2(-24.0, -19.0, 47.0, 37.0)  ## X and Z of where the player can get.
@export var keep_free: Array[Rect2] = []  ## X and Z of buildings, holes and fires.
@export var border := 7.0  ## Metres around the garden that are overgrown as well.
@export var grass := 11000
@export var bushes := 60
@export var border_bushes := 190
@export var small_trees := 26
@export var border_trees := 130

const CHUNK := 9.0  ## Grass is drawn in squares of this size,
const GRASS_RANGE := 17.0  ## up to this far away.
const THING_GAP := 1.7  ## Metres that bushes and trees keep from anything else in the level.

var _dice := RandomNumberGenerator.new()
var _things: Array[Vector2] = []


func _ready() -> void:
	_dice.seed = 21
	for thing in get_parent().get_children():
		if thing is Node3D and thing != self and absf((thing as Node3D).position.y) < 1.5 \
				and (thing is PhysicsBody3D or thing.scene_file_path):
			_things.append(Vector2(thing.position.x, thing.position.z))
	_grow_grass()
	_plant(_bush_mesh(), bushes, border_bushes, 0.7, 1.35, 0.7, false)
	_plant(_tree_mesh(), small_trees, border_trees, 0.7, 1.3, 1.3, true)


func _is_free(at: Vector2, room: float, thing_gap := 0.0) -> bool:
	for rect in keep_free:
		if rect.grow(room).has_point(at):
			return false
	if thing_gap > 0.0:
		for thing in _things:
			if thing.distance_to(at) < thing_gap:
				return false
	return true


func _spot(area: Rect2) -> Vector2:
	return area.position + Vector2(_dice.randf(), _dice.randf()) * area.size


# --- Grass -------------------------------------------------------------------

func _grow_grass() -> void:
	var patches := FastNoiseLite.new()
	patches.seed = 4
	patches.frequency = 0.12
	var chunks := {}
	var area := garden.grow(border)
	for i in grass:
		var at := _spot(area)
		# Thick in some places, and nearly bare in others.
		var lush := patches.get_noise_2dv(at) * 1.6 + 0.55
		if _dice.randf() > lush or not _is_free(at, 0.12):
			continue
		var size := _dice.randf_range(0.6, 1.0) * lerpf(0.7, 1.45, clampf(lush, 0.0, 1.0))
		var turn := Basis(Vector3.UP, _dice.randf() * TAU).scaled(Vector3(1.0, size, 1.0))
		var chunk := Vector2i((at / CHUNK).floor())
		if chunk not in chunks:
			chunks[chunk] = []
		var middle := (Vector2(chunk) + Vector2.ONE * 0.5) * CHUNK
		chunks[chunk].append(Transform3D(turn, Vector3(at.x - middle.x, 0.0, at.y - middle.y)))
	var tuft := _tuft_mesh()
	for chunk: Vector2i in chunks:
		var part := _spread(tuft, chunks[chunk])
		part.position = Vector3((chunk.x + 0.5) * CHUNK, 0.0, (chunk.y + 0.5) * CHUNK)
		part.visibility_range_end = GRASS_RANGE + CHUNK * 0.7


func _tuft_mesh() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 11:
		var foot := Vector3(_dice.randfn(0.0, 0.13), -0.02, _dice.randfn(0.0, 0.13))
		var side := Vector3.RIGHT.rotated(Vector3.UP, _dice.randf() * TAU) * _dice.randf_range(0.014, 0.026)
		var tip := foot + Vector3(_dice.randfn(0.0, 0.09), _dice.randf_range(0.14, 0.36), _dice.randfn(0.0, 0.09))
		var color := Color(0.12, 0.17, 0.09).lerp(Color(0.25, 0.25, 0.13), _dice.randf())
		_add_leaf(tool, foot - side, foot + side, tip, color.darkened(0.5), color)
	return _finish(tool)


# --- Bushes and trees --------------------------------------------------------

func _bush_mesh() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for lump: Array in [[Vector3(0, 0.32, 0), 0.42], [Vector3(0.34, 0.25, 0.12), 0.32], [Vector3(-0.3, 0.22, 0.2), 0.3],
			[Vector3(-0.08, 0.27, -0.32), 0.33], [Vector3(0.05, 0.62, 0.02), 0.27]]:
		var middle: Vector3 = lump[0]
		var radius: float = lump[1]
		for i in int(radius * 230.0):
			var out := Vector3(_dice.randfn(), _dice.randfn() * 0.85 + 0.15, _dice.randfn()).normalized()
			var at := middle + out * radius * _dice.randf_range(0.55, 1.0)
			at.y = maxf(at.y, 0.01)
			var side := out.cross(Vector3(_dice.randfn(), _dice.randfn(), _dice.randfn())).normalized() * 0.065
			var color := Color(0.07, 0.115, 0.065).lerp(Color(0.15, 0.2, 0.09), _dice.randf() * clampf(at.y * 1.5, 0.15, 1.0))
			_add_leaf(tool, at - side, at + side, at + out * 0.09 + side.cross(out) * 1.5, color.darkened(0.35), color)
	return _finish(tool)


## Unlike the tall ones, these have branches right down to the ground.
func _tree_mesh() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bark := Color(0.13, 0.1, 0.075)
	for i in 5:
		var angle := i * TAU / 5.0
		_add_leaf(tool, Vector3(cos(angle), 0.0, sin(angle)) * 0.07, Vector3(cos(angle + 1.3), 0.0, sin(angle + 1.3)) * 0.07,
				Vector3(0.0, 1.9, 0.0), bark, bark)
	for level in 7:
		var y := 0.28 + level * 0.27
		var reach := lerpf(0.72, 0.16, level / 6.0)
		for i in 9:
			var angle := (i + _dice.randf() * 0.6 + level * 0.5) * TAU / 9.0
			var way := Vector3(cos(angle), 0.0, sin(angle))
			var side := Vector3(-way.z, 0.0, way.x) * reach * 0.36
			var color := Color(0.075, 0.12, 0.085).lerp(Color(0.12, 0.17, 0.1), _dice.randf())
			var out := reach * _dice.randf_range(0.8, 1.15)
			# Each branch hangs down like a tent: from the trunk out to its tip.
			_add_leaf(tool, way * out - side + Vector3.UP * (y - 0.16), way * out + side + Vector3.UP * (y - 0.16),
					Vector3.UP * (y + 0.3), color.darkened(0.3), color)
	return _finish(tool)


func _plant(mesh: Mesh, inside: int, outside: int, least: float, most: float, room: float, is_solid: bool) -> void:
	var spots: Array[Transform3D] = []
	var tries := 0
	while spots.size() < inside and tries < inside * 40:
		tries += 1
		var at := _spot(garden.grow(-0.8))
		if not _is_free(at, room, THING_GAP + (0.5 if is_solid else 0.0)):
			continue
		spots.append(_stand(at, least, most))
		_things.append(at)
		if is_solid:
			_make_solid(at)
	for i in outside:
		var at := _spot(garden.grow(border))
		if not garden.grow(0.4).has_point(at):
			spots.append(_stand(at, least, most * 1.25))
	var squares := {}
	for spot in spots:
		squares.get_or_add(Vector2i((Vector2(spot.origin.x, spot.origin.z) / CHUNK).floor()), []).append(spot)
	for square: Array in squares.values():
		_spread(mesh, square)


func _stand(at: Vector2, least: float, most: float) -> Transform3D:
	var size := _dice.randf_range(least, most)
	var turn := Basis(Vector3.UP, _dice.randf() * TAU) * Basis(Vector3.RIGHT, _dice.randfn(0.0, 0.05))
	return Transform3D(turn.scaled(Vector3.ONE * size), Vector3(at.x, 0.0, at.y))


func _make_solid(at: Vector2) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.2
	trunk.height = 2.0
	shape.shape = trunk
	body.add_child(shape)
	body.position = Vector3(at.x, 1.0, at.y)
	add_child(body)


# --- Meshes ------------------------------------------------------------------

## A triangle that is lit as if it was facing the sky, so that thin leaves don't flicker.
func _add_leaf(tool: SurfaceTool, a: Vector3, b: Vector3, tip: Vector3, low: Color, high: Color) -> void:
	for corner: Array in [[a, low], [b, low], [tip, high]]:
		tool.set_normal(Vector3((corner[0] as Vector3).x, 1.0, (corner[0] as Vector3).z).normalized())
		tool.set_color(corner[1])
		tool.add_vertex(corner[0])


func _finish(tool: SurfaceTool) -> Mesh:
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.roughness = 1.0
	look.metallic_specular = 0.1
	tool.set_material(look)
	return tool.commit()


func _spread(mesh: Mesh, spots: Array) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_transform(i, spots[i])
	var part := MultiMeshInstance3D.new()
	part.multimesh = many
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part
