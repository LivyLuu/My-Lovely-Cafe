@tool
extends Marker3D

@export var arrow_on: bool = true:
	set(value):
		arrow_on = value
		if is_instance_valid(arrow_ui):
			arrow_ui.visible = value

@export var arrow_ui: MeshInstance3D
