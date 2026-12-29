extends Node
## Autoloaded as "Settings". What the player has chosen in the settings menu, kept in a file.

signal changed

enum Strength { VERY_LOW, LOW, NORMAL, HIGH }
enum Vision { NORMAL, PROTANOPIA, DEUTERANOPIA, TRITANOPIA, ACHROMATOPSIA }

const FILE := "user://settings.cfg"
const SECTION := "settings"
const NAMES: Array[StringName] = [&"fullscreen", &"hide_blood", &"shadows", &"pixel_filter", &"pixel_strength", &"vision",
		&"volume", &"music", &"ambience", &"effects"]
const PIXEL_SIZES: Array[float] = [1.0, 2.0, 3.0, 13.0]  ## By strength, see ps2_filter.gdshader.
const LEVELS: Array[int] = [40, 24, 16, 7]
const BUSES := {&"volume": &"Master", &"music": &"Music", &"ambience": &"Ambience", &"effects": &"SFX"}
const HAD_SHADOW := &"had_shadow"  ## Marks lights whose shadow has been turned off here.

var fullscreen := false
var hide_blood := false
var shadows := true
var pixel_filter := true
var pixel_strength := Strength.NORMAL
var vision := Vision.NORMAL
## Volumes run from 0 to 1.
var volume := 1.0
var music := 1.0
var ambience := 1.0
var effects := 1.0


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


func _apply() -> void:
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


## Sets up the filter over the world.
func dress_filter(filter: ShaderMaterial) -> void:
	var size := PIXEL_SIZES[pixel_strength] if pixel_filter else 0.0
	filter.set_shader_parameter(&"pixel_size", size)
	filter.set_shader_parameter(&"levels", LEVELS[pixel_strength] if pixel_filter else 0)
	# Glass draws its dots on the same pixel grid as the filter.
	RenderingServer.global_shader_parameter_set(&"filter_pixel_size", size)
