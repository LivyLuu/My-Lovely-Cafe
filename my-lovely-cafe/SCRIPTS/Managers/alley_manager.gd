extends Node

@export var cats_collectable: bool = true

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	SignalBus.alley_menu_on.emit()
	#open or close alley gate depending on cats collectable true or false

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
