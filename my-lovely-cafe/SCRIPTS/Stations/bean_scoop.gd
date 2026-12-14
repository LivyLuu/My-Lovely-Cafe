extends MeshInstance3D


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	$"../spoon_full".hide()
	SignalBus.scoop_entered_coffee_zone.connect(_spoonful)

func _spoonful() -> void:
	$"../spoon_full".show()
