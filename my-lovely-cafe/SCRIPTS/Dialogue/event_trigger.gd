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
enum TriggeredEventType { REVEAL, HIDE, DESTROY, LIGHTING, EMIT_SIGNAL, ANIMATION, MOVE_TO_MARK }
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

## The character to walk along the markers (like a whole cat). Its AnimationTree is found inside it.
@export var character_to_move: NodePath:
	set(value):
		character_to_move = value
		notify_property_list_changed() # fill the walk / end dropdowns from this character's tree
## Where to walk, in order. Add Element, then drag a Marker3D (or any Node3D) onto it.
## The character's origin (its feet, usually) ends up exactly on each marker.
## At the last one it turns to face the way that marker points: the arrow on move_to_mark.tscn,
## which is the marker's -Z. Rotate the marker to aim the character.
@export var path_markers: Array[NodePath] = []
## The animation on the way to each of those markers, in the same order. Empty = Walk Animation.
## Set by the Dialogic Move To Mark event (its dropdown on every marker).
var marker_animations: Array[String] = []
## Walking speed in meters per second.
@export var walk_speed: float = 1.0
## The animation to play while walking: the states in the character's AnimationTree.
@export var walk_animation: String = ""
## The animation to play once it reaches the last marker. Empty = keep the walk animation.
@export var end_animation: String = ""
## The character turns to face where it's walking. Turn this on if it walks backwards.
## (Not needed when Face Bone is set: the bone decides which way is the front.)
@export var flip_facing: bool = false
## Which part of the character leads the way, like its Head bone. The character turns so this
## bone points where it's walking, whichever way the model was made. Empty = the model's +Z.
@export var face_bone: String = "":
	set(value):
		face_bone = value
		notify_property_list_changed() # hide / show Flip Facing

const TURN_SPEED := 8.0 # radians per second the walking character turns at (about 1.3 turns a second)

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
			_fill_animation_dropdown(property, animation_tree)
	elif property.name in ["character_to_move", "path_markers", "walk_speed"]:
		if triggered_event_type != TriggeredEventType.MOVE_TO_MARK:
			property.usage &= ~PROPERTY_USAGE_EDITOR
	elif property.name == "flip_facing":
		if triggered_event_type != TriggeredEventType.MOVE_TO_MARK or not face_bone.is_empty():
			property.usage &= ~PROPERTY_USAGE_EDITOR # the face bone already says which way is the front
	elif property.name == "face_bone":
		if triggered_event_type != TriggeredEventType.MOVE_TO_MARK or character_to_move.is_empty():
			property.usage &= ~PROPERTY_USAGE_EDITOR # no character dragged in yet
		elif Engine.is_editor_hint():
			# a dropdown of the character's bones that also lets you clear it or type your own
			property.hint = PROPERTY_HINT_ENUM_SUGGESTION
			property.hint_string = ",".join(_bone_choices(character_to_move))
	elif property.name in ["walk_animation", "end_animation"]:
		if triggered_event_type != TriggeredEventType.MOVE_TO_MARK or character_to_move.is_empty():
			property.usage &= ~PROPERTY_USAGE_EDITOR # no character dragged in yet
		elif Engine.is_editor_hint():
			_fill_animation_dropdown(property, character_to_move)


# Turns a text property into a dropdown of the states in the AnimationTree at (or inside) `path`.
func _fill_animation_dropdown(property: Dictionary, path: NodePath) -> void:
	var choices := _animation_choices(path)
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
		TriggeredEventType.MOVE_TO_MARK: _move_event(from) # not awaited: the dialogue carries on while they walk

# The same, but you can await it: for a Move To Mark it only comes back once the character has reached
# the last marker (or can't get there, because it or the scene is gone). The rest is done right away.
func play_and_wait(from: Node) -> void:
	if triggered_event_type == TriggeredEventType.MOVE_TO_MARK:
		await _move_event(from)
	else:
		play(from)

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
			and _read_note(tree, &"trigger_in_charge") == self:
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
	if is_instance_valid(tree) and _read_note(tree, &"trigger_in_charge") == self:
		tree.set_meta(&"trigger_in_charge", null)
		tree.set_meta(&"trigger_go_back_to", null)

# The AnimationTree that was dragged in, or the first one inside whatever was dragged in.
func _find_animation_tree(from: Node) -> AnimationTree:
	return _tree_inside(_find_node(from, animation_tree))

# The node itself if it's an AnimationTree with a state machine, or else the first one inside it.
func _tree_inside(node: Node) -> AnimationTree:
	if node == null:
		return null
	var trees: Array[Node] = [node]
	trees.append_array(node.find_children("*", "AnimationTree", true, false))
	for tree in trees:
		if tree is AnimationTree and tree.tree_root is AnimationNodeStateMachine:
			return tree
	return null

# Editor only: the states in the AnimationTree at (or inside) `path`, for the Inspector's dropdowns.
func _animation_choices(path: NodePath) -> PackedStringArray:
	var names := PackedStringArray()
	var dialogue := _find_my_dialogue()
	if dialogue == null or path.is_empty():
		return names
	var tree := _tree_inside(_find_node(dialogue, path))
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


#region --------- MOVE TO MARK ---------
# Walks the character from marker to marker with the walk animation, then plays the end animation.
func _move_event(from: Node) -> void:
	var mover := _find_node(from, character_to_move) as Node3D
	if mover == null:
		push_warning("EventTrigger: can't find a 3D character to move at '%s'" % character_to_move)
		return
	var marks: Array[Node3D] = []
	var walks: Array[String] = [] # the animation on the way to each of them
	for i in path_markers.size():
		for node in _get_nodes(from, [path_markers[i]] as Array[NodePath]): # (none, if it can't be found)
			if node is Node3D:
				marks.append(node)
				var own := marker_animations[i] if i < marker_animations.size() else ""
				walks.append(walk_animation if own.is_empty() else own)
	if marks.is_empty():
		push_warning("EventTrigger: Move To Mark has no markers to walk to")
		return

	# A note on the character: if another Move To Mark starts on it, that one takes over and this one stops.
	mover.set_meta(&"trigger_moving", self)
	var tree := _tree_inside(mover)
	if tree:
		tree.set_meta(&"trigger_in_charge", self) # this walk is in charge of the animation now
		tree.set_meta(&"trigger_go_back_to", null)
	var playing := walks[0] # the animation this walk last asked for
	_play_state(tree, playing)

	var scene := mover.get_tree()
	var speed := maxf(walk_speed, 0.01) # 0 would never get there
	var front := _front_angle(mover) # worked out once, so a bobbing head doesn't make it wobble
	var leg := -1 # which marker they are on the way to
	for mark in marks:
		leg += 1
		if walks[leg] != playing and is_instance_valid(tree) and _still_mine(tree, playing):
			playing = walks[leg] # this marker has its own animation
			_play_state(tree, playing)
		while true:
			if not is_instance_valid(mover) or not mover.is_inside_tree() \
					or _read_note(mover, &"trigger_moving") != self:
				return # the scene changed, or another Move To Mark took over
			if not is_instance_valid(mark):
				break # that marker was deleted: go on to the next one
			var delta := mover.get_process_delta_time()
			var to_mark := mark.global_position - mover.global_position
			var step := speed * delta
			if to_mark.length() <= step:
				mover.global_position = mark.global_position # arrived: on to the next marker
				break
			mover.global_position += to_mark.normalized() * step
			_turn_toward(mover, to_mark, front, delta)
			await scene.process_frame

	# reached the last marker: turn the way it points, still walking, so the feet move while turning
	var last := marks[-1]
	while is_instance_valid(last):
		if not is_instance_valid(mover) or not mover.is_inside_tree() \
				or _read_note(mover, &"trigger_moving") != self:
			return # the scene changed, or another Move To Mark took over
		# -Z is "forward" in Godot, and where the arrow on move_to_mark.tscn points
		if _turn_toward(mover, -last.global_basis.z, front, mover.get_process_delta_time()):
			break # facing the right way
		await scene.process_frame
	mover.set_meta(&"trigger_moving", null)
	if not is_instance_valid(tree):
		return
	if _still_mine(tree, playing):
		_play_state(tree, end_animation)
	if _read_note(tree, &"trigger_in_charge") == self:
		tree.set_meta(&"trigger_in_charge", null) # done: let go of the animation

# May this walk still change the animation? Not if something else changed it on the way and kept it:
# another trigger that's still busy with it, or one that finished and left a different animation on.
func _still_mine(tree: AnimationTree, playing: String) -> bool:
	var in_charge = _read_note(tree, &"trigger_in_charge")
	var playback := tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
	return in_charge == self or (in_charge == null and String(playback.get_current_node()) == playing)

# Plays a state in the AnimationTree, and takes charge of the tree, so an older Animation trigger
# stops managing it. An empty name does nothing.
func _play_state(tree: AnimationTree, state: String) -> void:
	if tree == null or state.is_empty():
		return
	if not (tree.tree_root as AnimationNodeStateMachine).has_node(state):
		push_warning("EventTrigger: %s has no animation called '%s'" % [tree.name, state])
		return
	tree.active = true
	tree.set_meta(&"trigger_in_charge", self)
	tree.set_meta(&"trigger_go_back_to", null)
	var playback := tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
	if playback.is_playing():
		playback.travel(state) # blends along your state machine's arrows
	else:
		playback.start(state)

# Turns the character left/right toward where it's walking, a bit each frame so it looks smooth.
# `front` is where its front is, as an angle from its own +Z (see _front_angle).
# Gives back true once it's facing that way.
func _turn_toward(mover: Node3D, direction: Vector3, front: float, delta: float) -> bool:
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.length_squared() < 0.000001:
		return true # straight up or down: there's no way to face
	var goal := atan2(flat.x, flat.z) - front
	var turned := mover.global_rotation
	turned.y = rotate_toward(turned.y, goal, TURN_SPEED * delta)
	mover.global_rotation = turned
	return absf(angle_difference(turned.y, goal)) < 0.001


# Which way the character's front is, as an angle around "up" from its own +Z.
# With a Face Bone: the direction from the character's middle to that bone (its resting spot, so
# an animation moving the head doesn't change it). Without one: +Z, which is how imported
# .glb/.fbx characters face, or the opposite way if Flip Facing is on.
func _front_angle(mover: Node3D) -> float:
	if not face_bone.is_empty():
		for skeleton: Skeleton3D in mover.find_children("*", "Skeleton3D", true, false):
			var bone := skeleton.find_bone(face_bone)
			if bone < 0:
				continue
			var bone_at := skeleton.global_transform * skeleton.get_bone_global_rest(bone).origin
			var in_character := mover.global_transform.affine_inverse() * bone_at # as the character sees it
			if Vector2(in_character.x, in_character.z).length() > 0.001:
				return atan2(in_character.x, in_character.z)
			push_warning("EventTrigger: %s's %s bone is right above its middle, so it can't tell which way is the front. Pick a bone further forward, like the nose." % [mover.name, face_bone])
			break
		push_warning("EventTrigger: %s has no bone called '%s', so facing its +Z instead" % [mover.name, face_bone])
	return PI if flip_facing else 0.0


# Editor only: the bones of the character at `path`, for the Face Bone dropdown.
func _bone_choices(path: NodePath) -> PackedStringArray:
	var names := PackedStringArray()
	var dialogue := _find_my_dialogue()
	if dialogue == null or path.is_empty():
		return names
	var character := _find_node(dialogue, path)
	if character:
		for skeleton: Skeleton3D in character.find_children("*", "Skeleton3D", true, false):
			for bone in skeleton.get_bone_count():
				names.append(skeleton.get_bone_name(bone))
			break
	return names
#endregion ------------------------


# A note left on a node with set_meta, or null if there isn't one. Not get_meta(name, null):
# Godot treats a null default as "no default" and prints an error when the note is missing.
func _read_note(node: Object, note: StringName) -> Variant:
	return node.get_meta(note) if node.has_meta(note) else null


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
