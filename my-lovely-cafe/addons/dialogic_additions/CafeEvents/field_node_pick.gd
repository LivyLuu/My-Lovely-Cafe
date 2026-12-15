@tool
extends "res://addons/dialogic/Editor/Events/Fields/field_options_dynamic.gd"
## Dialogic's one-value dropdown box (type to search the scene's nodes), plus drag and drop:
## drag a node from the Scene dock onto it and its path gets filled in, like "CATS/Grandpa [CAT]".
## Used for the one-node boxes in the Cafe events: Animation's "on", Move To Mark's "walk", and
## Wait For Item's item. (Lists of nodes use field_node_list.gd.)
## If several nodes are dragged at once, the first one is used: these boxes hold one node.
## Editor only: Dialogic shows this field in its timeline editor. The game never loads it.

const Helpers := preload("cafe_dialogic_helpers.gd")


func _ready() -> void:
	super() # the normal dropdown box's setup
	# The search text box passes drops on to this field by itself, but the dropdown arrow button
	# stops them. So every part of the box that catches the mouse hands drops to us.
	for part in find_children("*", "Control", true, false):
		if part.mouse_filter == MOUSE_FILTER_STOP:
			part.set_drag_forwarding(Callable(), _can_drop_data, _drop_data)


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if Helpers.is_dragged_nodes(data):
		return true
	return super(at_position, data) # anything else: Dialogic's own drops (files), as before


func _drop_data(at_position: Vector2, data: Variant) -> void:
	if not Helpers.is_dragged_nodes(data):
		super(at_position, data)
		return
	var paths := Helpers.dragged_node_paths(data)
	if paths.is_empty():
		return
	# The same three steps Dialogic's own file drop does: show it, tell the event, done.
	_set_value(paths[0])
	value_changed.emit(property_name, paths[0])
	current_value_updated = false
