class_name Microphone
extends Node
## Measures how loud the real microphone is. Only listens between start() and stop(), and
## keeps nothing but the current loudness.

## Used when a device with this in its name exists, otherwise the system's default microphone.
@export var preferred_device := "WO Mic"

const SILENCE_DB := -75.0  ## Below this nothing is connected, or it is muted.
const HEADROOM_DB := 6.0  ## This much above the background noise still counts as quiet.
const RANGE_DB := 30.0  ## From there it takes this much more to reach full loudness.

var level := 0.0  ## 0 is background noise, 1 is shouting.
var is_heard := false  ## A working microphone has been found.

var _listening := false
var _background := INF


func start() -> void:
	level = 0.0
	is_heard = false
	_background = INF
	if not ProjectSettings.get_setting("audio/driver/enable_input"):
		return
	var device := "Default"
	for name_found in AudioServer.get_input_device_list():
		if name_found.containsn(preferred_device):
			device = name_found
	AudioServer.input_device = device
	_listening = AudioServer.set_input_device_active(true) == OK


func stop() -> void:
	if _listening:
		AudioServer.set_input_device_active(false)
	_listening = false
	level = 0.0


func _exit_tree() -> void:
	stop()


func _process(delta: float) -> void:
	if not _listening:
		return
	var frames := AudioServer.get_input_frames(AudioServer.get_input_frames_available())
	if not frames.is_empty():
		hear(frames, delta)


## Updates the level from a stretch of sound.
func hear(frames: PackedVector2Array, delta: float) -> void:
	var power := 0.0
	for frame in frames:
		power += maxf(frame.x * frame.x, frame.y * frame.y)
	var db := linear_to_db(sqrt(power / frames.size()) + 0.000001)
	level = maxf(level - 2.5 * delta, 0.0)
	if db < SILENCE_DB:
		return
	is_heard = true
	# Follows the quietest sound around, so that a noisy room or fan doesn't count.
	_background = minf(minf(_background + 1.5 * delta, db), -35.0)
	level = maxf(level, clampf((db - _background - HEADROOM_DB) / RANGE_DB, 0.0, 1.0))
