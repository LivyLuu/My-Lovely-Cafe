extends Node
class_name HoverHighlight

@export var highlight_mesh: MeshInstance3D
@export var highlight_color: Color = Color.WHITE

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	highlight_mesh.get_surface_override_material(0).next_pass.set_shader_parameter("outline_color", highlight_color)


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
