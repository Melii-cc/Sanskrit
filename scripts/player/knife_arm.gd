class_name KnifeArm
extends Node3D
## One quick stab with the right arm. The knife stays where it hits.

const TIME := 0.85
const HIT := 0.2  ## The moment the blade goes in,
const SOUND_START := 0.1  ## The sound begins with the blade cutting through the air.
const SOUND_PITCH := 1.25
const LET_GO := 0.42  ## and the one the hand comes off it.
## Where the hand is over time: moment, position, rotation.
const MOVES := [
	[0.0, Vector3(0.36, -0.5, -0.1), Vector3(0.9, 0.3, 0.0)],
	[0.1, Vector3(0.3, -0.12, -0.28), Vector3(0.75, 0.35, 0.2)],
	[HIT, Vector3(0.07, -0.13, -0.66), Vector3(0.24, 0.34, 0.0)],
	[0.3, Vector3(0.05, -0.12, -0.72), Vector3(0.26, 0.32, -0.35)],  # Twists it,
	[LET_GO, Vector3(0.06, -0.13, -0.68), Vector3(0.28, 0.32, -0.3)],
	[TIME, Vector3(0.4, -0.55, -0.12), Vector3(0.6, 0.3, 0.0)],
]

var is_active := false

var _time := 0.0
var _on_hit := Callable()
var _has_sounded := false

@onready var _knife: Node3D = $Knife


func _ready() -> void:
	Viewmodel.prepare(self)
	visible = false


## Calls [param on_hit] once the blade goes in.
func stab(on_hit: Callable) -> void:
	is_active = true
	visible = true
	_knife.visible = true
	_time = 0.0
	_has_sounded = false
	_on_hit = on_hit
	_pose()


func _physics_process(delta: float) -> void:
	if not is_active:
		return
	_time += delta
	_pose()
	if _time >= SOUND_START and not _has_sounded:
		_has_sounded = true
		Sounds.play_flat(&"stab", 0.6, SOUND_PITCH)
	if _time >= HIT and _on_hit.is_valid():
		var on_hit := _on_hit
		_on_hit = Callable()
		on_hit.call()
	if _time >= TIME:
		is_active = false
		visible = false


func _pose() -> void:
	var next := 1
	while next < MOVES.size() - 1 and _time > MOVES[next][0]:
		next += 1
	var share := smoothstep(MOVES[next - 1][0], MOVES[next][0], _time)
	position = (MOVES[next - 1][1] as Vector3).lerp(MOVES[next][1], share)
	rotation = (MOVES[next - 1][2] as Vector3).lerp(MOVES[next][2], share)
	_knife.visible = _time < LET_GO
