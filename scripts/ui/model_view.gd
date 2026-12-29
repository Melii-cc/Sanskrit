class_name ModelView
extends SubViewport
## A tiny world of its own that shows one item, to be looked at from all sides in the menu.

const FOV := 30.0
const DISTANCE := 1.3
const ITEM_SIZE := 0.36  ## Every item is shown this large, whatever its real size.
const SPIN := 0.022  ## Radians per big pixel of mouse movement.
const SWAP_TIME := 0.3
const TILTS: Array[float] = [0.75, 1.1, 1.0, 0.3]  ## Towards the camera, by kind of item.

var is_held := false  ## The mouse has hold of it.
var shift := 0.0  ## Moves the item to the left, in big pixels.
var zoom := 1.0

var _camera: Camera3D
var _stand: Node3D
var _model: Node3D
var _turn := Basis.IDENTITY  ## How the player has turned it.
var _momentum := Vector2.ZERO
var _idle := 0.0
var _calm := 1.0  ## 1 while it turns by itself, 0 once the player turns it.
var _tilt := 1.0
var _zoom := 1.0
var _shift := 0.0


func _ready() -> void:
	own_world_3d = true
	transparent_bg = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	var surroundings := WorldEnvironment.new()
	surroundings.environment = Environment.new()
	surroundings.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	surroundings.environment.ambient_light_color = Color(0.55, 0.6, 0.75)
	surroundings.environment.ambient_light_energy = 0.55
	add_child(surroundings)
	for light: Array in [[Vector3(-0.7, -0.6, 0.0), Color(1.0, 0.88, 0.7), 1.5],
			[Vector3(0.3, 2.4, 0.0), Color(0.5, 0.65, 1.0), 0.8]]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation = light[0]
		lamp.light_color = light[1]
		lamp.light_energy = light[2]
		add_child(lamp)
	_camera = Camera3D.new()
	_camera.fov = FOV
	_camera.near = 0.02
	_camera.position.z = DISTANCE
	add_child(_camera)
	_stand = Node3D.new()
	add_child(_stand)


## Replaces the item with a little spin. Null leaves it empty.
func show_item(item: ItemInfo) -> void:
	if _model:
		var old := _model
		_model = null
		var leave := create_tween().set_parallel()
		leave.tween_property(old, "scale", Vector3.ONE * 0.01, SWAP_TIME * 0.5)
		leave.tween_property(old, "position:x", -0.25, SWAP_TIME * 0.5)
		leave.chain().tween_callback(old.queue_free)
	if not item:
		return
	_model = Node3D.new()
	_stand.add_child(_model)
	var node := item.make_model()
	_model.add_child(node)
	var bounds := _bounds_of(node)
	var fit := ITEM_SIZE / maxf(bounds.get_longest_axis_size(), 0.001)
	var turn := node.basis
	node.basis = turn.scaled(Vector3.ONE * fit)
	node.position = -(turn * bounds.get_center()) * fit
	_tilt = TILTS[item.kind]
	_model.scale = Vector3.ONE * 0.01
	_model.position.x = 0.25
	_idle = -2.2
	reset()
	var enter := create_tween().set_parallel().set_ease(Tween.EASE_OUT)
	enter.tween_property(_model, "scale", Vector3.ONE, SWAP_TIME).set_trans(Tween.TRANS_BACK)
	enter.tween_property(_model, "position:x", 0.0, SWAP_TIME).set_trans(Tween.TRANS_CUBIC)
	enter.tween_property(self, "_idle", 0.0, SWAP_TIME * 2.0).set_trans(Tween.TRANS_CUBIC)


## Gives it back to its slow turning.
func reset() -> void:
	is_held = false
	zoom = 1.0
	_momentum = Vector2.ZERO
	_calm = 0.001 if _calm < 1.0 else 1.0


func spin(motion: Vector2) -> void:
	_calm = 0.0
	_momentum = motion * SPIN * 60.0
	_rotate_by(motion * SPIN)


func _rotate_by(angles: Vector2) -> void:
	_turn = (Basis(Vector3.UP, angles.x) * Basis(Vector3.RIGHT, angles.y) * _turn).orthonormalized()


func _process(delta: float) -> void:
	if render_target_update_mode == SubViewport.UPDATE_DISABLED:
		return
	var rest := Basis(Vector3.RIGHT, _tilt) * Basis(Vector3.UP, _idle)
	if _calm > 0.0:
		_idle += delta * 0.7 * _calm
		_calm = minf(_calm + delta * 2.0, 1.0)
		_turn = _turn.slerp(rest, _calm * _calm).orthonormalized()
	elif is_held:
		_momentum = _momentum.lerp(Vector2.ZERO, minf(delta * 12.0, 1.0))
	else:
		# Keeps on turning after it is let go.
		_rotate_by(_momentum * delta)
		_momentum *= exp(-2.5 * delta)
	_stand.basis = _turn
	var speed := minf(delta * 9.0, 1.0)
	_zoom = lerpf(_zoom, zoom, speed)
	_shift = lerpf(_shift, shift, speed)
	_camera.position.z = DISTANCE / _zoom
	var visible_height := 2.0 * _camera.position.z * tan(deg_to_rad(FOV * 0.5))
	_camera.h_offset = _shift / size.y * visible_height


## The box around all meshes, as seen by [param root].
func _bounds_of(root: Node3D) -> AABB:
	var bounds := AABB()
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.append(root)
	for mesh: MeshInstance3D in meshes:
		if not mesh.mesh:
			continue
		var place := Transform3D.IDENTITY
		var node: Node3D = mesh
		while node != root:
			place = node.transform * place
			node = node.get_parent()
		var box := place * mesh.mesh.get_aabb()
		bounds = bounds.merge(box) if bounds.has_volume() else box
	return bounds
