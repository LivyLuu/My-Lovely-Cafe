@tool
extends Node3D

#drag and drop for other npcs
@export var vision_area: Area3D 
@export var look_at_modifier: LookAtModifier3D

# ~~~~~~ WHEN TOGGLED ON REVEAL OTHER SETTINGS ! ~~~~~~~~
@export var rotate_on_root := false:
	set(value):
		rotate_on_root = value
		notify_property_list_changed() # Tells the Inspector to refresh
		
@export var rotate_node: Node3D

# collect it on ready !
@onready var vision_collider: Area3D = vision_area
@onready var look_at_modifier_3d: LookAtModifier3D = look_at_modifier


func _validate_property(property: Dictionary) -> void:
	# property.name must match the variable's name exactly
	if property.name == "rotate_node":
		if rotate_on_root:
			# Explicitly ensure it resets to visible default settings
			property.usage = PROPERTY_USAGE_DEFAULT
		else:
			# Hide it completely from the editor (the value is still saved)
			property.usage = PROPERTY_USAGE_NO_EDITOR
	elif property.name == "look_at_modifier" and rotate_on_root:
		# rotating on root doesn't use the skeleton modifier, so hide its slot
		property.usage = PROPERTY_USAGE_NO_EDITOR

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	# @tool scripts also run in the editor: only hook up the vision area in the game
	if Engine.is_editor_hint():
		return
	vision_collider.body_entered.connect(_on_body_entered)
	vision_collider.body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player_body"):
		# only the skeleton (LookAtModifier3D) mode uses the modifier, and only if one is assigned
		if not rotate_on_root and look_at_modifier_3d:
			look_at_modifier_3d.target_node = get_tree().get_first_node_in_group("player_face").get_path()

func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player_body"):
		if not rotate_on_root and look_at_modifier_3d:
			look_at_modifier_3d.target_node = NodePath()
