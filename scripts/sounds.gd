extends Node
## Autoloaded as "Sounds". Everything that makes a noise goes through here, so the sound
## meter (and later, enemies that listen) can react to it.

## Playback volume of every effect. The sound meter is not affected by it.
const VOLUME_DB := -14.0
const MUSIC_DB := -17.0
const AMBIENCE_DB := -20.0

## The player made a sound. Loudness runs from 0 (silent) to 1 (heard everywhere nearby).
signal noise_made(position: Vector3, loudness: float)

## While noise_made is emitted: how many tiles the enemy hears it from, or 0 to go by its loudness.
var heard_from := 0


func _ready() -> void:
	_loop(&"music", &"Music", MUSIC_DB)
	_loop(&"ambience", &"Ambience", AMBIENCE_DB)


## Plays res://assets/loops/<name>.wav over and over, also behind menus.
func _loop(sound: StringName, bus: StringName, volume_db: float) -> void:
	var stream: AudioStreamWAV = load("res://assets/loops/%s.wav" % sound)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = bus
	player.volume_db = volume_db
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(player)
	player.play()


## Plays res://assets/sounds/<name>.wav at a point in the world. The enemy's own sounds pass
## false for [param by_player], so that he doesn't hunt himself. [param tiles] limits how far away he
## hears it.
func play(sound: StringName, at: Vector3, loudness: float, by_player := true, tiles := 0) -> void:
	if by_player:
		heard_from = tiles
		noise_made.emit(at, loudness)
		heard_from = 0
	var player := AudioStreamPlayer3D.new()
	player.stream = load("res://assets/sounds/%s.wav" % sound)
	player.volume_db = linear_to_db(clampf(loudness, 0.03, 1.0)) + VOLUME_DB
	player.pitch_scale = randf_range(0.93, 1.07)
	player.unit_size = 5.0
	player.bus = &"SFX"
	add_child(player)
	player.global_position = at
	player.finished.connect(player.queue_free)
	player.play()


## A sound of the interface. It comes from nowhere, and the enemy can't hear it.
func play_flat(sound: StringName, loudness: float, pitch := 1.0) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = load("res://assets/sounds/%s.wav" % sound)
	player.volume_db = linear_to_db(clampf(loudness, 0.03, 1.0)) + VOLUME_DB
	player.pitch_scale = pitch
	player.bus = &"SFX"
	player.process_mode = Node.PROCESS_MODE_ALWAYS  # Menus pause the game.
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
