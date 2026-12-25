@tool
extends DialogueEvent
class_name WaitForInput
## Pauses the dialogue until the player does something with an item: picks it up, moves it,
## or presses a button, or until something enters its collision.
## The last line stays on screen while waiting, and trigger presses don't skip it.

# New options go on the END: scenes save the picked option as a number (Picked Up = 0, Moved = 1, ...)
enum WaitFor { PICKED_UP, MOVED, BUTTON_PRESSED, ENTERED }
## Picked Up: for XR Tools pickables (like GlassPickup). Uses the item's own picked_up signal,
##   so it costs nothing while waiting.
## Moved: for anything. Checks once a frame whether the item has moved Move Distance from where it was.
## Button Pressed: for XR Tools area buttons (like the coffee maker's), hold buttons (like the
##   sink's knobs), and things you click with the hand pointer (like the teleporter). Uses their
##   own signals, so it costs nothing while waiting.
## Entered: for anything with a collision. An Area3D waits for something to go inside it (its
##   Collision Mask decides what counts), a solid thing waits for something to touch it.
@export var wait_for: WaitFor = WaitFor.PICKED_UP:
	set(value):
		wait_for = value
		notify_property_list_changed() # show / hide Move Distance

## The item to wait on. Drag it in from the Scene dock.
## For Button Pressed, drag in the button, or the whole station it's in (like the coffee maker).
## For Entered, drag in the Area3D (or solid body), or something that has one inside it.
@export_node_path("Node3D") var item: NodePath
## How far (in meters) the item has to move to count. A bit above 0, so physics settling or a
## wobble doesn't count as the player moving it.
@export var move_distance: float = 0.05

const TOUCH_DISTANCE := 0.02 # Entered, solid things: this close (in meters) counts as touching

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

	if wait_for == WaitFor.ENTERED:
		await _wait_until_entered(from, target)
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


# Entered: looks once per physics step at what's in (or touching) the collision, until there's
# something new. If the target gets deleted while we wait, the dialogue carries on.
func _wait_until_entered(from: Node, target: Node3D) -> void:
	var zones := find_zones(target)
	if zones.is_empty():
		push_warning("WaitForInput: %s has no collision to enter, so not waiting" % target.name)
		return
	var before := {} # zone -> the bodies that were touching it one step ago
	while from.is_inside_tree():
		await from.get_tree().physics_frame
		zones = zones.filter(is_instance_valid)
		if zones.is_empty():
			return
		for zone: CollisionObject3D in zones:
			var bodies := bodies_in(zone)
			if zone is Area3D:
				if bodies:
					return # already inside when we start = nothing to wait for
			elif before.has(zone) and bodies.any(func(body): return not body in before[zone]):
				return
			before[zone] = bodies # a solid can start out touching things, so only new ones count


# What to watch: the collision of the thing that was dragged in. If it has none of its own, all the
# Area3Ds inside it, or if there are none of those either, the solid bodies inside it.
func find_zones(target: Node) -> Array[Node]:
	if target is CollisionShape3D or target is CollisionPolygon3D:
		target = target.get_parent() # the shape itself was dragged in: its body does the colliding
	if target is CollisionObject3D and target.get_shape_owners():
		return [target]
	var areas := target.find_children("*", "Area3D", true, false)
	return areas if areas else target.find_children("*", "PhysicsBody3D", true, false)


# The bodies in an Area3D, or touching a solid body, right now. Skips things that never move (they
# can't "enter" anything) and the body the zone is part of.
func bodies_in(zone: CollisionObject3D) -> Array[Node3D]:
	var bodies: Array[Node3D] = []
	var area := zone as Area3D
	if not zone.is_inside_tree() or not zone.can_process() or (area and not area.monitoring):
		return bodies # it's switched off right now
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = area.collision_mask if area else 0xFFFFFFFF # solid: every layer
	query.margin = 0.0 if area else TOUCH_DISTANCE
	query.exclude = [zone.get_rid()]
	for shape_owner in zone.get_shape_owners(): # one for each CollisionShape3D under it
		if zone.is_shape_owner_disabled(shape_owner):
			continue
		query.transform = zone.global_transform * zone.shape_owner_get_transform(shape_owner)
		for i in zone.shape_owner_get_shape_count(shape_owner):
			query.shape = zone.shape_owner_get_shape(shape_owner, i)
			for hit in zone.get_world_3d().direct_space_state.intersect_shape(query, 64):
				var body := hit.collider as PhysicsBody3D
				if body and not _never_moves(body) and not body.is_ancestor_of(zone):
					bodies.append(body)
	return bodies


# Walls and floors, and frozen furniture like the counter's COLLIDERS. Pickables are frozen while
# you hold them, so those do count.
func _never_moves(body: PhysicsBody3D) -> bool:
	if body is RigidBody3D:
		return body.freeze and not body is XRToolsPickable
	return body is StaticBody3D and not body is AnimatableBody3D


# Pointing at something sends events too, so only the trigger pull counts.
func _on_pointer_event(event: XRToolsPointerEvent) -> void:
	if event.event_type == XRToolsPointerEvent.Type.PRESSED:
		_something_pressed.emit()
