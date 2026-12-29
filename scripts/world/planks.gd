class_name Planks
extends Interactable
## Two boards, screwed across a door. With a wrench, holding E takes out one screw after the other,
## and a board falls once both of its screws are gone. The door behind them can be opened again when
## both boards are off. The enemy can't get through either.

const TURN_TIME := 1.1  ## Seconds for each screw.
const TURNS := 3.0  ## Strokes of the wrench in that time,
const STROKE := 1.1  ## and how far each goes, in radians.
const WAY_OUT := 0.09  ## Metres.
const REACH := 1.0  ## The door is the closest one within this distance.
const NOISE := 0.3
const HINT: Array[String] = ["Big, rusty screws. They won't move without a wrench."]

var loose := PackedByteArray([0, 0, 0, 0])  ## Which screws are out.

var _progress: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _current := -1  ## The screw the wrench is on.
var _door: Door

@onready var _boards: Array[Node3D] = [$BoardHigh, $BoardLow]
@onready var _shapes: Array[CollisionShape3D] = [$ShapeHigh, $ShapeLow]
@onready var _screws: Array[Node3D] = [$BoardHigh/ScrewLeft, $BoardHigh/ScrewRight,
		$BoardLow/ScrewLeft, $BoardLow/ScrewRight]
@onready var _tool: Node3D = $Tool


func _ready() -> void:
	add_to_group(&"planks")
	# The rest of the level may not be ready yet.
	_find_door.call_deferred()


func _find_door() -> void:
	var middle := Vector3(0.49, 0.0, 0.0)
	for door: Door in get_tree().get_nodes_in_group(&"doors"):
		var distance := door.to_global(middle).distance_to(global_position)
		if distance < REACH and (not _door or distance < _door.to_global(middle).distance_to(global_position)):
			_door = door
	if _door:
		if not _door.is_closed():
			restore([1, 1, 1, 1])  # It was opened in a run from before the boards were there.
		_door.barred = not is_off()
	else:
		push_warning("%s: there is no door here" % name)


## The boards in front of a door, or null.
static func of(door: Door) -> Planks:
	for boards: Planks in door.get_tree().get_nodes_in_group(&"planks"):
		if boards._door == door and not boards.is_off():
			return boards
	return null


func is_off() -> bool:
	return loose.count(1) == loose.size()


func can_interact(_player: Player) -> bool:
	return not is_off()


## Without a wrench, there is not much to do.
func interact(player: Player) -> void:
	if not player.find_tool(ItemInfo.Tool.WRENCH):
		Sounds.play(&"creak_short", global_position + Vector3.UP, 0.2)
		player.read_text(HINT)


## Turns the screw closest to [param aim] a little further. [param shoulder] is where the arm comes from.
func unscrew(aim: Vector3, shoulder: Vector3, delta: float) -> void:
	if _current < 0:
		_current = _closest(aim)
		if _current < 0:
			return
	var before := floori(_progress[_current] * TURNS)
	_progress[_current] = minf(_progress[_current] + delta / TURN_TIME, 1.0)
	var share := _progress[_current]
	if floori(share * TURNS) != before or before == 0 and share <= delta / TURN_TIME:
		Sounds.play(&"creak_short", global_position + Vector3.UP, NOISE)
	# A strong pull, then back for the next one.
	var stroke := fposmod(share * TURNS, 1.0)
	var pull := smoothstep(0.0, 0.7, stroke) * (1.0 - smoothstep(0.75, 1.0, stroke))
	var screw := _screws[_current]
	screw.position.z = 0.032 + share * WAY_OUT
	screw.rotation.z = (floorf(share * TURNS) + smoothstep(0.0, 0.7, stroke)) * STROKE
	_tool.visible = true
	_tool.global_position = screw.global_position
	_tool.global_basis = global_basis * Basis(Vector3.BACK, -0.95 + pull * STROKE)
	($Tool/Arm as Node3D).look_at(($Tool/Arm as Node3D).global_position * 2.0 - shoulder, Vector3.UP)
	if share >= 1.0:
		_take_out(_current)
		_current = -1


## Puts the wrench away.
func rest() -> void:
	_tool.visible = false
	_current = -1


func _closest(aim: Vector3) -> int:
	var best := -1
	for i in _screws.size():
		if not loose[i] and (best < 0 or _screws[i].global_position.distance_to(aim)
				< _screws[best].global_position.distance_to(aim)):
			best = i
	return best


func _take_out(index: int) -> void:
	loose[index] = 1
	var screw := _screws[index]
	var floor_height := global_position.y + 0.02
	var drop := create_tween()
	drop.tween_property(screw, "global_position", Vector3(screw.global_position.x, floor_height,
			screw.global_position.z) + global_basis.z * 0.15, 0.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	drop.tween_callback(func() -> void:
		Sounds.play(&"latch", screw.global_position, 0.12)
		screw.hide())
	var board := index >> 1
	if loose[board * 2] and loose[board * 2 + 1]:
		_drop_board(board)


func _drop_board(index: int) -> void:
	var board := _boards[index]
	_shapes[index].disabled = true
	var way := global_basis.z * (0.45 + index * 0.2)
	var end := Vector3(board.global_position.x, global_position.y + 0.03 + index * 0.05, board.global_position.z) + way
	var fall := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var time := 0.22 + board.position.y * 0.2
	fall.tween_property(board, "global_position", end, time)
	fall.parallel().tween_property(board, "rotation", Vector3(PI * 0.5, board.rotation.y, board.rotation.z * 3.0), time)
	fall.tween_callback(func() -> void: Sounds.play(&"shut", end, 0.45))
	if is_off():
		collision_layer = 0
		if _door:
			_door.barred = false


## Puts it back to how it was, without a sound.
func restore(screws: PackedByteArray) -> void:
	for i in mini(screws.size(), loose.size()):
		loose[i] = screws[i]
		_screws[i].visible = not loose[i]
	for i in _boards.size():
		if loose[i * 2] and loose[i * 2 + 1]:
			_shapes[i].disabled = true
			_boards[i].position = Vector3(0.0, 0.03 + i * 0.05, 0.6 + i * 0.2)
			_boards[i].rotation.x = PI * 0.5
	if is_off():
		collision_layer = 0
	if _door:
		_door.barred = not is_off()
