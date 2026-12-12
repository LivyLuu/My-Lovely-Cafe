extends Area3D

@export var coffee_item: MenuItem  
@export var water_item: MenuItem   

var item_at_checkout: MenuItem = null   # what's sitting on the counter right now	

func _on_body_entered(body: Node3D) -> void:
	var contents := body.get_node_or_null("Contents") as ItemContainer
	if contents == null or contents.current_item == null:
		return   # not a cup (a hand, the receipt...) or an empty cup: nothing to sell
	SignalBus.coffee_ready_to_sell.emit(contents.current_item)

func _ready():
	SignalBus.sell_items_checkout.connect(sell_items_in_collision)
	
func waiting_for_checkout(item: MenuItem) -> void:
	item_at_checkout = item
	print(item.display_name, " is ready to sell! waiting for checkout!")
	
func sell_items_in_collision():
	for body in get_overlapping_bodies():
		var contents := body.get_node_or_null("Contents") as ItemContainer
		if contents and contents.current_item:
			print("checkout collected ", contents.current_item.display_name, " and is selling it!")
