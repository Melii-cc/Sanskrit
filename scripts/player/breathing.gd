class_name Breathing
extends Node
## Keeping quiet while hiding. A line moves up and down, and each time it crosses the red zone
## the player has to press the jump key to breathe quietly. Missing it, or pressing outside of
## it, gives a loud breath. Noise in the real microphone gives the player away as well.

const ZONE := 0.2  ## Height of the red zone in the middle, as a share of the bar.
const SWEEP_MIN := 1.3  ## Seconds from one end to the other. A little different every time.
const SWEEP_MAX := 1.9
const QUIET_BREATH := 0.03  ## Too quiet for a single bar on the sound meter, so nobody hears it.
const LOUD_BREATH := 1.0  ## But a locker muffles it: stalker.gd only hears it from two tiles away.
const MIC_LIMIT := 0.55  ## Microphone levels above this are heard in the game.
const MIC_GAP := 0.3

var active := false
var line := 0.0  ## Position on the bar, 0 at the bottom and 1 at the top.
var was_quiet := false  ## How the last breath went,
var since_breath := INF  ## and how long ago it was.

var _direction := 1.0
var _sweep_time := SWEEP_MAX
var _breathed := false  ## This sweep's breath has been taken.
var _mic_wait := 0.0

@onready var microphone: Microphone = $Microphone
@onready var _body: Node3D = get_parent()


func start() -> void:
	active = true
	line = 0.0
	since_breath = INF
	_direction = 1.0
	_sweep_time = SWEEP_MAX
	_breathed = false
	microphone.start()


func stop() -> void:
	active = false
	microphone.stop()


func _physics_process(delta: float) -> void:
	if not active:
		return
	since_breath += delta
	line += _direction * delta / _sweep_time
	if not _breathed and (line - 0.5) * _direction > ZONE * 0.5:
		_breathe(false)
	if line <= 0.0 or line >= 1.0:
		line = clampf(line, 0.0, 1.0)
		_direction = -_direction
		_sweep_time = randf_range(SWEEP_MIN, SWEEP_MAX)
		_breathed = false

	_mic_wait -= delta
	if microphone.level > MIC_LIMIT and _mic_wait <= 0.0:
		_mic_wait = MIC_GAP
		Sounds.noise_made.emit(_body.global_position, microphone.level)


## The player tries to breathe now. Counts once per sweep, so hammering the key doesn't help.
func press() -> void:
	if active and not _breathed:
		_breathe(absf(line - 0.5) <= ZONE * 0.5)


func _breathe(quietly: bool) -> void:
	_breathed = true
	was_quiet = quietly
	since_breath = 0.0
	Sounds.make_noise(_body.global_position, QUIET_BREATH if quietly else LOUD_BREATH)
	if quietly:
		Sounds.play_flat(&"breath_quiet", 0.6)
	else:
		Sounds.play_flat(&"breath_loud", 0.8)
