extends Node
## Autoloaded as "Sounds". Everything that makes a noise goes through here, so the sound
## meter (and later, enemies that listen) can react to it.

## Playback volume of every effect. The sound meter is not affected by it.
const VOLUME_DB := -14.0

## The player made a sound. Loudness runs from 0 (silent) to 1 (heard everywhere nearby).
signal noise_made(position: Vector3, loudness: float)


## Plays res://assets/sounds/<name>.wav at a point in the world. The enemy's own sounds pass
## false for [param by_player], so that he doesn't hunt himself.
func play(sound: StringName, at: Vector3, loudness: float, by_player := true) -> void:
	if by_player:
		noise_made.emit(at, loudness)
	var player := AudioStreamPlayer3D.new()
	player.stream = load("res://assets/sounds/%s.wav" % sound)
	player.volume_db = linear_to_db(clampf(loudness, 0.03, 1.0)) + VOLUME_DB
	player.pitch_scale = randf_range(0.93, 1.07)
	player.unit_size = 5.0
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
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
