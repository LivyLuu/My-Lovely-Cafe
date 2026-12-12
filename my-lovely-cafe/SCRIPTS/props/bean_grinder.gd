extends MeshInstance3D

@export var times_spun_this_pickup: int = 0
var is_picked_up: bool = false
var spin_count: int = 0

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.
	
# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func _on_bean_grinder_picked_up(pickable: Variant) -> void:
	is_picked_up = true
	times_spun_this_pickup = spin_count

func _on_bean_grinder_released(pickable: Variant, by: Variant) -> void:
	is_picked_up = false
	times_spun_this_pickup = 0
