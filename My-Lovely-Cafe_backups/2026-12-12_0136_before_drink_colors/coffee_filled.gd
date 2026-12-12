extends Node
@onready var root_glass = $".."
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	$".".hide()
	# No SignalBus.cup_filled here: every glass would hear it and they'd ALL fill.
	# The coffee maker calls fill_coffee() on just the one glass it filled.

func fill_coffee():
	$".".show()
	root_glass.add_to_group("coffee")
	print("Glass is now consideredpart of coffee group!")
