extends CanvasLayer
## Autoloaded as "Stage". Changes between the main menu and levels: the picture fades to black, a
## loading screen shows up, and then it fades into the new scene.

const TITLE := "scary game 3d"  ## Of the window.
const MAIN_MENU := "res://scenes/ui/main_menu.tscn"
const LEAST_TIME := 1.8  ## Seconds that the bar takes at the very least. Any less is only a flicker.
const SETTLE_FRAMES := 40  ## Shown behind the loading screen, so that nobody sees the first few stutter.

signal arrived

var is_busy := false

@onready var _black: ColorRect = $Black
@onready var _loading: LoadingScreen = $Loading


func _ready() -> void:
	get_window().title = TITLE
	visible = false


func go_to(scene: String, fade_out := 0.8, fade_in := 1.4) -> void:
	if is_busy:
		return
	is_busy = true
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_black.modulate.a = 0.0
	_loading.modulate.a = 0.0
	_loading.progress = 0.0
	await _fade(_black, 1.0, fade_out)
	ResourceLoader.load_threaded_request(scene)
	await _fade(_loading, 1.0, 0.3)
	var time := 0.0
	var loaded: Array[float] = [0.0]
	var status := ResourceLoader.THREAD_LOAD_IN_PROGRESS
	while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS or time < LEAST_TIME:
		await get_tree().process_frame
		time += get_process_delta_time()
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			status = ResourceLoader.load_threaded_get_status(scene, loaded)
		_loading.progress = minf(loaded[0], time / LEAST_TIME) * 0.9
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		get_tree().paused = false
		get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(scene))
	else:
		push_error("Could not load %s" % scene)
	for i in SETTLE_FRAMES:
		await get_tree().process_frame
		_loading.progress = lerpf(0.9, 1.0, (i + 1.0) / SETTLE_FRAMES)
	await _fade(_loading, 0.0, 0.35)
	is_busy = false
	arrived.emit()
	await _fade(_black, 0.0, fade_in)
	if not is_busy:
		visible = false


func _fade(part: CanvasItem, to: float, time: float) -> void:
	await create_tween().tween_property(part, "modulate:a", to, time).set_trans(Tween.TRANS_SINE).finished
