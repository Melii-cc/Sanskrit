class_name Credits
extends Control
## The credits roll by themselves, with the logos last. Esc ends them early.
## All the names but the first are placeholders. Change them in ROLES, and the logos in
## assets/ui/logo_1.png to logo_3.png.

signal finished

const TITLE := "SCARY GAME 3D"
const UNDERTITLE := "The Lab"
const ROLES := [
	["A game by", ["Melii"]],
	["Story", ["Edda Falkner", "Jonas Wick"]],
	["Programming", ["Ruben Achterberg", "Mika Sorell"]],
	["Level design", ["Tilda Brandt", "Oskar Nyholm"]],
	["Art", ["Ines Calloway", "Piet van Dorn", "Hana Okabe"]],
	["Animation", ["Lucian Marsh"]],
	["Music", ["Vera Lindqvist", "The Hollow Choir"]],
	["Sound", ["Theo Ravenscroft", "Nadja Pohl"]],
	["Voices", ["Bruno Castell as the Stranger", "Nobody as It"]],
	["Testing", ["Kim Ashdown", "Farid Nouri", "Greta Holm", "Sam Whitlock"]],
	["Special thanks", ["Everyone who left the lights on", "The ketchup department"]],
	["Made with", ["Godot Engine"]],
]
const SPEED := 62.0  ## Pixels per second.
const FADE := 0.9
const HOLD := 3.5  ## Seconds that the logos stay in the middle.
const PINK := Color(0.93, 0.2, 0.32)
const GOLD := Color(1.0, 0.83, 0.36)

var is_running := false

var _hold := 0.0

@onready var _roll: VBoxContainer = $Window/Roll
@onready var _logos: Control = $Window/Roll/Logos


func _ready() -> void:
	visible = false
	set_process(false)
	var at := 0
	for line: Array in _lines():
		var label := Label.new()
		label.text = line[0]
		label.label_settings = (get_node("Styles/" + line[1]) as Label).label_settings
		label.uppercase = line[1] == "Role"
		label.modulate = line[2]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.custom_minimum_size.y = line[3]
		label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		_roll.add_child(label)
		_roll.move_child(label, at)
		at += 1


## Text, style, color and height of everything above the logos.
func _lines() -> Array:
	var lines := [[TITLE, "Title", PINK, 90.0], [UNDERTITLE, "Name", GOLD, 34.0]]
	for role: Array in ROLES:
		lines.append([role[0], "Role", Color(1.0, 1.0, 1.0, 0.5), 78.0])
		for who: String in role[1]:
			lines.append([who, "Name", Color.WHITE, 36.0])
	lines.append(["", "Name", Color.WHITE, 120.0])
	return lines


func start() -> void:
	is_running = true
	visible = true
	modulate.a = 0.0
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
	var end := size.y * 0.5 - _logos.position.y - _logos.size.y * 0.5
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
