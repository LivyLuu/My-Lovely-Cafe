@tool
extends DialogueEvent
class_name WaitForInput
## Pauses the dialogue until the player does something with an item: picks it up, moves it,
## or presses a button. The last line stays on screen while waiting, and trigger presses don't skip it.

# New options go on the END: scenes save the picked option as a number (Picked Up = 0, Moved = 1, ...)
enum WaitFor { PICKED_UP, MOVED, BUTTON_PRESSED }
## Picked Up: for XR Tools pickables (like GlassPickup). Uses the item's own picked_up signal,
##   so it costs nothing while waiting.
## Moved: for anything. Checks once a frame whether the item has moved Move Distance from where it was.
## Button Pressed: for XR Tools area buttons (like the coffee maker's), hold buttons (like the
##   sink's knobs), and things you click with the hand pointer (like the teleporter). Uses their
##   own signals, so it costs nothing while waiting.
@export var wait_for: WaitFor = WaitFor.PICKED_UP:
	set(value):
		wait_for = value
		notify_property_list_changed() # show / hide Move Distance

## The item to wait on. Drag it in from the Scene dock.
## For Button Pressed, drag in the button, or the whole station it's in (like the coffee maker).
@export_node_path("Node3D") var item: NodePath
## How far (in meters) the item has to move to count. A bit above 0, so physics settling or a
## wobble doesn't count as the player moving it.
@export var move_distance: float = 0.05

signal _something_pressed # any of the things we're waiting on was pressed or clicked


func _validate_property(property: Dictionary) -> void:
	if property.name == "move_distance" and wait_for != WaitFor.MOVED:
		property.usage &= ~PROPERTY_USAGE_EDITOR
	elif property.name == "events":
		property.usage &= ~PROPERTY_USAGE_EDITOR # DialogueEvent's text list isn't used by this event


# Called by the DialogueSequence; it awaits this, so the dialogue carries on once this returns.
func wait_until_done(from: Node) -> void:
	var target := find_item(from)
	if target == null:
		push_warning("WaitForInput: can't find the item at '%s', so not waiting" % item)
		return

	if wait_for == WaitFor.BUTTON_PRESSED:
		var button := find_button(target)
		if button:
			if not button.pressed: # already being pressed = nothing to wait for
				await button.button_pressed # pauses here until the button sends the signal
			return
		# await can only wait for ONE signal, and the sink has two knobs. So everything that counts
		# passes its press on to our own signal, and we wait for that one: the first press counts.
		var hold_buttons := find_hold_buttons(target)
		if hold_buttons:
			for hold_button in hold_buttons:
				hold_button.pressed.connect(_something_pressed.emit, CONNECT_ONE_SHOT)
			await _something_pressed
			return
		var clickables := find_clickables(target)
		if clickables:
			for body in clickables:
				body.connect(&"pointer_event", _on_pointer_event)
			await _something_pressed
			for body in clickables:
				if is_instance_valid(body): # it may be gone by now
					body.disconnect(&"pointer_event", _on_pointer_event)
			return
		push_warning("WaitForInput: there's nothing to press or click in %s, so not waiting" % target.name)
		return

	if wait_for == WaitFor.PICKED_UP:
		var pickable := target as XRToolsPickable
		if pickable:
			if not pickable.is_picked_up(): # already in the player's hand = nothing to wait for
				await pickable.picked_up # pauses here until XR Tools sends the signal
			return
		push_warning("WaitForInput: %s isn't an XR Tools pickable, so waiting for it to move instead"
				% target.name)

	# Moved: compare where it is now with where it started, once a frame
	var start := target.global_position
	while is_instance_valid(target) and from.is_inside_tree() \
			and target.global_position.distance_to(start) < move_distance:
		await from.get_tree().process_frame


# Turns the dragged-in path into the real node. The Inspector saves it relative to the dialogue
# box, so look from there first, then from the scene's root as a backup.
func find_item(from: Node) -> Node3D:
	if item.is_empty():
		return null
	var node := from.get_node_or_null(item)
	if node == null and from.owner:
		node = from.owner.get_node_or_null(item)
	return node as Node3D


# The area button that was dragged in, or the first one inside whatever was dragged in
# (your stations hide their button inside their own scene).
func find_button(target: Node) -> XRToolsInteractableAreaButton:
	if target is XRToolsInteractableAreaButton:
		return target
	var inside := target.find_children("*", "XRToolsInteractableAreaButton", true, false)
	return inside[0] as XRToolsInteractableAreaButton if inside else null


# The hold-your-hand-here buttons (like the sink's knobs): the one that was dragged in, or all of
# the ones inside whatever was dragged in. HandHoldButton is built on XRToolsHoldButton, so this
# finds both kinds.
func find_hold_buttons(target: Node) -> Array[Node]:
	if target is XRToolsHoldButton:
		return [target]
	return target.find_children("*", "XRToolsHoldButton", true, false)


# The things you click with the hand pointer (like the teleporter): the one that was dragged in,
# and the ones inside it. XR Tools tells a body about clicks through a "pointer_event" signal, so
# any body that has one counts. That includes bodies with a Clickable under them.
# Only physics bodies: the pointer goes through Area3Ds, so waiting on one would never end.
func find_clickables(target: Node) -> Array[Node]:
	var bodies: Array[Node] = [target]
	bodies.append_array(target.find_children("*", "PhysicsBody3D", true, false))
	return bodies.filter(func(body): return body is PhysicsBody3D and body.has_signal(&"pointer_event"))


# Pointing at something sends events too, so only the trigger pull counts.
func _on_pointer_event(event: XRToolsPointerEvent) -> void:
	if event.event_type == XRToolsPointerEvent.Type.PRESSED:
		_something_pressed.emit()
