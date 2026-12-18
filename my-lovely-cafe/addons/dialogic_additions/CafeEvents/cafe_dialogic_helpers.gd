@tool
extends RefCounted
## Shared bits for the Cafe Dialogic events:
##  - finding scene nodes from what was typed in a timeline (a timeline isn't part of a scene,
##    so it can't hold dragged-in nodes like the Inspector can: it names them instead)
##  - the dropdown suggestions in Dialogic's timeline editor (read from the scene open in the editor)


#region --------- IN THE GAME ---------
# Where to look: the scene the 3D dialogue box is in, then the running main scene.
static func _roots(tree: SceneTree) -> Array[Node]:
	var roots: Array[Node] = []
	var box := tree.get_first_node_in_group(&"dialogic_box")
	if box and box.owner:
		roots.append(box.owner)
	if tree.current_scene and not roots.has(tree.current_scene):
		roots.append(tree.current_scene)
	return roots


## The node for what was typed in the timeline: a path from the scene's root ("Kitchen/Lamp"),
## or just a name ("Lamp"), which is searched for anywhere in the scene.
static func find_node(tree: SceneTree, text: String) -> Node:
	text = text.strip_edges()
	if text.is_empty():
		return null
	var roots := _roots(tree)
	for root in roots:
		var node := root.get_node_or_null(NodePath(text))
		if node:
			return node
	for root in roots:
		var node := root.find_child(text, true, false)
		if node:
			return node
	return null


## The full paths ("/root/...") of the named nodes, for EventTrigger, which looks nodes up by path.
## A full path works from any node, so it doesn't matter where EventTrigger starts looking.
static func paths_for(tree: SceneTree, names: Array, event_name: String) -> Array[NodePath]:
	var paths: Array[NodePath] = []
	for entry in names:
		var node := find_node(tree, str(entry))
		if node:
			paths.append(node.get_path())
		else:
			push_warning("Dialogic %s: can't find a node called '%s' in the scene" % [event_name, entry])
	return paths


static func path_for(tree: SceneTree, text: String, event_name: String) -> NodePath:
	if text.strip_edges().is_empty():
		return NodePath()
	var found := paths_for(tree, [text], event_name)
	return found[0] if not found.is_empty() else NodePath()
#endregion ------------------------


#region --------- IN THE EDITOR (dropdowns) ---------
# The scene open in the editor. get_singleton, because writing EditorInterface directly would
# break the exported game.
static func _edited_scene() -> Node:
	if not Engine.is_editor_hint() or not Engine.has_singleton(&"EditorInterface"):
		return null
	return Engine.get_singleton(&"EditorInterface").get_edited_scene_root()


## Dropdown for node fields: the nodes in the scene that's open in the editor (as paths from
## its root). Typing filters the list; you can also type any name yourself.
static func node_suggestions(filter: String) -> Dictionary:
	var result := {}
	var scene := _edited_scene()
	if scene == null:
		return result
	for node in scene.find_children("*", "", true): # nodes saved in this scene (not inside instances)
		var path := str(scene.get_path_to(node))
		if filter.is_empty() or filter.to_lower() in path.to_lower():
			result[path] = {"value": path, "tooltip": node.get_class(), "editor_icon": [node.get_class(), "EditorIcons"]}
			if result.size() >= 80:
				break
	return result


## Dropdown for animation fields: the states in the AnimationTree at (or inside) the named node.
static func animation_suggestions(filter: String, node_text: String) -> Dictionary:
	var result := {}
	var scene := _edited_scene()
	if scene == null or node_text.strip_edges().is_empty():
		return result
	var node := scene.get_node_or_null(NodePath(node_text))
	if node == null:
		node = scene.find_child(node_text, true, false)
	if node == null:
		return result
	var trees: Array[Node] = [node]
	trees.append_array(node.find_children("*", "AnimationTree", true, false))
	for tree in trees:
		if tree is AnimationTree and tree.tree_root is AnimationNodeStateMachine:
			for state in (tree.tree_root as AnimationNodeStateMachine).get_node_list():
				var state_name := String(state)
				if state_name in ["Start", "End"]:
					continue
				if filter.is_empty() or filter.to_lower() in state_name.to_lower():
					result[state_name] = {"value": state_name}
			break
	return result


## Dropdown for the face bone field: the bones of the named character's skeleton.
static func bone_suggestions(filter: String, node_text: String) -> Dictionary:
	var result := {}
	var scene := _edited_scene()
	if scene == null or node_text.strip_edges().is_empty():
		return result
	var node := scene.get_node_or_null(NodePath(node_text))
	if node == null:
		node = scene.find_child(node_text, true, false)
	if node == null:
		return result
	for skeleton: Skeleton3D in node.find_children("*", "Skeleton3D", true, false):
		for bone in skeleton.get_bone_count():
			var bone_name := skeleton.get_bone_name(bone)
			if filter.is_empty() or filter.to_lower() in bone_name.to_lower():
				result[bone_name] = {"value": bone_name, "editor_icon": ["BoneAttachment3D", "EditorIcons"]}
		break # the character's own skeleton, not ones in things it carries
	return result


## Drag and drop: is this nodes dragged from the Scene dock? It sends
## {"type": "nodes", "nodes": [full paths]}, the same thing a NodePath slot in the Inspector takes.
static func is_dragged_nodes(data: Variant) -> bool:
	return data is Dictionary and data.get("type", "") == "nodes" and not data.get("nodes", []).is_empty()


## Drag and drop: the dragged nodes as paths from the open scene's root ("UI/arrow_to_sink"),
## the same as you'd type them, which is what the events look up when the game runs.
static func dragged_node_paths(data: Dictionary) -> Array[String]:
	var paths: Array[String] = []
	var scene := _edited_scene()
	if scene == null:
		return paths
	for dragged_path in data.get("nodes", []):
		var node := scene.get_node_or_null(NodePath(dragged_path)) # a full path: works from any node
		if node == null:
			continue
		if node != scene and not scene.is_ancestor_of(node):
			push_warning("Cafe events: %s isn't in the open scene, so it can't be found by path." % node.name)
			continue
		paths.append(String(scene.get_path_to(node)))
	return paths


## Dropdown for the signal field: SignalBus signals that send nothing (same list as EventTrigger's).
static func signal_suggestions(filter: String) -> Dictionary:
	var result := {}
	for signal_name in EventTrigger.new()._signal_bus_signals():
		if filter.is_empty() or filter.to_lower() in signal_name.to_lower():
			result[signal_name] = {"value": signal_name}
	return result
#endregion ------------------------
