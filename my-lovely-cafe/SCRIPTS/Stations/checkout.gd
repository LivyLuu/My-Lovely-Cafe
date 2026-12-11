extends Area3D

@export var coffee_item: MenuItem  
@export var water_item: MenuItem   

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("coffee"):
		SignalBus.coffee_ready_to_sell.emit(coffee_item)
	elif body.is_in_group("water"):
		SignalBus.coffee_ready_to_sell.emit(water_item)

func _ready():
	SignalBus.sell_items_checkout.connect(sell_items_in_collision)

func sell_items_in_collision():
	print ("selling items in collision from checkout script!")
