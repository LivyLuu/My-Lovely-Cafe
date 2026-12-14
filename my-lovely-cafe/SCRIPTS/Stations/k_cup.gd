@tool
extends MeshInstance3D

@onready var snap_zone: XRToolsSnapZone = $SnapZone
@export var root_node: RigidBody3D

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.
	

func _on_snap_zone_has_picked_up(what: Variant) -> void:
	root_node.add_to_group("k_cup_combined")
	what.set_collision_layer_value(17, false)
	print("is a full k cup!")
	

func _on_snap_zone_has_dropped() -> void:
	root_node.remove_from_group("k_cup_combined")
	print("is partial k cup")


func _on_k_cup_grabbed(pickable: Variant, by: Variant) -> void:
	what.set_collision_layer_value(17, true)
