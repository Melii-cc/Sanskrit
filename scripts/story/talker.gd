class_name Talker
extends Interactable
## Somebody to talk to. He turns his head to whoever comes close, and all of himself to whoever
## he talks to. After a talk, the enemy comes to eat him. And while he hunts the player, he always takes
## whoever is easier to get.

enum Fate { ALIVE, HELD, DEAD, EATEN }

const LOOK_RANGE := 5.0
const HEAD_TURN := 1.1  ## Radians to each side.
const BODY_TURN := 4.0  ## Radians per second.

@export var dialog: Dialog
## The enemy only goes for him without being on the hunt once the player has talked to him.
@export var can_be_eaten := true

const HAT := preload("res://scenes/items/hat.tscn")
const LURE_DELAY := 5.0  ## Seconds after a talk until the enemy gets curious.

var _time := randf() * 10.0
var fate := Fate.ALIVE
var has_talked := false
var lift := 0.0  ## How far up the enemy holds him, from 0 to 1,
var near := 0.0  ## and how close to his mouth.

var _holder: Node3D  ## The enemy, once he has got hold of him.
var _lure := INF
var _fear := 0.0
var _threat := Vector3.ZERO
var _parts: Array = []  ## What is left to eat, in that order.
var _rest: Array[Vector3] = []  ## Where the pieces of the next part belong while they are pulled at.
var _step := 0.0  ## How much he is stepping around, from 0 to 1.

@onready var _body: Node3D = $Model
@onready var _head: Node3D = $Model/Head
@onready var _legs: Array[Node3D] = [$Model/LegLeft, $Model/LegRight]


func _ready() -> void:
	add_to_group(&"prey")
	_parts = [[$Model/ArmLeft, $Model/HandLeft], [$Model/ArmRight, $Model/HandRight],
			[_legs[0]], [_legs[1]], [_head], [$Model/Body, $Model/Scarf]]


func can_interact(_player: Player) -> bool:
	return dialog != null and fate == Fate.ALIVE and _fear == 0.0


func interact(player: Player) -> void:
	has_talked = true
	_lure = LURE_DELAY
	player.talk(dialog, self)


func face_position() -> Vector3:
	return _head.global_position


func _process(delta: float) -> void:
	_time += delta
	if fate == Fate.HELD:
		_struggle(delta)
	if fate != Fate.ALIVE:
		return
	_body.rotation.z = sin(_time * 0.9) * 0.012
	var player: Player = get_tree().get_first_node_in_group(&"player")
	var is_near := player and player.global_position.distance_to(global_position) < LOOK_RANGE
	var way := to_local(player.global_position) if is_near else Vector3.FORWARD
	var angle := atan2(-way.x, -way.z)

	# He stays turned until the player has left.
	var goal := _body.rotation.y
	if not is_near:
		goal = 0.0
		_attract(delta)
	elif player.is_talking_to(self):
		goal = angle
	else:
		_attract(delta)
	if _fear > 0.0:
		_fear = maxf(_fear - delta, 0.0)
		var from := to_local(_threat)
		angle = atan2(-from.x, -from.z)
		goal = angle
		is_near = true
		_body.rotation.z += sin(_time * 47.0) * 0.02
	var left := angle_difference(_body.rotation.y, goal)
	_body.rotation.y += clampf(left * minf(delta * 7.0, 1.0), -BODY_TURN * delta, BODY_TURN * delta)
	_step = lerpf(_step, clampf(absf(left) * 2.0, 0.0, 1.0), minf(delta * 10.0, 1.0))
	for i in _legs.size():
		_legs[i].position.y = 0.33 + maxf(sin(_time * 13.0 + i * PI), 0.0) * 0.06 * _step

	var turn := clampf(angle_difference(_body.rotation.y, angle), -HEAD_TURN, HEAD_TURN) if is_near else 0.0
	_head.rotation.y = lerp_angle(_head.rotation.y, turn, minf(delta * 3.0, 1.0))


# --- Being eaten -------------------------------------------------------------

## Whether the enemy wants him. [param on_the_hunt] is for when he is after the player: then
## nothing protects anyone who is easier to catch.
func is_prey(on_the_hunt := false) -> bool:
	if fate == Fate.ALIVE:
		var player: Player = get_tree().get_first_node_in_group(&"player")
		return can_be_eaten and (on_the_hunt or (has_talked and not (player and player.is_talking_to(self))))
	return fate == Fate.DEAD and not on_the_hunt


## Where to go to eat him.
func meal_point() -> Vector3:
	return global_position if fate in [Fate.ALIVE, Fate.HELD] else meal_spot()


## The voices were loud enough for the enemy to come and have a look, a little later.
func _attract(delta: float) -> void:
	if _lure == INF:
		return
	_lure -= delta
	if _lure <= 0.0:
		_lure = INF
		var grid: PatrolGrid = get_tree().get_first_node_in_group(&"patrol_grid")
		if can_be_eaten and grid and grid.tile_at(global_position) >= 0:
			grid.forget(grid.tile_at(global_position))


## The enemy is coming for him.
func fear(from: Vector3) -> void:
	if fate == Fate.ALIVE and from.distance_to(global_position) < LOOK_RANGE:
		_fear = 0.5
		_threat = from
		var player: Player = get_tree().get_first_node_in_group(&"player")
		if player and player.is_talking_to(self):
			player.break_off_talk()


func seize(holder: Node3D) -> void:
	fate = Fate.HELD
	_holder = holder
	$Collision.disabled = true


## Hangs in the enemy's hands, face to face with him, and kicks.
func _struggle(delta: float) -> void:
	var speed := minf(delta * 9.0, 1.0)
	var goal := _holder.to_global(Vector3(0.0, 0.25 + lift * 0.38, -0.8 - lift * 0.05 + near * 0.38))
	_body.global_position = _body.global_position.lerp(goal, speed)
	var facing := _holder.global_rotation.y + PI
	_body.global_rotation.y = lerp_angle(_body.global_rotation.y, facing, speed)
	_body.rotation.z = sin(_time * 19.0) * 0.07
	_head.rotation = Vector3(0.25, sin(_time * 15.0) * 0.4, 0.0)
	for i in _legs.size():
		_legs[i].rotation.x = sin(_time * 17.0 + i * PI) * 0.5
		var arm: Node3D = _parts[i][0]
		arm.rotation.x = sin(_time * 21.0 + i * PI) * 0.35


## Whatever happens, once the enemy has touched him it is over.
func let_go() -> void:
	if fate == Fate.HELD:
		die()


## Bitten. The hat flies off and he drops to the floor in front of the enemy.
func die() -> void:
	fate = Fate.DEAD
	var neck := _head.global_position
	Ketchup.burst(self, neck, 60, 4.2)
	var forward := -_holder.global_basis.z
	var right := _holder.global_basis.x
	var middle := _holder.global_position + forward * Stalker.MEAL_REACH
	middle.y = global_position.y
	_lose_hat(middle - forward * 0.1 - right * 1.35)
	# On his back, across the enemy's way.
	var lying := Transform3D(Basis(right.cross(Vector3.DOWN), right, Vector3.DOWN),
			middle - right * 0.9 + Vector3.UP * 0.14)
	var fall := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_interval(0.25)
	fall.tween_property(_body, "global_transform", lying, 0.45)
	fall.tween_callback(func() -> void:
		Ketchup.puddle(self, middle, 0.75)
		Ketchup.burst(self, middle + Vector3.UP * 0.2, 24)
		Sounds.play(&"step", middle, 0.8, false))
	for part: Array in _parts:
		if part[0] == _legs[0] or part[0] == _legs[1]:
			create_tween().tween_property(part[0], "rotation:z", randf_range(-0.35, 0.35), 0.5)
		create_tween().tween_property(part[0], "rotation:x", randf_range(-0.2, 0.2), 0.5)


## It lands on the floor, where the player can take it.
func _lose_hat(to: Vector3) -> void:
	var crown: Node3D = $Model/Head/Crown
	if not crown.visible:
		return
	var hat: Node3D = HAT.instantiate()
	get_parent().add_child(hat)
	hat.global_transform = $Model/Head/Brim.global_transform
	for piece: Node3D in [crown, $Model/Head/Brim]:
		piece.hide()
	var flight := hat.create_tween()
	flight.tween_property(hat, "global_position", hat.global_position.lerp(to, 0.5) + Vector3.UP * 0.7, 0.3)
	flight.tween_property(hat, "global_position", to, 0.4).set_ease(Tween.EASE_IN)
	flight.tween_property(hat, "global_position", to + Vector3.UP * 0.07, 0.08)
	flight.tween_property(hat, "global_position", to, 0.08)
	hat.create_tween().tween_property(hat, "global_rotation", Vector3(0.0, 5.4, 0.0), 0.7)


## The enemy pulls at the next part. [param amount] runs up to 1, when it is about to come off.
func strain(towards: Vector3, amount: float) -> void:
	var part: Array = _parts[0]
	if _rest.is_empty():
		for piece: Node3D in part:
			_rest.append(piece.global_position)
	for i in part.size():
		var way := (towards - _rest[i]).limit_length(0.3)
		part[i].global_position = _rest[i] + way * amount + Vector3(sin(_time * 61.0), 0.0, sin(_time * 53.0)) * 0.012 * amount


## A part comes off. Returns it, for the enemy to eat. Without any parts left, that was him.
func tear_off() -> Node3D:
	var part: Array = _parts.pop_front()
	_rest.clear()
	var morsel := Node3D.new()
	add_child(morsel)
	morsel.global_position = part[0].global_position
	Ketchup.burst(self, morsel.global_position, 34, 3.4)
	for piece: Node3D in part:
		piece.reparent(morsel)
	if _parts.is_empty():
		fate = Fate.EATEN
	return morsel


## He is not here any more, and has not been for a while.
func vanish() -> void:
	fate = Fate.EATEN
	_body.hide()
	$Collision.disabled = true
	Ketchup.puddle(self, global_position, 0.75)


## Where he lies, or lay.
func meal_spot() -> Vector3:
	var at := _body.to_global(Vector3.UP * 0.9)
	return Vector3(at.x, global_position.y, at.z)
