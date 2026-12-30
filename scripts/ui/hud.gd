class_name Hud
extends CanvasLayer

signal respawn_pressed
signal smashed  ## The final blow to the screen while dying.

## Everything is drawn into a tiny screen with one dot per big pixel of the PS2 filter, which is
## then blown up over the picture. So all sizes and positions under Screen count big pixels.

## What each health level looks like.
const SHATTERED: Array[float] = [0.0, 0.15, 0.45]
const REDNESS: Array[float] = [0.0, 0.08, 0.16]
const DOT := 6.0  ## Size of a big pixel in real screen pixels, whatever the filter over the world is set to.
const BACKDROP_TIME := 0.22
const TEXT_LIFT := 13.0  ## Moves the corner text up when the ammunition is shown below it.

var _wants_pause := false
var _backdrop_tween: Tween

@onready var _screen: SubViewport = $Screen
@onready var _picture: TextureRect = $Picture
@onready var _glass: BrokenGlass = $Shards/BrokenGlass
@onready var _shards: SubViewport = $Shards
@onready var _shard_picture: TextureRect = $ShardPicture
@onready var _death: DeathScreen = $Screen/Death
@onready var _respawn: Button = $Respawn
@onready var _breath: BreathBar = $Screen/BreathBar
@onready var _mic: MicBar = $Screen/MicBar
@onready var _crosshair: Control = $Screen/Crosshair
@onready var _keyhole: Control = $Screen/Keyhole
@onready var _icon: HandIcon = $Screen/HandIcon
@onready var _corner: PixelText = $Screen/CornerText
@onready var _ammo: AmmoBlocks = $Screen/Ammo
@onready var _keys: HBoxContainer = $Screen/Keys
@onready var mask: MaskView = $MaskView
@onready var _meter: SoundMeter = $Screen/SoundMeter
@onready var pickups: PickupList = $Screen/Pickups
@onready var dialog: DialogBox = $Screen/Dialog
@onready var menu: InventoryMenu = $Screen/Menu
@onready var options: PauseMenu = $Screen/PauseMenu
@onready var _view: ModelView = $ModelView
@onready var _backdrop: ColorRect = $Backdrop
@onready var _backdrop_copy: BackBufferCopy = $BackdropCopy


func _ready() -> void:
	_picture.texture = _screen.get_texture()
	_shard_picture.texture = _shards.get_texture()
	menu.use_view(_view)
	# This node and the menus go on while the game is paused. Everything else waits.
	for part in _screen.get_children() + [_glass]:
		if part not in [menu, options, _death]:
			part.process_mode = Node.PROCESS_MODE_PAUSABLE
	_glass.fallen.connect(_show_death)
	_death.button_shown.connect(_offer_respawn)
	_glass.struck.connect(smashed.emit)
	_respawn.pressed.connect(respawn_pressed.emit)
	_respawn.mouse_entered.connect(func() -> void: _death.hovered = true)
	_respawn.mouse_exited.connect(func() -> void: _death.hovered = false)
	get_viewport().size_changed.connect(_fit)
	Settings.changed.connect(_fit)
	_fit()


func _exit_tree() -> void:
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if has_menu():
		get_viewport().set_input_as_handled()
		_send_to_menu(event)
	elif _respawn.visible and (event.is_action_pressed("ui_accept") or event.is_action_pressed("interact")):
		get_viewport().set_input_as_handled()
		respawn_pressed.emit()


# --- Menus and pausing -------------------------------------------------------

func has_menu() -> bool:
	return menu.is_open or options.is_open


## Stops the game and puts it out of focus behind a menu, or lets it go on.
func pause(paused: bool) -> void:
	_wants_pause = paused
	for part: CanvasItem in _screen.get_children():
		if part not in [menu, options, _keyhole]:
			part.modulate.a = 0.0 if paused else 1.0
	if _backdrop_tween:
		_backdrop_tween.kill()
	_backdrop.visible = true
	_backdrop_copy.visible = true
	_backdrop_tween = create_tween()
	_backdrop_tween.tween_method(func(amount: float) -> void:
			_backdrop.material.set_shader_parameter(&"amount", amount),
			float(_backdrop.material.get_shader_parameter(&"amount")), 1.0 if paused else 0.0, BACKDROP_TIME)
	if paused:
		get_tree().paused = true
		return
	_backdrop_tween.tween_callback(func() -> void:
		_backdrop.visible = false
		_backdrop_copy.visible = false)
	# The key or click that closed the menu must not count in the game as well.
	for i in 2:
		await get_tree().physics_frame
	if is_inside_tree() and not _wants_pause:
		get_tree().paused = false


func _fit() -> void:
	var dots := Vector2i((Vector2(get_window().size) / DOT).ceil())
	PixelText.fit_screen(_screen, _picture, dots)
	# The window stretches the interface, but the big pixels must match those of the world.
	var unit := Vector2.ONE * DOT / get_viewport().get_final_transform().get_scale()
	_shards.size = dots
	_view.size = dots
	for picture: TextureRect in [_picture, _shard_picture]:
		picture.size = Vector2(dots)
		picture.scale = unit
	_respawn.position = _death.button_rect().position * unit
	_respawn.size = _death.button_rect().size * unit


## Passes input on, with positions in big pixels.
func _send_to_menu(event: InputEvent) -> void:
	var at := Vector2.ZERO
	var motion := Vector2.ZERO
	if event is InputEventMouse:
		at = event.position / _picture.scale
	if event is InputEventMouseMotion:
		motion = event.relative / _picture.scale
	if options.is_open:
		options.handle(event, at)
	else:
		menu.handle(event, at, motion)


## Updates the hand in the middle and the text in the bottom right corner.
func show_state(icon: HandIcon.Kind, text: String, crosshair: bool) -> void:
	_icon.kind = icon
	if _corner.text != text:
		_corner.text = text
	_crosshair.visible = crosshair and icon == HandIcon.Kind.NONE
	_meter.visible = not dialog.has_box() and not menu.is_open
	_keys.visible = not menu.is_open
	_make_room(_keys, _mic.room(false))
	_make_room(_corner, _mic.room(true))
	_make_room(pickups, _mic.room(true))
	# Messages about items stack up above whatever else is in the corner.
	pickups.lift = _corner.lift + (9.0 if text else 0.0)


## Moves something on the right edge out of the way of the microphone's bar.
func _make_room(part: Control, room: float) -> void:
	var right := -5.0 - room
	if part.offset_right != right:
		part.offset_left += right - part.offset_right
		part.offset_right = right


func show_ammo(shown: bool, loaded: int) -> void:
	_ammo.visible = shown
	_ammo.loaded = loaded
	_corner.lift = TEXT_LIFT if shown else 0.0


## Keeps the breathing bar in step with [param breathing] from now on.
func track_breathing(breathing: Breathing) -> void:
	_breath.breathing = breathing
	_mic.breathing = breathing


func show_keyhole(shown: bool) -> void:
	_keyhole.visible = shown


## Cracks the screen to fit the health level.
func show_health(level: Player.Health) -> void:
	_shard_picture.visible = true
	_glass.break_to(SHATTERED[level])
	# The red flares up with the blow and settles.
	create_tween().tween_method(_set_red, 0.45, REDNESS[level], 0.7).set_ease(Tween.EASE_OUT)


## Closes cracks again after the player has been treated.
func mend(level: Player.Health) -> void:
	_glass.mend_to(SHATTERED[level])
	var red: float = _shard_picture.material.get_shader_parameter(&"red")
	create_tween().tween_method(_set_red, red, REDNESS[level], 1.4)


## Freezes the picture and lets it fall to pieces, then offers to respawn. The enemy smashes it
## with a single blow.
func fall_apart(by_monster := false) -> void:
	var frame := get_viewport().get_texture().get_image()
	if not frame or frame.is_empty():
		frame = Image.create_empty(get_window().size.x, get_window().size.y, false, Image.FORMAT_RGB8)
	for part: CanvasItem in _screen.get_children():
		part.visible = false
		part.process_mode = Node.PROCESS_MODE_DISABLED
	mask.is_worn = false
	mask.visible = false
	mask.process_mode = Node.PROCESS_MODE_DISABLED
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_shard_picture.visible = true
	_shard_picture.material.set_shader_parameter(&"falling", true)
	_death.by_monster = by_monster
	_glass.fall(ImageTexture.create_from_image(frame), DOT, by_monster)


func _show_death() -> void:
	_death.visible = true
	_death.process_mode = Node.PROCESS_MODE_INHERIT
	_death.start()


func _offer_respawn() -> void:
	_respawn.visible = true
	_fit()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _set_red(amount: float) -> void:
	_shard_picture.material.set_shader_parameter(&"red", amount)
	_shard_picture.material.set_shader_parameter(&"hide_blood", Settings.hide_blood)


func add_key(design: LockDesign) -> void:
	var icon := TextureRect.new()
	icon.texture = design.symbol
	icon.modulate = design.color
	icon.custom_minimum_size = Vector2(13, 13)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_keys.add_child(icon)
