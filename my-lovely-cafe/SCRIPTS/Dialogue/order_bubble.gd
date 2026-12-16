extends Node3D

@export var is_visible: bool = false

@export_group("⚙️ Settings") # color: #424242
@export var menu_icon: Sprite3D
@export var order_bubble: Sprite3D
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	order_bubble.hide()
	SignalBus.customer_is_ordering.connect(show_order)
	SignalBus.customer_exiting.connect(_bubble_dismissed)
	
func _customer_is_ordering() -> void:
	order_bubble.show()

func show_order(item: MenuItem) -> void:
	is_visible = true
	menu_icon.texture = item.icon   # MenuItem already has an Icon field
	order_bubble.show()
	
func _bubble_dismissed() -> void:
	is_visible = false
	order_bubble.hide()
