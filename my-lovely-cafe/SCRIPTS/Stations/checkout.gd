extends Area3D

@export var coffee_item: MenuItem  
@export var water_item: MenuItem   

var item_at_checkout: MenuItem = null   # what's sitting on the counter right now	
var cup_for_sale: XRToolsPickable = null   # the cup the customer is looking at

func _on_body_entered(body: Node3D) -> void:
	var contents := body.get_node_or_null("Contents") as ItemContainer
	if contents == null or contents.current_item == null:
		return   # not a cup (a hand, the receipt...) or an empty cup: nothing to sell
	cup_for_sale = body as XRToolsPickable
	SignalBus.coffee_ready_to_sell.emit(contents.current_item)

func _on_body_exited(body: Node3D) -> void:
	if body == cup_for_sale:
		cup_for_sale = null   # picked back up, so it's not for sale anymore

func _ready():
	SignalBus.sell_items_checkout.connect(sell_items_in_collision)
	SignalBus.item_profit_being_totalled.connect(_remove_sold_cup)   # only sent after a correct sale

# The sale went through: the customer takes the cup. (Not done in sell_items_in_collision, because
# that also runs as soon as a cup lands here, and when it's the wrong order.)
func _remove_sold_cup(_item_profit: int) -> void:
	if cup_for_sale:
		cup_for_sale.drop_and_free()   # XR Tools' way: lets go of it first, then deletes it
	cup_for_sale = null
	
func waiting_for_checkout(item: MenuItem) -> void:
	item_at_checkout = item
	print(item.display_name, " is ready to sell! waiting for checkout!")
	
func sell_items_in_collision():
	for body in get_overlapping_bodies():
		var contents := body.get_node_or_null("Contents") as ItemContainer
		if contents and contents.current_item:
			print("checkout collected ", contents.current_item.display_name, " and is selling it!")
