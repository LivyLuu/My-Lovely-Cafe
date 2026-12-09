extends Node3D

#drag and drop for other npcs
@export var vision_area: Area3D 
@export var look_at_modifier: LookAtModifier3D

# collect it on ready !
@onready var vision_collider: Area3D = vision_area
@onready var look_at_modifier_3d: LookAtModifier3D = look_at_modifier

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	vision_collider.body_entered.connect(_on_body_entered)
	vision_collider.body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player_body"):
		look_at_modifier_3d.target_node = get_tree().get_first_node_in_group("player_face").get_path()

func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player_body"):
		look_at_modifier_3d.target_node = NodePath()
