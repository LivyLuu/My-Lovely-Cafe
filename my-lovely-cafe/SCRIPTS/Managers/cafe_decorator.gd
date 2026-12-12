@tool
class_name HouseDecorator
extends Node3D

@onready var ceiling_lights:= get_tree().get_first_node_in_group("ceiling_decor") as MeshInstance3D
@export var object_to_outline: MeshInstance3D 
		
@export var is_display_house: bool = false:
	set(value):
		is_display_house = value
		_update_display()   # runs every time the checkbox changes

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	_update_display()

func _display_house_enabled() -> void:
	if ceiling_lights:
		ceiling_lights.hide()

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
	
func _update_display() -> void:
	if not is_node_ready():
		return
	for node in get_tree().get_nodes_in_group("ceiling_decor"):
		if is_display_house:
			node.hide()   # display house: hide every mesh in the group
		else:
			node.show()   # normal house: show them all again
