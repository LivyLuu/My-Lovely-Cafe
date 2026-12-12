@tool
extends DialogueEvent
class_name EventTrigger

@export var delayed_trigger: bool = false:
	set(value):
		delayed_trigger = value
		notify_property_list_changed()

@export var delay_time: float = 2.0
@export var trigger_object_name: String

# New types go on the END: scenes save the picked type as a number (Reveal = 0, Hide = 1, ...),
# so putting one in the middle would change what your existing triggers do.
enum TriggeredEventType { REVEAL, HIDE, DESTROY, LIGHTING, EMIT_SIGNAL, ANIMATION }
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
## The SignalBus signal to send when this event plays. Pick it from the list (read from
## signal_bus.gd, so signals you add there show up here) or type its name.
@export var signal_to_emit: String = ""
## Nodes to delete (for good) when this event plays. Add Element, then drag a node onto it.
@export var nodes_to_destroy: Array[NodePath] = []
## The AnimationTree to play an animation on. You can also drag in whatever it's inside of
## (like a whole cat), and the AnimationTree in there gets used.
@export var animation_tree: NodePath:
	set(value):
		animation_tree = value
		notify_property_list_changed() # show the dropdown, filled from the new tree
## Which animation to play: the states in that AnimationTree.
@export var animation_to_play: String = ""
## On: keep playing it until something else changes the animation.
## Off: play it once, then go back to the animation that was playing before.
@export var loop_animation: bool = false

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
	elif property.name == "signal_to_emit":
		if triggered_event_type != TriggeredEventType.EMIT_SIGNAL:
			property.usage &= ~PROPERTY_USAGE_EDITOR
		else:
			# ENUM_SUGGESTION = a dropdown of names that also lets you type your own
			property.hint = PROPERTY_HINT_ENUM_SUGGESTION
			property.hint_string = ",".join(_signal_bus_signals())
	elif property.name == "nodes_to_destroy" and triggered_event_type != TriggeredEventType.DESTROY:
		property.usage &= ~PROPERTY_USAGE_EDITOR
	elif property.name == "animation_tree" and triggered_event_type != TriggeredEventType.ANIMATION:
		property.usage &= ~PROPERTY_USAGE_EDITOR
	elif property.name in ["animation_to_play", "loop_animation"]:
		if triggered_event_type != TriggeredEventType.ANIMATION or animation_tree.is_empty():
			property.usage &= ~PROPERTY_USAGE_EDITOR # nothing dragged in yet
		elif property.name == "animation_to_play" and Engine.is_editor_hint():
			var choices := _animation_choices()
			if choices.is_empty():
				# gray text in the empty box, so it's clear why there's no dropdown
				property.hint = PROPERTY_HINT_PLACEHOLDER_TEXT
				property.hint_string = "no AnimationTree states found"
			else:
				property.hint = PROPERTY_HINT_ENUM
				property.hint_string = ",".join(choices)


# Runs this trigger. Called by the DialogueSequence when the dialogue reaches it.
# `from` is that DialogueSequence: the dragged-in node paths are found starting from it.
func play(from: Node) -> void:
	match triggered_event_type:
		TriggeredEventType.REVEAL: _reveal_event(from)
		TriggeredEventType.HIDE: _hide_event(from)
		TriggeredEventType.DESTROY: _destroy_event(from)
		TriggeredEventType.LIGHTING: _lighting_event()
		TriggeredEventType.EMIT_SIGNAL: _emit_signal_event(from)
		TriggeredEventType.ANIMATION: _animation_event(from) # not awaited: the dialogue carries on

func _reveal_event(from: Node) -> void:
	for node in _get_nodes(from, nodes_to_reveal):
		if node.has_method("show"): # a plain Node (like a folder in the tree) can't show or hide
			node.show()

func _destroy_event(from: Node) -> void:
	for node in _get_nodes(from, nodes_to_destroy):
		node.queue_free() # deletes it, and everything inside it, at the end of this frame

func _lighting_event() -> void:
	push_warning("EventTrigger: Lighting doesn't do anything yet")

# Sends the picked SignalBus signal, exactly like SignalBus.start_day.emit() would in code.
func _emit_signal_event(from: Node) -> void:
	var signal_name := _clean_signal_name(signal_to_emit)
	var bus := from.get_node_or_null(^"/root/SignalBus") # autoloads live under /root
	if bus == null:
		push_warning("EventTrigger: there's no SignalBus autoload to send '%s' on" % signal_name)
	elif not bus.has_signal(signal_name):
		push_warning("EventTrigger: SignalBus has no signal called '%s'" % signal_name)
	else:
		bus.emit_signal(signal_name)

# Accepts the bare name ("start_day") or the way you'd write it in code ("SignalBus.start_day.emit()").
func _clean_signal_name(text: String) -> String:
	return text.strip_edges().trim_prefix("SignalBus.").trim_suffix(".emit()")

# The signals in signal_bus.gd, for the Inspector's list. Only ones without arguments,
# because a trigger has no values to send along with them.
func _signal_bus_signals() -> PackedStringArray:
	var names := PackedStringArray()
	# the autoload setting is "*uid://..." (the * means "make it a global"): strip it to get the file
	var bus_path := str(ProjectSettings.get_setting("autoload/SignalBus", "")).trim_prefix("*")
	if bus_path.is_empty():
		return names
	var bus_script := load(bus_path) as Script
	if bus_script:
		for info in bus_script.get_script_signal_list():
			if info.args.is_empty():
				names.append(info.name)
	return names

func _hide_event(from: Node) -> void:
	for node in _get_nodes(from, nodes_to_hide):
		if node.has_method("hide"):
			node.hide()


#region --------- ANIMATION ---------
func _animation_event(from: Node) -> void:
	var tree := _find_animation_tree(from)
	if tree == null:
		push_warning("EventTrigger: can't find an AnimationTree at '%s'" % animation_tree)
		return
	if not (tree.tree_root as AnimationNodeStateMachine).has_node(animation_to_play):
		push_warning("EventTrigger: %s has no animation called '%s'" % [tree.name, animation_to_play])
		return

	tree.active = true
	var playback := tree.get("parameters/playback") as AnimationNodeStateMachinePlayback

	# Leave two notes on the tree (set_meta stores any value on a node under a name):
	#  - which trigger is in charge, so an older trigger stops when a newer one takes over
	#  - what to go back to after playing once. If a play-once is already going, keep ITS note,
	#    so interrupting it still ends up back at the cat's normal animation.
	var go_back_to: StringName = tree.get_meta(&"trigger_go_back_to", playback.get_current_node())
	tree.set_meta(&"trigger_in_charge", self)
	tree.set_meta(&"trigger_go_back_to", null if loop_animation else go_back_to) # null = remove

	if playback.is_playing():
		playback.travel(animation_to_play) # blends along your state machine's arrows
	else:
		playback.start(animation_to_play)

	# Now check once a frame: has it played all the way through?
	var scene := tree.get_tree()
	var arrived := false # travel can take a moment, e.g. if an arrow waits for "At End"
	var last_position := 0.0
	while is_instance_valid(tree) and tree.is_inside_tree() \
			and tree.get_meta(&"trigger_in_charge", null) == self:
		if playback.get_current_node() == animation_to_play:
			var position := playback.get_current_play_position()
			var wrapped := arrived and position < last_position # a looping animation started over
			var ended := position >= playback.get_current_length() - 0.001 # a non-looping one finished
			arrived = true
			last_position = position
			if loop_animation and wrapped:
				break # it loops by itself, so there's nothing left to watch
			elif loop_animation and ended:
				playback.start(animation_to_play) # it doesn't loop by itself, so play it again
				last_position = 0.0
			elif wrapped or ended:
				if go_back_to != &"":
					playback.travel(go_back_to)
				break
		elif arrived:
			break # something else (another script) changed the animation: leave it alone
		await scene.process_frame

	# done: clear our notes, unless a newer trigger has already written its own
	if is_instance_valid(tree) and tree.get_meta(&"trigger_in_charge", null) == self:
		tree.set_meta(&"trigger_in_charge", null)
		tree.set_meta(&"trigger_go_back_to", null)

# The AnimationTree that was dragged in, or the first one inside whatever was dragged in.
func _find_animation_tree(from: Node) -> AnimationTree:
	var node := _find_node(from, animation_tree)
	if node == null:
		return null
	var trees: Array[Node] = [node]
	trees.append_array(node.find_children("*", "AnimationTree", true, false))
	for tree in trees:
		if tree is AnimationTree and tree.tree_root is AnimationNodeStateMachine:
			return tree
	return null

# Editor only: the states in the dragged-in AnimationTree, for the Inspector's dropdown.
func _animation_choices() -> PackedStringArray:
	var names := PackedStringArray()
	var dialogue := _find_my_dialogue()
	var tree := _find_animation_tree(dialogue) if dialogue else null
	if tree:
		for state in (tree.tree_root as AnimationNodeStateMachine).get_node_list():
			if state != &"Start" and state != &"End":
				names.append(state)
	return names

# Editor only: the DialogueSequence that has this trigger in its Events. A Resource doesn't know
# which node it belongs to, so look through the open scene for it.
func _find_my_dialogue() -> Node:
	# get_singleton, because writing EditorInterface directly would break the exported game
	var scene: Node = Engine.get_singleton(&"EditorInterface").get_edited_scene_root()
	if scene == null:
		return null
	var boxes: Array[Node] = [scene]
	boxes.append_array(scene.find_children("*", "DialogueSequence", true, false))
	for box in boxes:
		var box_events = box.get("events")
		if box_events is Array and box_events.has(self):
			return box
	return null
#endregion ------------------------


# Turns the dragged-in paths into the real nodes.
func _get_nodes(from: Node, paths: Array[NodePath]) -> Array[Node]:
	var found: Array[Node] = []
	for path in paths:
		if path.is_empty():
			continue # an element that was added but never filled in
		var node := _find_node(from, path)
		if node == null:
			push_warning("EventTrigger: can't find a node at '%s'" % path)
			continue
		found.append(node)
	return found

# One path into one node. The Inspector saves the path relative to the dialogue box, so look
# from there first, then from the scene's root as a backup.
func _find_node(from: Node, path: NodePath) -> Node:
	var node := from.get_node_or_null(path)
	if node == null and from.owner:
		node = from.owner.get_node_or_null(path)
	return node
