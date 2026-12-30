extends Node
## Autoloaded as "Settings". What the player has chosen in the settings menu, kept in a file.

signal changed

enum Strength { VERY_LOW, LOW, NORMAL, HIGH }
enum Vision { NORMAL, PROTANOPIA, DEUTERANOPIA, TRITANOPIA, ACHROMATOPSIA }

const FILE := "user://settings.cfg"
const SECTION := "settings"
const NAMES: Array[StringName] = [&"fullscreen", &"hide_blood", &"shadows", &"pixel_filter", &"pixel_strength", &"vision", &"plain_font",
		&"volume", &"music", &"ambience", &"effects", &"microphone", &"speakers"]
const WORLD_SCALES: Array[Vector2i] = [Vector2i(1, 3), Vector2i(1, 2), Vector2i(2, 3)]  ## See _world_scale().
const LIGHT_GRID := 8  ## Godot leaves out lamps on the edges of pictures whose size isn't a multiple of this.
const PIXEL_SIZES: Array[float] = [1.0, 2.0, 3.0, 13.0]  ## By strength, see ps2_filter.gdshader.
const LEVELS: Array[int] = [40, 24, 16, 7]
const BUSES := {&"volume": &"Master", &"music": &"Music", &"ambience": &"Ambience", &"effects": &"SFX"}
const DEFAULT_DEVICE := "Default"  ## Whatever the system uses.
const LIKED_MICROPHONE := "WO Mic"  ## Used if there is one, until another is chosen.
const HAD_SHADOW := &"had_shadow"  ## Marks lights whose shadow has been turned off here.

var fullscreen := false
var hide_blood := false
var shadows := true
var pixel_filter := true
var pixel_strength := Strength.NORMAL
var vision := Vision.NORMAL
var plain_font := false  ## Plain letters instead of pixelated ones, which are easier to read with dyslexia.
## Volumes run from 0 to 1.
var volume := 1.0
var music := 1.0
var ambience := 1.0
var effects := 1.0
## Names of sound devices. An empty name means that nothing has been chosen yet.
var microphone := ""
var speakers := ""


func _ready() -> void:
	var file := ConfigFile.new()
	if file.load(FILE) == OK:
		for setting in NAMES:
			var value: Variant = file.get_value(SECTION, setting, get(setting))
			if typeof(value) == typeof(get(setting)):
				set(setting, value)
		pixel_strength = clampi(pixel_strength, 0, Strength.size() - 1) as Strength
		vision = clampi(vision, 0, Vision.size() - 1) as Vision
	get_tree().node_added.connect(_meet)
	_apply()


## Changes one setting by name, right away and for good.
func change(setting: StringName, value: Variant) -> void:
	if get(setting) == value:
		return
	set(setting, value)
	_apply()
	var file := ConfigFile.new()
	for each in NAMES:
		file.set_value(SECTION, each, get(each))
	file.save(FILE)
	changed.emit()


## All devices to choose from. [param setting] is "microphone" or "speakers".
func devices(setting: StringName) -> Array[String]:
	var found: Array[String] = []
	found.assign(AudioServer.get_input_device_list() if setting == &"microphone" else AudioServer.get_output_device_list())
	if DEFAULT_DEVICE not in found:
		found.push_front(DEFAULT_DEVICE)
	return found


## The one that is really used. A chosen device that is not plugged in right now is kept in mind.
func device(setting: StringName) -> String:
	var found := devices(setting)
	var wanted: String = get(setting)
	if wanted in found:
		return wanted
	if setting == &"microphone" and wanted.is_empty():
		for name_found in found:
			if name_found.containsn(LIKED_MICROPHONE):
				return name_found
	return DEFAULT_DEVICE


func _apply() -> void:
	if speakers and AudioServer.output_device != device(&"speakers"):
		AudioServer.output_device = device(&"speakers")
	Palette.use(vision)
	_fill_screen()
	RenderingServer.global_shader_parameter_set(&"color_vision", int(vision))
	for setting: StringName in BUSES:
		var bus := AudioServer.get_bus_index(BUSES[setting])
		var level: float = get(setting)
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(level, 0.0001)))
		AudioServer.set_bus_mute(bus, level < 0.005)
	get_tree().set_group(Ketchup.GROUP, &"visible", not hide_blood)
	for light: Light3D in get_tree().root.find_children("*", "Light3D", true, false):
		_shade(light)


func _fill_screen() -> void:
	var window := get_window()
	var is_full := window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	if fullscreen != is_full:
		window.mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED


func _meet(node: Node) -> void:
	if node is Light3D and not shadows:
		_shade(node)


func _shade(light: Light3D) -> void:
	if not shadows and light.shadow_enabled:
		light.shadow_enabled = false
		light.set_meta(HAD_SHADOW, true)
	elif shadows and light.has_meta(HAD_SHADOW):
		light.shadow_enabled = true
		light.remove_meta(HAD_SHADOW)


## Each big pixel only has one colour, so the world doesn't have to be drawn in full size. This is the
## smallest share of the screen's width and height that still fits the big pixels exactly.
func _world_scale(screen: Vector2i, size: float) -> float:
	if size > 0.0:
		for part: Vector2i in WORLD_SCALES:
			var grid := Vector2i(LIGHT_GRID, LIGHT_GRID) * part.y
			if (screen * part.x) % grid == Vector2i.ZERO and int(size * 2.0) * part.x % part.y == 0:
				return float(part.x) / part.y
	return 1.0


## Sets up the filter over the world. Has to be called again when the size of the window has changed.
func dress_filter(filter: ShaderMaterial) -> void:
	var size := PIXEL_SIZES[pixel_strength] if pixel_filter else 0.0
	var world := get_tree().root
	var share := _world_scale(world.size, size)
	world.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST if share < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	world.scaling_3d_scale = share
	size *= share
	filter.set_shader_parameter(&"pixel_size", size)
	filter.set_shader_parameter(&"levels", LEVELS[pixel_strength] if pixel_filter else 0)
	# Glass draws its dots on the same pixel grid as the filter.
	RenderingServer.global_shader_parameter_set(&"filter_pixel_size", size)
