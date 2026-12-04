extends Node3D

#drag and drop for other npcs
@export var vision_area: Area3D 
@export var look_at_modifier: LookAtModifier3D

# collect it on ready !
@onready var vision_collider: Area3D = vision_area
@onready var look_at_modifier_3d: LookAtModifier3D = look_at_modifier

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass


func _on_check_player_timer_timeout() -> void:
	var player = get_tree().get_first_node_in_group("player_body")
	var bodies = vision_collider.get_overlapping_bodies()
	if player in bodies:
		look_at_modifier_3d.target_node = player.get_path()
	else:
		look_at_modifier_3d.target_node = ""
	pass
