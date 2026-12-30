class_name RunSave
extends Node
## Keeps the run in a file while it is played: what was taken, opened and carried, who is still
## alive, and where the player is. There is one file for each of the slots in the main menu.
## Works in any level that is a scene of its own. Things that are not in the level any more
## (because it was changed) are skipped.

const SLOTS := 3
const OLD_FILE := "user://run.save"  ## From before there were slots.
const SECTION := "run"
const SAVE_EVERY := 5.0
const PICKUP_LAYER := 8
const DROPPED := "Dropped"  ## Things that were not in the level at first must not get the name of one that was.

static var slot := 1  ## The one that is being played.

var _player: Player
var _level: Node
var _things: Array[NodePath] = []  ## Everything that can be used up or taken, as the level was built.
var _coins: Array[NodePath] = []  ## Those of them that are coins,
var _items: Array[NodePath] = []  ## and that are anything else to take along.
var _place := Vector3.INF
var _turn := 0.0
var _timer := 0.0
var _played := 0.0  ## Seconds, without menus.
var _is_over := false  ## Nothing is saved any more until the level starts again.


static func file_of(which: int) -> String:
	return "user://run_%d.save" % which


## What the main menu shows about a slot: "level", "saved_at", "played" and "health". Empty if there is
## no run in it.
static func about(which: int) -> Dictionary:
	var file := ConfigFile.new()
	if file.load(file_of(which)) != OK or not file.has_section(SECTION):
		return {}
	return {"level": file.get_value(SECTION, "level", ""), "health": file.get_value(SECTION, "health", 0),
			"saved_at": file.get_value(SECTION, "saved_at", FileAccess.get_modified_time(file_of(which))),
			"played": file.get_value(SECTION, "played", 0.0)}


## The slots with a run in them, the latest one first.
static func used_slots() -> Array[int]:
	var used: Array[int] = []
	var times := {}
	for which in range(1, SLOTS + 1):
		var facts := about(which)
		if not facts.is_empty():
			used.append(which)
			times[which] = facts.saved_at
	used.sort_custom(func(a: int, b: int) -> bool: return times[a] > times[b])
	return used


static func clear(which: int) -> void:
	if FileAccess.file_exists(file_of(which)):
		DirAccess.remove_absolute(file_of(which))


## A run from before there were slots moves into the first one.
static func adopt_old_run() -> void:
	if FileAccess.file_exists(OLD_FILE) and not FileAccess.file_exists(file_of(1)):
		DirAccess.rename_absolute(OLD_FILE, file_of(1))


## How the file can be found in the Explorer, without the name of whoever uses the computer.
static func shown_path() -> String:
	var path := ProjectSettings.globalize_path(file_of(slot)).replace("/", "\\")
	var folder := OS.get_environment("APPDATA").replace("/", "\\")
	return path.replace(folder, "%APPDATA%") if folder else path


func begin(player: Player) -> void:
	_player = player
	_level = player.owner if player.owner else player.get_parent()
	if _level.scene_file_path.is_empty():
		_is_over = true
		return
	for node: Node in _level.find_children("*", "Node3D", true, false):
		if _is_thing(node):
			var path := _level.get_path_to(node)
			_things.append(path)
			if node is CoinPickup:
				_coins.append(path)
			elif not node is TextTrigger:
				_items.append(path)
	_load()
	check_collected()


## To be called whenever something has been picked up.
func check_collected() -> void:
	if _are_taken(_coins):
		AchievementManager.unlock("all_coins")
	if _are_taken(_items):
		AchievementManager.unlock("all_items")


func _are_taken(paths: Array[NodePath]) -> bool:
	return not paths.is_empty() and paths.all(func(path: NodePath) -> bool:
		var node := _level.get_node_or_null(path)
		return not node or node.is_queued_for_deletion())


func _is_thing(node: Node) -> bool:
	return node is TextTrigger or (node is Interactable and (node as Interactable).collision_layer == PICKUP_LAYER)


func _physics_process(delta: float) -> void:
	_timer += delta
	_played += delta
	if _timer >= SAVE_EVERY:
		save()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()


## Death takes the player back to where the level starts, but not what they have achieved.
func save_death() -> void:
	_place = Vector3.INF
	_write(0)
	_is_over = true


## Forgets the whole run.
func erase() -> void:
	_is_over = true
	clear(slot)


func save() -> void:
	_timer = 0.0
	if _is_over or not _player or _player.state == Player.State.DEAD:
		return
	if _player.state in [Player.State.WALK, Player.State.MENU] and _player.is_on_floor():
		_place = _player.global_position
		_turn = _player.rotation.y
	_write(_player.health)


func _write(health: int) -> void:
	if _is_over or not _level:
		return
	var file := ConfigFile.new()
	file.set_value(SECTION, "level", _level.scene_file_path)
	file.set_value(SECTION, "place", _place)
	file.set_value(SECTION, "turn", _turn)
	file.set_value(SECTION, "health", health)
	file.set_value(SECTION, "saved_at", int(Time.get_unix_time_from_system()))
	file.set_value(SECTION, "played", _played)
	file.set_value(SECTION, "carried", _player.describe())
	file.set_value(SECTION, "gone", _things.filter(func(path: NodePath) -> bool: return not _level.has_node(path)))
	var doors := {}
	for door: Door in get_tree().get_nodes_in_group(&"doors"):
		doors[_level.get_path_to(door)] = [door.locked, door.angle]
	file.set_value(SECTION, "doors", doors)
	var planks := {}
	for boards: Planks in get_tree().get_nodes_in_group(&"planks"):
		planks[_level.get_path_to(boards)] = boards.loose
	file.set_value(SECTION, "planks", planks)
	var eaten := []
	for talker: Talker in get_tree().get_nodes_in_group(&"prey"):
		if talker.fate != Talker.Fate.ALIVE:
			eaten.append(_level.get_path_to(talker))
	file.set_value(SECTION, "eaten", eaten)
	# Things that were not there at first: a light that was swapped, or a hat that fell off.
	var dropped := []
	for node: Node in _level.find_children("*", "Interactable", true, false):
		if _is_thing(node) and node.scene_file_path and not node.is_queued_for_deletion() \
				and _level.get_path_to(node) not in _things:
			dropped.append([node.scene_file_path, (node as Node3D).global_transform])
	file.set_value(SECTION, "dropped", dropped)
	file.save(file_of(slot))


func _load() -> void:
	var file := ConfigFile.new()
	if file.load(file_of(slot)) != OK or file.get_value(SECTION, "level", "") != _level.scene_file_path:
		return
	for path: NodePath in file.get_value(SECTION, "gone", []):
		if _level.has_node(path):
			_level.get_node(path).free()
	var doors: Dictionary = file.get_value(SECTION, "doors", {})
	for path: NodePath in doors:
		var door := _level.get_node_or_null(path) as Door
		if door:
			door.restore(doors[path][0], doors[path][1])
	var planks: Dictionary = file.get_value(SECTION, "planks", {})
	for path: NodePath in planks:
		var boards := _level.get_node_or_null(path) as Planks
		if boards:
			boards.restore(planks[path])
	for path: NodePath in file.get_value(SECTION, "eaten", []):
		var talker := _level.get_node_or_null(path) as Talker
		if talker:
			talker.vanish()
	for thing: Array in file.get_value(SECTION, "dropped", []):
		if ResourceLoader.exists(thing[0]):
			var node: Node3D = load(thing[0]).instantiate()
			node.name = DROPPED
			_level.add_child(node)
			node.global_transform = thing[1]
	_player.restore(file.get_value(SECTION, "carried", {}), file.get_value(SECTION, "health", 0))
	_played = file.get_value(SECTION, "played", 0.0)
	_place = file.get_value(SECTION, "place", Vector3.INF)
	_turn = file.get_value(SECTION, "turn", 0.0)
	if _place.is_finite():
		_player.global_position = _place + Vector3.UP * 0.02
		_player.rotation.y = _turn
