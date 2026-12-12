@tool
extends Node3D
class_name SkyBox

## The sky's color, used when no image is set.
@export var color: Color = Color("#000000"):
	set(value):
		color = value
		_apply()
## Optional: drag an image (png / jpg) here to use it instead of the color.
## Drop it HERE, not in the material's Albedo Texture: this script sets that one.
@export var texture: Texture2D:
	set(value):
		texture = value
		_apply()
@export var sky_dome_object: MeshInstance3D:
	set(value):
		sky_dome_object = value
		_apply()

func _ready() -> void:
	_apply()

func _apply() -> void:
	if not is_node_ready() or sky_dome_object == null:
		return   # still loading, or nothing dragged in yet
	var mat := sky_dome_object.get_surface_override_material(0) as ShaderMaterial
	if mat == null:
		return
	# The shader shows color x image, so send white when there's an image: then the image shows
	# exactly as it is. No image: the plain color.
	# With an image the alpha is 0 too. The sky orb's opaque shader never reads that alpha, so it
	# changes nothing you can see. The RGB must stay white: black x image = a black sky.
	if texture:
		mat.set_shader_parameter("base_color", Color(1.0, 1.0, 1.0, 0.0))
	else:
		mat.set_shader_parameter("base_color", color)
	mat.set_shader_parameter("albedo_texture", texture) # empty = just the color
