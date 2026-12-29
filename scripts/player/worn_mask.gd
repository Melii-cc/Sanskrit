class_name WornMask
extends Node3D
## Both hands bring a mask up to the face, or take it off again. What it looks like from the inside is up
## to mask_view.gd.

signal finished
signal taken_off  ## The old one is off, and the new one comes next.

const TIME := 1.5
## Where the mask is over time: moment, position, rotation. It is turned over on the way to the face.
const MOVES := [
	[0.0, Vector3(0.0, -0.6, -0.4), Vector3(0.7, PI, 0.0)],
	[0.4, Vector3(0.0, -0.06, -0.5), Vector3(0.1, PI + 0.25, 0.05)],
	[0.75, Vector3(0.0, -0.04, -0.48), Vector3(0.0, PI - 0.1, -0.03)],
	[1.05, Vector3(0.0, -0.01, -0.4), Vector3(0.0, TAU, 0.0)],
	[1.3, Vector3(0.0, 0.0, -0.06), Vector3(0.0, TAU, 0.0)],
	[TIME, Vector3(0.0, 0.0, 0.05), Vector3(0.0, TAU, 0.0)],
]

var worn: ItemInfo
var is_active := false

var _next: ItemInfo
var _time := 0.0
var _puts_on := false
var _has_sounded := false

@onready var _model: HockeyMask = $Model
@onready var _hands: Array[Node3D] = [$HandLeft, $HandRight]


func _ready() -> void:
	Viewmodel.prepare(self)
	visible = false


## Puts on [param item]. If there is one on the face already, that one comes off first. Null only takes
## it off.
func change(item: ItemInfo) -> void:
	_next = item
	_begin(worn == null)


func _begin(puts_on: bool) -> void:
	_puts_on = puts_on
	is_active = true
	# The view through the old one fades first.
	_time = 0.0 if puts_on else -MaskView.SLIDE_TIME
	_has_sounded = false
	_model.design = (_next if puts_on else worn).mask
	Viewmodel.prepare(self)
	visible = true
	_pose(0.0 if puts_on else TIME)


## Without an animation.
func wear(item: ItemInfo) -> void:
	worn = item
	cancel()


## Something came up: it goes back to how it was.
func cancel() -> void:
	is_active = false
	visible = false


func _physics_process(delta: float) -> void:
	if not is_active:
		return
	_time += delta
	_pose(_time if _puts_on else TIME - maxf(_time, 0.0))
	if not _has_sounded and _time > (0.95 if _puts_on else 0.05):
		_has_sounded = true
		Sounds.play(&"hat", global_position, 0.1)
	if _time < TIME:
		return
	if not _puts_on and _next:
		worn = null
		taken_off.emit()
		_begin(true)
		return
	wear(_next)
	finished.emit()


func _pose(time: float) -> void:
	var next := 1
	while next < MOVES.size() - 1 and time > MOVES[next][0]:
		next += 1
	var share := smoothstep(MOVES[next - 1][0], MOVES[next][0], time)
	_model.position = (MOVES[next - 1][1] as Vector3).lerp(MOVES[next][1], share)
	_model.rotation = (MOVES[next - 1][2] as Vector3).lerp(MOVES[next][2], share)
	for i in _hands.size():
		var side := -1.0 if i == 0 else 1.0
		_hands[i].position = _model.position + Vector3(side * 0.115, -0.03, 0.01)
		# The elbows stay down at the sides.
		_hands[i].basis = Basis.looking_at(_hands[i].position - Vector3(side * 0.34, -0.62, 0.02), Vector3.UP)
