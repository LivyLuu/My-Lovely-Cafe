extends Node
class_name AlleyManager

@export var gate_open: bool = true
@export var shadow_cats: bool = true
@export var collectable_cats: Array[CharacterData] = []



# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	SignalBus.alley_menu_on.emit.call_deferred()
	#open or close alley gate depending on cats collectable true or false

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
