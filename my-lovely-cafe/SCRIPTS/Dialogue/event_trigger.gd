@tool
extends DialogueEvent
class_name EventTrigger

@export var delayed_trigger: bool = false:
	set(value):
		delayed_trigger = value
		notify_property_list_changed()

@export var delay_time: float = 2.0
@export var trigger_object_name: String

enum TriggeredEventType { REVEAL, HIDE, DESTROY, LIGHTING }
@export var triggered_event_type: TriggeredEventType = TriggeredEventType.REVEAL:
	set(value):
		triggered_event_type = value
		# Only refresh the Inspector here. This setter also runs when the scene LOADS (Godot sets
		# the saved value), so doing the reveal/hide here would fire it at the wrong time.
		# The DialogueSequence calls play() when the dialogue actually reaches this event.
		notify_property_list_changed() # swap which node list is shown below
		event_type_changed.emit(triggered_event_type)

## Nodes to .show() when this event plays. Add Element, then drag a node from the Scene dock onto it.
@export var nodes_to_reveal: Array[NodePath] = []
## Nodes to .hide() when this event plays. Add Element, then drag a node from the Scene dock onto it.
@export var nodes_to_hide: Array[NodePath] = []

signal event_type_changed(new_type: TriggeredEventType)

#THING THAT SHOWS THE SETTING ON TOGGLE TRUE
func _validate_property(property: Dictionary) -> void:
	if property.name == "delay_time" and not delayed_trigger:
		property.usage &= ~PROPERTY_USAGE_EDITOR
	# only show the node list that goes with the picked event type
	elif property.name == "nodes_to_reveal" and triggered_event_type != TriggeredEventType.REVEAL:
		property.usage &= ~PROPERTY_USAGE_EDITOR
	elif property.name == "nodes_to_hide" and triggered_event_type != TriggeredEventType.HIDE:
		property.usage &= ~PROPERTY_USAGE_EDITOR


# Runs this trigger. Called by the DialogueSequence when the dialogue reaches it.
# `from` is that DialogueSequence: the dragged-in node paths are found starting from it.
func play(from: Node) -> void:
	match triggered_event_type:
		TriggeredEventType.REVEAL: _reveal_event(from)
		TriggeredEventType.HIDE: _hide_event(from)
		TriggeredEventType.DESTROY: _destroy_event()
		TriggeredEventType.LIGHTING: _lighting_event()

func _reveal_event(from: Node) -> void:
	for node in _get_nodes(from, nodes_to_reveal):
		node.show()

func _destroy_event() -> void:
	push_warning("EventTrigger: Destroy doesn't do anything yet")

func _lighting_event() -> void:
	push_warning("EventTrigger: Lighting doesn't do anything yet")

func _hide_event(from: Node) -> void:
	for node in _get_nodes(from, nodes_to_hide):
		node.hide()


# Turns the dragged-in paths into the real nodes. The Inspector saves each path relative to the
# dialogue box, so look from there first, then from the scene's root as a backup.
func _get_nodes(from: Node, paths: Array[NodePath]) -> Array[Node]:
	var found: Array[Node] = []
	for path in paths:
		if path.is_empty():
			continue # an element that was added but never filled in
		var node := from.get_node_or_null(path)
		if node == null and from.owner:
			node = from.owner.get_node_or_null(path)
		if node == null or not node.has_method("show"):
			push_warning("EventTrigger: can't find a node to show/hide at '%s'" % path)
			continue
		found.append(node)
	return found
