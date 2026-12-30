class_name MainMenu
extends Control
## The first thing on the screen. Title and version are in the bottom left corner, the choices on the
## right. The picture behind it is assets/ui/menu_background.png: any other picture can take its place.

## Where a new game starts.
@export_file("*.tscn") var first_level := "res://scenes/levels/test_room.tscn"

const INK := Color(0.96, 0.95, 0.93)
const DIM := Color(0.96, 0.95, 0.93, 0.34)
const CHOSEN := Color(1.0, 0.83, 0.36)
const NUDGE := 12.0  ## Pixels that a chosen entry moves to the side.
const DOT := 6.0  ## Size of a pixel in the settings, the same as in the game.

static var starts_with_credits := false  ## After the ending.
static var score := -1  ## Coins collected by then.

var _entries: Array[Button] = []
var _back := Callable()  ## What Esc does.
var _time := 0.0
var _tear := 0.0
var _next_tear := 4.0
var _leaving := false

@onready var _background: TextureRect = $Background
@onready var _title: Control = $Corner
@onready var _list: VBoxContainer = $List
@onready var _heading: Label = $Heading
@onready var _credits: Credits = $Credits
@onready var _screen: SubViewport = $Screen
@onready var _picture: TextureRect = $Settings
@onready var _settings: PauseMenu = $Screen/PauseMenu
@onready var _pointer: Control = $Pointer
@onready var _tape: ShaderMaterial = ($Tape/Filter as ColorRect).material


func _ready() -> void:
	get_tree().paused = false
	RunSave.adopt_old_run()
	Sounds.openness = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN  # There is a pointer made of big pixels instead.
	$Corner/Version.text = "v" + str(ProjectSettings.get_setting("application/config/version"))
	_picture.texture = _screen.get_texture()
	_settings.closed.connect(_leave_settings)
	_credits.finished.connect(_leave_credits)
	get_viewport().size_changed.connect(_fit)
	Settings.changed.connect(_fit)
	_pointer.draw.connect(func() -> void:
		_pointer.draw_set_transform(Vector2.ZERO, 0.0, _picture.scale)
		InventoryMenu.draw_cursor(_pointer, (get_local_mouse_position() / _picture.scale).floor()))
	_fit()
	_show_main()
	if starts_with_credits:
		starts_with_credits = false
		_list.modulate.a = 0.0
		_title.modulate.a = 0.0
		_credits.start(true, score)
		score = -1


func _fit() -> void:
	PixelText.fit_screen(_screen, _picture, (Vector2(get_window().size) / DOT).ceil())
	for label: Label in [$Corner/Title, $Credits/Styles/Title]:
		PixelText.dress(label.label_settings)
	_picture.scale = Vector2.ONE * DOT / get_viewport().get_final_transform().get_scale()


func _process(delta: float) -> void:
	_time += delta
	_pointer.visible = not (_leaving or _settings.is_open or _credits.is_running)
	_pointer.queue_redraw()
	# The picture breathes a little, and follows the mouse the other way.
	var mouse := (get_local_mouse_position() / size - Vector2(0.5, 0.5)).clampf(-0.5, 0.5)
	_background.pivot_offset = _background.size * 0.5
	if not _leaving:
		_background.scale = Vector2.ONE * (1.05 + sin(_time * 0.16) * 0.012)
		_background.position = _background.position.lerp(mouse * -16.0, minf(delta * 2.0, 1.0))
	_next_tear -= delta
	if _next_tear <= 0.0:
		_next_tear = randf_range(5.0, 12.0)
		_tear = randf_range(0.35, 0.8)
	_tear = move_toward(_tear, 0.0, delta * 3.0)
	_tape.set_shader_parameter(&"tear", _tear)
	for entry in _entries:
		var goal := NUDGE if entry.has_focus() else 0.0
		var words: Label = entry.get_node(^"Words")
		words.position.x = lerpf(words.position.x, goal, minf(delta * 16.0, 1.0))


# --- Lists -------------------------------------------------------------------

func _show_main() -> void:
	var used := RunSave.used_slots()
	_begin_list("", Callable())
	_add("Start", _choose_new_slot)
	_add("Continue", _continue, "", not used.is_empty())
	_add("Settings", _open_settings)
	_add("Credits", _open_credits)
	_add("Exit", _exit)
	_focus(1 if not used.is_empty() else 0)


func _choose_new_slot() -> void:
	_begin_list("New game", _show_main)
	for slot in range(1, RunSave.SLOTS + 1):
		var facts := RunSave.about(slot)
		_add("Slot %d" % slot, _start_new.bind(slot) if facts.is_empty() else _ask_to_replace.bind(slot), _describe(facts))
	_add("Back", _show_main)
	_focus(0)


func _ask_to_replace(slot: int) -> void:
	_begin_list("Replace slot %d?" % slot, _choose_new_slot)
	_add("Yes, start over", _start_new.bind(slot), "The old game in this slot will be gone")
	_add("No", _choose_new_slot)
	_focus(1)


## With a single run there is nothing to choose.
func _continue() -> void:
	var used := RunSave.used_slots()
	if used.size() == 1:
		_play(used[0])
		return
	_begin_list("Continue", _show_main)
	for slot in used:
		_add("Slot %d" % slot, _play.bind(slot), _describe(RunSave.about(slot)))
	_add("Back", _show_main)
	_focus(0)


static func _describe(facts: Dictionary) -> String:
	if facts.is_empty():
		return "Empty"
	var bias: int = Time.get_time_zone_from_system().bias
	var date := Time.get_datetime_dict_from_unix_time(int(facts.saved_at) + bias * 60)
	var minutes := floori(float(facts.played) / 60.0)
	return "%02d.%02d.%d  %02d:%02d    played %d:%02d h" % [date.day, date.month, date.year, date.hour,
			date.minute, floori(minutes / 60.0), minutes % 60]


func _begin_list(heading: String, back: Callable) -> void:
	_heading.text = heading
	_back = back
	_entries.clear()
	for old in _list.get_children():
		_list.remove_child(old)
		old.queue_free()


func _add(text: String, action: Callable, note := "", enabled := true) -> void:
	var entry := Button.new()
	entry.flat = true
	entry.disabled = not enabled
	entry.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE
	entry.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	entry.custom_minimum_size = Vector2(0.0, 68.0 if note else 47.0)
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		entry.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var words := Label.new()
	words.name = "Words"
	words.text = text
	words.label_settings = ($Styles/Entry as Label).label_settings
	words.modulate = INK if enabled else DIM
	entry.add_child(words)
	if note:
		var small := Label.new()
		small.text = note
		small.label_settings = ($Styles/Note as Label).label_settings
		small.modulate = Color(INK, 0.6)
		small.position = Vector2(2.0, 39.0)
		words.add_child(small)
	entry.pressed.connect(func() -> void:
		if not _leaving:
			Sounds.play_flat(&"ui_click", 0.6)
			action.call())
	entry.mouse_entered.connect(func() -> void:
		if enabled:
			entry.grab_focus())
	entry.focus_entered.connect(func() -> void:
		words.modulate = CHOSEN
		Sounds.play_flat(&"ui_click", 0.25, 1.5))
	entry.focus_exited.connect(func() -> void: words.modulate = INK)
	_list.add_child(entry)
	_entries.append(entry)


func _focus(index: int) -> void:
	_entries[index].grab_focus()


## The keys of the game work here as well. Arrows and Enter are known to buttons already.
func _unhandled_input(event: InputEvent) -> void:
	if _leaving or Stage.is_busy or _credits.is_running:
		return
	if _settings.is_open:
		get_viewport().set_input_as_handled()
		var at := Vector2.ZERO
		if event is InputEventMouse:
			at = event.position / _picture.scale
		_settings.handle(event, at)
	elif event.is_action_pressed("ui_cancel"):
		if _back.is_valid():
			Sounds.play_flat(&"ui_click", 0.4, 0.8)
			_back.call()
	elif event.is_action_pressed("move_back"):
		_step(1)
	elif event.is_action_pressed("move_forward"):
		_step(-1)
	elif event.is_action_pressed("interact") or event.is_action_pressed("flashlight"):
		var chosen := get_viewport().gui_get_focus_owner() as Button
		if chosen:
			chosen.pressed.emit()


func _step(step: int) -> void:
	var open := _entries.filter(func(entry: Button) -> bool: return not entry.disabled)
	var now := open.find(get_viewport().gui_get_focus_owner())
	(open[posmod(now + step, open.size())] as Button).grab_focus()


# --- What they do ------------------------------------------------------------

func _start_new(slot: int) -> void:
	RunSave.clear(slot)
	_play(slot)


func _play(slot: int) -> void:
	RunSave.slot = slot
	var level: String = RunSave.about(slot).get("level", first_level)
	if not ResourceLoader.exists(level):
		level = first_level
	_leaving = true
	_tear = 1.0
	Sounds.play_flat(&"menu", 0.4, 0.7)
	# Into the picture, while everything else gives way.
	var leave := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	leave.tween_property(_background, "scale", Vector2.ONE * 1.7, 1.5)
	leave.tween_property(_background, "position", Vector2.ZERO, 1.5)
	leave.tween_property(_title, "modulate:a", 0.0, 0.7)
	leave.tween_property(_title, "position:x", _title.position.x - 60.0, 0.9)
	for part: Control in [_list, _heading]:
		leave.tween_property(part, "modulate:a", 0.0, 0.5)
		leave.tween_property(part, "position:x", part.position.x + 60.0, 0.7)
	var is_new := RunSave.about(slot).is_empty()
	Stage.go_to(level, 1.5, 2.2, "What is wrong with me?" if is_new else "")


func _show_everything(shown: bool) -> void:
	for part: Control in [_title, _list, _heading]:
		part.visible = shown


func _open_settings() -> void:
	RunSave.slot = (RunSave.used_slots() + [1] as Array[int])[0]
	_settings.save_path = RunSave.shown_path()
	_show_everything(false)
	_picture.visible = true
	_settings.open_settings()


func _leave_settings() -> void:
	_show_everything(true)
	_focus(2)


func _open_credits() -> void:
	_credits.start()
	create_tween().tween_property(_list, "modulate:a", 0.0, 0.6)
	create_tween().tween_property(_title, "modulate:a", 0.0, 0.6)


func _leave_credits() -> void:
	create_tween().tween_property(_list, "modulate:a", 1.0, 0.4)
	create_tween().tween_property(_title, "modulate:a", 1.0, 0.4)
	_focus(3)


func _exit() -> void:
	get_tree().quit()
