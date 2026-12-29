extends Node3D
## A bullet hole with a puff of debris. Points along the surface with -Z facing outwards.

const LIFETIME := 20.0


func _ready() -> void:
	$Chips.emitting = true
	get_tree().create_timer(LIFETIME, false).timeout.connect(queue_free)
