extends Node
## Remembers achievements in a file that the game launcher reads. Autoload "AchievementManager".
## AchievementManager.unlock("beat_demo") can be called from anywhere, as often as you like.
##
## achievements/manifest.json lists what there is to unlock. It is written by hand, for the launcher and the pop-up.
## Its pictures lie next to it.
## achievements/progress.json lists what has been unlocked. It is written here.

signal unlocked(achievement_id: String)

const FOLDER := "achievements"
const MANIFEST := "res://achievements/manifest.json"  ## The one inside of the game, wherever that is.
const PROGRESS := "progress.json"
const RESET_KEY := KEY_F9  ## Forgets all achievements. Only in debug builds.


var _popup := AchievementPopup.new()


func _ready() -> void:
	add_child(_popup)
	process_mode = Node.PROCESS_MODE_ALWAYS  # The reset key works in the pause menu too.
	set_process_unhandled_key_input(OS.is_debug_build())


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key.pressed and not key.echo and key.keycode == RESET_KEY:
		reset()


## Does nothing if it has been unlocked before.
func unlock(achievement_id: String) -> void:
	var progress := _read()
	var list: Dictionary = progress["unlocked"]
	if achievement_id.is_empty() or list.has(achievement_id):
		return
	list[achievement_id] = Time.get_datetime_string_from_system(true) + "Z"
	if _write(progress):
		_announce(achievement_id)
		unlocked.emit(achievement_id)


func is_unlocked(achievement_id: String) -> bool:
	return (_read()["unlocked"] as Dictionary).has(achievement_id)


## Forgets all achievements.
func reset() -> void:
	if _write({"unlocked": {}}):
		print("Achievements have been reset")


## In the project while working on the game, next to the .exe once it is exported.
func folder() -> String:
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://").path_join(FOLDER)
	return OS.get_executable_path().get_base_dir().path_join(FOLDER)


func _announce(achievement_id: String) -> void:
	var manifest := load(MANIFEST) as JSON
	for entry: Dictionary in manifest.data["achievements"]:
		if entry["id"] == achievement_id:
			_popup.announce(entry["name"], load(MANIFEST.get_base_dir().path_join(entry["icon"])))
			return
	push_warning("%s is not in %s, so nothing pops up" % [achievement_id, MANIFEST])


func _read() -> Dictionary:
	var path := folder().path_join(PROGRESS)
	if FileAccess.file_exists(path):
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Dictionary \
				and (json.data as Dictionary).get("unlocked") is Dictionary:
			return json.data
		push_warning("%s can't be read. It is kept as %s.broken" % [path, PROGRESS])
		DirAccess.rename_absolute(path, path + ".broken")
	return {"unlocked": {}}


func _write(progress: Dictionary) -> bool:
	var path := folder().path_join(PROGRESS)
	DirAccess.make_dir_recursive_absolute(folder())
	# Written next to it first, so that the launcher never finds half a file.
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not file:
		push_error("Achievements can't be saved to %s: %s" % [path, error_string(FileAccess.get_open_error())])
		return false
	file.store_string(JSON.stringify(progress, "  ", false) + "\n")
	file.close()
	var error := DirAccess.rename_absolute(path + ".tmp", path)
	if error:
		push_error("Achievements can't be saved to %s: %s" % [path, error_string(error)])
	return error == OK
