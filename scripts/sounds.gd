extends Node
## Autoloaded as "Sounds". Everything that makes a noise goes through here, so the sound
## meter and the enemy can react to it.
##
## A sound is either one file, res://assets/sounds/<name>.wav, or several takes of the same thing:
## <name>_01.wav, <name>_02.wav and so on. Then a different one is played each time.
## tools/slice_sounds.py cuts such files out of recordings.

## The player made a sound. Loudness runs from 0 (silent) to 1 (heard everywhere nearby).
signal noise_made(position: Vector3, loudness: float)

const FOLDER := "res://assets/sounds/"
## Playback volume of every effect. The sound meter is not affected by it.
const VOLUME_DB := -14.0
const MUSIC_DB := -17.0
const INSIDE_DB := -20.0
const OUTSIDE_DB := -19.0
const WANDER_DB := 1.5  ## Takes of the same sound differ this much in volume.
const SILENT_DB := -60.0

## While noise_made is emitted: how many tiles the enemy hears it from, or 0 to go by its loudness.
var heard_from := 0

## How much of the outside can be heard, from 0 to 1. The rest is the hum of the house.
var openness := 1.0

var _takes := {}  ## The files of each sound.
var _last := {}  ## The take that was played last.
var _inside: AudioStreamPlayer
var _outside: AudioStreamPlayer
var _open_now := 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_loop(&"music", &"Music", MUSIC_DB)
	_inside = _loop(&"ambience", &"Ambience", INSIDE_DB)
	_outside = _loop(&"outside", &"Ambience", OUTSIDE_DB)
	_mix()


func _process(delta: float) -> void:
	if _open_now != openness:
		_open_now = move_toward(_open_now, openness, delta * 0.8)
		_mix()


## Both kinds of ambience run all the time, and fade into each other.
func _mix() -> void:
	_inside.volume_db = maxf(INSIDE_DB + linear_to_db(cos(_open_now * PI * 0.5) + 0.0001), SILENT_DB)
	_outside.volume_db = maxf(OUTSIDE_DB + linear_to_db(sin(_open_now * PI * 0.5) + 0.0001), SILENT_DB)


## A file from res://assets/loops that goes on forever.
static func loop_stream(sound: StringName) -> AudioStreamWAV:
	var stream: AudioStreamWAV = load("res://assets/loops/%s.wav" % sound)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	return stream


func _loop(sound: StringName, bus: StringName, volume_db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = loop_stream(sound)
	player.bus = bus
	player.volume_db = volume_db
	add_child(player)  # Also goes on behind menus.
	player.play()
	return player


## Every file of a sound.
func takes(sound: StringName) -> Array[AudioStream]:
	if not _takes.has(sound):
		var found: Array[AudioStream] = []
		if ResourceLoader.exists("%s%s.wav" % [FOLDER, sound]):
			found.append(load("%s%s.wav" % [FOLDER, sound]))
		while ResourceLoader.exists("%s%s_%02d.wav" % [FOLDER, sound, found.size() + 1]):
			found.append(load("%s%s_%02d.wav" % [FOLDER, sound, found.size() + 1]))
		if found.is_empty():
			push_error("There is no sound called %s" % sound)
		_takes[sound] = found
	return _takes[sound]


## Any take but the last one.
func _pick(sound: StringName) -> AudioStream:
	var all := takes(sound)
	if all.is_empty():
		return null
	var take := randi() % all.size()
	if all.size() > 1 and take == _last.get(sound, -1):
		take = (take + 1 + randi() % (all.size() - 1)) % all.size()
	_last[sound] = take
	return all[take]


## Lets everyone know about a noise of the player, without playing anything. [param tiles] limits how
## far away the enemy hears it.
func make_noise(at: Vector3, loudness: float, tiles := 0) -> void:
	heard_from = tiles
	noise_made.emit(at, loudness)
	heard_from = 0


static func volume_of(loudness: float) -> float:
	return linear_to_db(clampf(loudness, 0.03, 1.0)) + VOLUME_DB


## Plays a sound at a point in the world. The enemy's own sounds pass false for [param by_player], so
## that he doesn't hunt himself.
func play(sound: StringName, at: Vector3, loudness: float, by_player := true, tiles := 0) -> void:
	if by_player:
		make_noise(at, loudness, tiles)
	var player := AudioStreamPlayer3D.new()
	player.stream = _pick(sound)
	player.volume_db = volume_of(loudness) + randf_range(-WANDER_DB, WANDER_DB)
	player.pitch_scale = randf_range(0.93, 1.07)
	player.unit_size = 5.0
	player.bus = &"SFX"
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(player)
	player.global_position = at
	player.finished.connect(player.queue_free)
	player.play()


## A sound of the interface. It comes from nowhere, and the enemy can't hear it.
func play_flat(sound: StringName, loudness: float, pitch := 1.0) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = _pick(sound)
	player.volume_db = volume_of(loudness)
	player.pitch_scale = pitch
	player.bus = &"SFX"
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
