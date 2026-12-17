@tool
class_name XRToolsTeleportArea
extends Area3D

signal pointer_event(event)   # XR Tools looks for exactly this name


## Target node
@export var target : Node3D
@export var player_body_imported: XRToolsPlayerBody

# Add support for is_xr_class on XRTools classes
func is_xr_class(xr_name:  String) -> bool:
	return xr_name == "XRToolsTeleportArea"


# Called when the node enters the scene tree for the first time.
func _ready():
	# Handle body entered
	body_entered.connect(_on_body_entered)
	pointer_event.connect(_on_pointer_event)


# Handle body entering area
func _on_body_entered(body : Node3D) -> void:
	# Test if the body is the player
	var player_body := body as XRToolsPlayerBody
	if not player_body:
		return

	# Teleport the player
	player_body.teleport(target.global_transform)

func _on_pointer_event(event: XRToolsPointerEvent) -> void:
	# Teleport the player
	print("Teleporter received a click!")
	player_body_imported.teleport(target.global_transform)
