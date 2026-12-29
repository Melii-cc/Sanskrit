class_name Viewmodel
## Helper for things held in front of the camera: arms, lights and weapons.

const RENDER_LAYER := 2  ## The flashlight beam skips this layer, so it doesn't light the hands.
const CLIP_SCALE := 0.2

static var _prepared := {}


## Makes every mesh under [param root] draw in front of walls instead of poking into them.
static func prepare(root: Node) -> void:
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		mesh.layers = RENDER_LAYER
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.material_override = _in_front(mesh.get_active_material(0))


static func _in_front(material: Material) -> Material:
	if material in _prepared:
		return _prepared[material]
	var copy := material.duplicate() as Material
	if copy is StandardMaterial3D:
		copy.use_z_clip_scale = true
		copy.z_clip_scale = CLIP_SCALE
	elif copy is ShaderMaterial:
		copy.set_shader_parameter(&"z_clip", CLIP_SCALE)
	_prepared[material] = copy
	_prepared[copy] = copy
	return copy
