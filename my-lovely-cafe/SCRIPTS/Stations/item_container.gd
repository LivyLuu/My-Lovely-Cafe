extends Node
class_name ItemContainer
## What's in a cup. Setting current_item (from the sink, the coffee maker, anything) also updates
## how the cup looks: the glass's "Fill" liquid takes that drink's colors, or hides when empty.

@export var current_item: MenuItem = null: # null = empty cup
	set(value):
		current_item = value
		_show_contents()

func _ready() -> void:
	_show_contents() # for cups that start filled, like a cup set to water in the Inspector

func _show_contents() -> void:
	if not is_node_ready():
		return # setters also run while the scene loads, before the liquid exists
	var liquid := get_parent().get_node_or_null("Fill")
	if liquid == null or not liquid.has_method("fill_with"):
		return # this cup has no liquid to show
	if current_item:
		liquid.fill_with(current_item)
	else:
		liquid.hide()
