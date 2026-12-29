@tool
class_name Locker
extends Interactable
## A metal locker to hide in, with slits in the door to look out through. The origin is the
## centre of its base and the door is on the +Z side.

const SIZE := Vector3(0.9, 2.1, 0.75)
const SHEET := 0.03  ## Thickness of the metal.
const SLITS_FROM := 1.44
const SLITS_TO := 1.86
const SLATS := 4
const SLAT_HEIGHT := 0.045
const OPEN_ANGLE := -115.0

@export var material: Material
@export var door_material: Material

var _door: Node3D
var _tween: Tween


func _ready() -> void:
	add_to_group(&"lockers")
	_build()


func interact(player: Player) -> void:
	player.hide_in(self)


## Where the feet are while hiding.
func inside_point() -> Vector3:
	return to_global(Vector3(0.0, SHEET + 0.01, -0.03))


## Where the feet are before getting in and after getting out.
func front_point() -> Vector3:
	return to_global(Vector3(0.0, 0.01, 0.95))


## Where the enemy stands to look inside.
func check_point() -> Vector3:
	return to_global(Vector3(0.0, 0.0, 1.35))


func swing(open: bool, time: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_tween.tween_property(_door, "rotation:y", deg_to_rad(OPEN_ANGLE) if open else 0.0, time)


func _build() -> void:
	var half := SIZE * 0.5
	var middle := SIZE.y * 0.5
	_add_box(self, Vector3(0, middle, -half.z + SHEET * 0.5), Vector3(SIZE.x, SIZE.y, SHEET), material)
	for side: float in [-1.0, 1.0]:
		_add_box(self, Vector3(side * (half.x - SHEET * 0.5), middle, 0),
				Vector3(SHEET, SIZE.y, SIZE.z), material)
	for y: float in [SHEET * 0.5, SIZE.y - SHEET * 0.5]:
		_add_box(self, Vector3(0, y, 0), Vector3(SIZE.x, SHEET, SIZE.z), material)

	# The door hangs on its left edge, so everything in it is measured from there.
	_door = Node3D.new()
	_door.position = Vector3(-half.x, 0.0, half.z)
	add_child(_door)
	var width := SIZE.x
	_add_box(_door, Vector3(width * 0.5, (0.02 + SLITS_FROM) * 0.5, 0),
			Vector3(width, SLITS_FROM - 0.02, SHEET), door_material)
	_add_box(_door, Vector3(width * 0.5, (SLITS_TO + SIZE.y) * 0.5, 0),
			Vector3(width, SIZE.y - SLITS_TO, SHEET), door_material)
	var opening := SLITS_TO - SLITS_FROM
	for x: float in [0.08, width - 0.08]:
		_add_box(_door, Vector3(x, SLITS_FROM + opening * 0.5, 0),
				Vector3(0.16, opening, SHEET), door_material)
	for i in SLATS:
		_add_box(_door, Vector3(width * 0.5, SLITS_FROM + opening * (i + 1) / (SLATS + 1.0), 0),
				Vector3(width - 0.3, SLAT_HEIGHT, SHEET * 0.6), door_material)
	_add_box(_door, Vector3(width - 0.09, 1.05, SHEET), Vector3(0.035, 0.16, 0.04), material)


func _add_box(parent: Node3D, at: Vector3, box_size: Vector3, look: Material) -> void:
	var box := BoxMesh.new()
	box.size = box_size
	box.material = look
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	mesh.position = at
	parent.add_child(mesh)
