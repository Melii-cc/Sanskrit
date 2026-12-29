class_name Credits
extends Control
## The credits roll by themselves. Esc ends them early.

signal finished

const TITLE := "SANSKRIT"
const UNDERTITLE := "The Lab"
const SPEED := 62.0  ## Pixels per second.
const FADE := 0.9
const HOLD := 3.5  ## Seconds that the logos stay in the middle.
const PINK := Color(0.93, 0.2, 0.32)
const FAINT := Color(1.0, 1.0, 1.0, 0.5)
const GOLD := Color(1.0, 0.83, 0.36)

var is_running := false

var _hold := 0.0

@onready var _roll: VBoxContainer = $Window/Roll
@onready var _dark: ColorRect = $Dark
@onready var _logos: Control = $Window/Roll/Logos


func _ready() -> void:
	visible = false
	set_process(false)
	_add_lines([[TITLE, "Title", PINK, 90.0], [UNDERTITLE, "Name", GOLD, 34.0],
			["Demo made by:", "Role", FAINT, 130.0], ["Melii", "Name", Color.WHITE, 40.0], ["", "Name", Color.WHITE, 90.0]], 0)
	_add_lines([["Special thanks to", "Role", FAINT, 90.0], ["Marc", "Name", Color.WHITE, 40.0]], -1)


## Text, style, color and height of each line. They go in front of the given child, or to the end.
func _add_lines(lines: Array, at: int) -> void:
	for line: Array in lines:
		var label := Label.new()
		label.text = line[0]
		label.label_settings = (get_node("Styles/" + line[1]) as Label).label_settings
		label.uppercase = line[1] == "Role"
		label.modulate = line[2]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.custom_minimum_size.y = line[3]
		label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		_roll.add_child(label)
		if at >= 0:
			_roll.move_child(label, at)
			at += 1


## Straight out of the dark if [param at_once].
func start(at_once := false) -> void:
	is_running = true
	visible = true
	modulate.a = 1.0 if at_once else 0.0
	_dark.color.a = 1.0 if at_once else 0.93
	_hold = 0.0
	_roll.position.y = size.y * 0.72
	create_tween().tween_property(self, "modulate:a", 1.0, FADE)
	set_process(true)


func stop() -> void:
	if not is_processing():
		return
	set_process(false)
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, FADE * 0.7)
	fade.tween_callback(func() -> void:
		visible = false
		is_running = false
		finished.emit())


func _process(delta: float) -> void:
	# The logos and what is below them come to rest in the middle.
	var end := size.y * 0.5 - (_logos.position.y + _roll.size.y) * 0.5
	if _roll.position.y > end:
		# Comes to rest softly.
		_roll.position.y -= minf(SPEED, (_roll.position.y - end) * 1.5 + 6.0) * delta
	else:
		_hold += delta
		if _hold > HOLD:
			stop()


func _input(event: InputEvent) -> void:
	if not is_running:
		return
	if event is InputEventKey or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
	if event.is_action_pressed("ui_cancel"):
		stop()
