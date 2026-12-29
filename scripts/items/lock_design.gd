@tool
class_name LockDesign
extends Resource
## A symbol shared by one key and every door it opens. To add a new one, duplicate a file
## in res://designs, then change its name, symbol and colour.

@export var name := "Moon"
@export var symbol: Texture2D
@export var color := Color.WHITE

var _material: StandardMaterial3D


func emblem_material() -> StandardMaterial3D:
	if not _material:
		_material = StandardMaterial3D.new()
		_material.albedo_texture = symbol
		_material.albedo_color = color
		_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		# A faint glow keeps the symbol readable in dark rooms.
		_material.emission_enabled = true
		_material.emission = color
		_material.emission_energy_multiplier = 0.12
	return _material
