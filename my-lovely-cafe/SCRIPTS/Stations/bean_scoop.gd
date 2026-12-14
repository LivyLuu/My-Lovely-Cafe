extends MeshInstance3D
var spoon_full: bool = false

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	$"../spoon_full".hide()
	SignalBus.scoop_entered_coffee_zone.connect(_spoonful)

func _spoonful() -> void:
	$"../spoon_full".show()
	spoon_full = true

func _on_bean_scooper_action_pressed(pickable: Variant) -> void:
	$"../spoon_full".hide()
	spoon_full = false
