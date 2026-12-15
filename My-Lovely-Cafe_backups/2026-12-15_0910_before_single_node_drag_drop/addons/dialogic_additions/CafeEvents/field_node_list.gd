@tool
extends "res://addons/dialogic/Editor/Events/Fields/field_array.gd"
## Dialogic's list field (the "Nodes" and "Markers" lists in the Cafe events) with drag and drop:
## drag nodes from the Scene dock onto the list and their paths get filled in, the same paths
## you'd type by hand (from the scene's root, like "UI/arrow_to_sink").
##   - drop on an empty box: fills that box
##   - drop anywhere else on the list (a filled box, the +, the gaps): adds them on the end
## Dragging several selected nodes at once adds them all.
## Editor only: Dialogic shows this field in its timeline editor. The game never loads it.


func _ready() -> void:
	super() # the normal list field's setup (the + button)
	_hand_drops_to_list(self)


# The boxes in the list are made and remade on the fly (a box's text field is rebuilt whenever
# its type changes), and a text field refuses a dropped node by itself. So every Control that
# appears inside this list passes drops on to the list ("drag forwarding"), now and later.
func _hand_drops_to_list(node: Node) -> void:
	if node != self and node is Control:
		node.set_drag_forwarding(Callable(), _can_drop_data, _drop_on_box.bind(node))
	if not node.child_entered_tree.is_connected(_hand_drops_to_list):
		node.child_entered_tree.connect(_hand_drops_to_list)
	for child in node.get_children():
		_hand_drops_to_list(child)


# Only nodes dragged from the Scene dock. (It sends {"type": "nodes", "nodes": [paths]}, the same
# thing a NodePath slot in the Inspector accepts.) Anything else, like text, is left to the box.
func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.get("type", "") == "nodes" and not data.get("nodes", []).is_empty()


# Dropped on the list itself (a gap between boxes).
func _drop_data(_at_position: Vector2, data: Variant) -> void:
	_add_dropped_nodes(data, null)


# Dropped on something inside a box: find which box it was.
func _drop_on_box(_at_position: Vector2, data: Variant, dropped_on: Node) -> void:
	if not _can_drop_data(_at_position, data):
		return # not nodes: the box deals with it as usual
	var box := dropped_on
	while box and box.get_parent() != self:
		box = box.get_parent()
	_add_dropped_nodes(data, box)


func _add_dropped_nodes(data: Dictionary, onto_box: Node) -> void:
	var paths := _paths_from_scene_root(data.get("nodes", []))
	if paths.is_empty():
		return
	# An empty box gets the first one. (A box with text in it is kept: the rest go on the end.)
	if onto_box and onto_box != %Add and onto_box.has_method("get_value") \
			and typeof(onto_box.get_value()) == TYPE_STRING and String(onto_box.get_value()).is_empty():
		onto_box.set_value(paths.pop_front())
	for path in paths:
		var box: Node = load(ArrayValue).instantiate()
		add_child(box)
		box.set_value(path)
		box.value_changed.connect(recalculate_values)
	move_child(%Add, -1) # keep the + button last
	recalculate_values() # tells the event (and Dialogic marks the timeline as changed)


# The dragged nodes come as full editor paths. Turn each into a path from the open scene's root,
# which is what the Cafe events look up when the game runs.
func _paths_from_scene_root(dragged: Array) -> Array[String]:
	var paths: Array[String] = []
	# get_singleton, because writing EditorInterface directly would break the exported game
	if not Engine.has_singleton(&"EditorInterface"):
		return paths
	var scene_root: Node = Engine.get_singleton(&"EditorInterface").get_edited_scene_root()
	if scene_root == null:
		return paths
	for dragged_path in dragged:
		var node := get_node_or_null(NodePath(dragged_path))
		if node == null:
			continue
		if node != scene_root and not scene_root.is_ancestor_of(node):
			push_warning("Cafe events: %s isn't in the open scene, so it can't be found by path." % node.name)
			continue
		paths.append(String(scene_root.get_path_to(node)))
	return paths
