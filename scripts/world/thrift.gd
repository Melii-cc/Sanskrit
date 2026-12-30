class_name Thrift
extends Node
## Keeps the graphics card from drawing more than anyone can see. To be dropped into any level, once:
## - Walls hide what is behind them, so rooms that can't be seen are not drawn at all, nor their lamps
##   and shadows.
## - Furniture made of many small parts becomes one piece.
## Collision, sounds and the enemy's paths don't notice any of it.

## Everything out of these folders and files is joined. Nothing in there may move by itself.
const JOINED: Array[String] = ["res://scenes/world/furniture/", "res://scenes/world/bed.tscn", "res://scenes/world/shelf.tscn",
		"res://scenes/world/tree.tscn", "res://scenes/world/log.tscn", "res://scenes/world/stump.tscn",
		"res://scenes/world/mannequin", "res://scenes/world/locker.tscn", "res://scenes/world/ladder.tscn",
		"res://scenes/world/stairs.tscn"]
const DOOR_PARTS: Array[NodePath] = [^"Frame", ^"Panel/Handle"]  ## Each of these is one piece already.

var _joined := {}  ## What a piece was made of, to the mesh.


func _ready() -> void:
	# Lockers and the like build themselves first.
	await get_tree().process_frame
	if not is_inside_tree():
		return
	get_viewport().use_occlusion_culling = true
	for thing: Variant in get_parent().find_children("*", "Node3D", true, false):
		if not is_instance_valid(thing):
			continue  # It has just become part of something bigger.
		if thing is CSGShape3D and (thing as CSGShape3D).is_root_shape():
			_hide_behind(thing)
		elif thing is Door:
			for part in DOOR_PARTS:
				_join(thing.get_node(part))
		elif thing is CeilingLamp:
			for part in thing.get_children():
				_join(part)
		elif _is_joined(thing.scene_file_path):
			_join(thing)
			for part in thing.get_children():
				if part is Node3D and not part is MeshInstance3D and not part.scene_file_path:
					_join(part)


func _is_joined(file: String) -> bool:
	for start in JOINED:
		if file.begins_with(start):
			return true
	return false


# --- Walls -------------------------------------------------------------------

## Uses the walls of a building as they are, with all their doorways and windows.
func _hide_behind(shape: CSGShape3D) -> void:
	if not shape is CSGCombiner3D or not shape.use_collision:
		return
	var solid := shape.bake_collision_shape()
	if not solid:
		return
	var numbers := {}
	var corners := PackedVector3Array()
	var order := PackedInt32Array()
	for corner in solid.get_faces():
		if not numbers.has(corner):
			numbers[corner] = corners.size()
			corners.append(corner)
		order.append(numbers[corner])
	var walls := ArrayOccluder3D.new()
	walls.set_arrays(corners, order)
	var occluder := OccluderInstance3D.new()
	occluder.occluder = walls
	shape.add_child(occluder)


# --- Parts -------------------------------------------------------------------

## Makes one mesh out of the parts right below a node. Things of the same kind share it.
func _join(holder: Node) -> void:
	var by_shadow := {}
	for part in holder.get_children():
		if _can_be_joined(part):
			by_shadow.get_or_add((part as MeshInstance3D).cast_shadow, []).append(part)
	for shadow: int in by_shadow:
		var parts: Array = by_shadow[shadow]
		if parts.size() < 2:
			continue
		var recipe := []
		for part: MeshInstance3D in parts:
			var look := part.get_active_material(0)
			recipe.append([part.mesh.resource_path if part.mesh.resource_path else str(part.mesh.get_class(), part.mesh.get_aabb()),
					part.transform, look.get_instance_id() if look else 0])
		if not _joined.has(recipe):
			_joined[recipe] = _melt(parts)
		var whole := MeshInstance3D.new()
		whole.name = "Whole"
		whole.mesh = _joined[recipe]
		whole.cast_shadow = shadow as GeometryInstance3D.ShadowCastingSetting
		for part: MeshInstance3D in parts:
			part.free()
		holder.add_child(whole)


func _can_be_joined(node: Node) -> bool:
	var part := node as MeshInstance3D
	return part and part.visible and part.mesh and part.mesh.get_surface_count() == 1 and not part.get_script() \
			and part.get_child_count() == 0 and not part.skin and part.get_groups().is_empty()


func _melt(parts: Array) -> ArrayMesh:
	var pots := {}  # What it looks like, to the surface it goes into.
	for part: MeshInstance3D in parts:
		var look := part.get_active_material(0)
		var paint := look as StandardMaterial3D
		var is_plain := paint != null and _is_plain(paint)
		var key: Variant = [paint.roughness, paint.metallic, paint.metallic_specular, paint.cull_mode] if is_plain else look
		if not pots.has(key):
			pots[key] = {look = _paint_like(paint) if is_plain else look, corners = PackedVector3Array(),
					normals = PackedVector3Array(), uvs = PackedVector2Array(), colors = PackedColorArray(),
					order = PackedInt32Array(), is_plain = is_plain}
		var pot: Dictionary = pots[key]
		var from := part.mesh.surface_get_arrays(0)
		var first: int = pot.corners.size()
		var corners: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
		var turn := part.transform.basis.inverse().transposed()
		pot.corners.append_array(part.transform * corners)
		for normal: Vector3 in from[Mesh.ARRAY_NORMAL]:
			pot.normals.append((turn * normal).normalized())
		if from[Mesh.ARRAY_TEX_UV]:
			pot.uvs.append_array(from[Mesh.ARRAY_TEX_UV])
		else:
			pot.uvs.resize(pot.corners.size())
		var colors := PackedColorArray()
		colors.resize(corners.size())
		colors.fill(paint.albedo_color if is_plain else Color.WHITE)
		pot.colors.append_array(colors)
		var is_mirrored := part.transform.basis.determinant() < 0.0
		var order: PackedInt32Array = from[Mesh.ARRAY_INDEX] if from[Mesh.ARRAY_INDEX] else PackedInt32Array(range(corners.size()))
		for i in range(0, order.size(), 3):
			for corner: int in ([0, 2, 1] if is_mirrored else [0, 1, 2]):
				pot.order.append(first + order[i + corner])
	var whole := ArrayMesh.new()
	for pot: Dictionary in pots.values():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = pot.corners
		arrays[Mesh.ARRAY_NORMAL] = pot.normals
		arrays[Mesh.ARRAY_TEX_UV] = pot.uvs
		if pot.is_plain:
			arrays[Mesh.ARRAY_COLOR] = pot.colors
		arrays[Mesh.ARRAY_INDEX] = pot.order
		whole.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		whole.surface_set_material(whole.get_surface_count() - 1, pot.look)
	return whole


## Nothing but a colour, which the corners of a mesh can carry as well.
func _is_plain(paint: StandardMaterial3D) -> bool:
	return paint.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL and paint.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED \
			and not paint.albedo_texture and not paint.normal_enabled and not paint.emission_enabled and not paint.next_pass \
			and not paint.vertex_color_use_as_albedo and not paint.roughness_texture and not paint.metallic_texture \
			and not paint.rim_enabled and not paint.clearcoat_enabled and paint.albedo_color.a == 1.0


func _paint_like(paint: StandardMaterial3D) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.vertex_color_use_as_albedo = true
	result.vertex_color_is_srgb = true
	result.roughness = paint.roughness
	result.metallic = paint.metallic
	result.metallic_specular = paint.metallic_specular
	result.cull_mode = paint.cull_mode
	return result
