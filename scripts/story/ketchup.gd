class_name Ketchup
## The red stuff that comes out of people when the enemy eats them.

const COLOR := Color(0.75, 0.02, 0.01)
const DROP_TIME := 1.4

static var _material: StandardMaterial3D


static func material() -> StandardMaterial3D:
	if not _material:
		_material = StandardMaterial3D.new()
		_material.albedo_color = COLOR
		_material.roughness = 0.25
		# A faint glow of its own, or it would be black at night.
		_material.emission_enabled = true
		_material.emission = COLOR
		_material.emission_energy_multiplier = 0.35
	return _material


## Blocky drops that fly out from a point.
static func burst(parent: Node3D, at: Vector3, amount: int, force := 2.6) -> void:
	var drop := BoxMesh.new()
	drop.size = Vector3.ONE * 0.045
	drop.material = material()
	var drops := CPUParticles3D.new()
	drops.mesh = drop
	drops.amount = amount
	drops.lifetime = DROP_TIME
	drops.one_shot = true
	drops.explosiveness = 0.92
	drops.direction = Vector3.UP
	drops.spread = 75.0
	drops.initial_velocity_min = force * 0.3
	drops.initial_velocity_max = force
	drops.gravity = Vector3.DOWN * 9.8
	drops.scale_amount_min = 0.5
	drops.scale_amount_max = 1.5
	parent.add_child(drops)
	drops.global_position = at
	drops.finished.connect(drops.queue_free)
	drops.emitting = true


## A puddle that spreads over the floor.
static func puddle(parent: Node3D, at: Vector3, radius: float) -> void:
	for i in 9:
		var blob := CylinderMesh.new()
		blob.height = 0.008
		blob.radial_segments = 7
		blob.rings = 1
		var width := radius * (0.62 if i == 0 else randf_range(0.14, 0.42))
		blob.top_radius = width
		blob.bottom_radius = width
		blob.material = material()
		var mesh := MeshInstance3D.new()
		mesh.mesh = blob
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mesh)
		var away := Vector2.from_angle(i * 0.8 + randf() * 0.5) * (0.0 if i == 0 else randf_range(0.55, 1.0) * radius)
		mesh.global_position = at + Vector3(away.x, 0.006 + i * 0.001, away.y)
		mesh.rotation.y = randf() * TAU
		mesh.scale = Vector3(0.05, 1.0, 0.05)
		mesh.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC) \
				.tween_property(mesh, "scale", Vector3.ONE, randf_range(2.0, 5.0))


## Where it comes from.
static func bottle(parent: Node3D, at: Vector3) -> void:
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.85, 0.83, 0.78)
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = at + Vector3.UP * 0.045
	root.rotation = Vector3(PI * 0.5, 0.7, 0.0)
	for part: Array in [[0.045, 0.17, 0.0, material()], [0.047, 0.06, 0.0, white], [0.02, 0.05, 0.11, white]]:
		var shape := CylinderMesh.new()
		shape.top_radius = part[0]
		shape.bottom_radius = part[0]
		shape.height = part[1]
		shape.radial_segments = 8
		shape.rings = 1
		shape.material = part[3]
		var mesh := MeshInstance3D.new()
		mesh.mesh = shape
		mesh.position.y = part[2]
		root.add_child(mesh)
