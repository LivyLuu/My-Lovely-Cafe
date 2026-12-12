@tool
class_name HandHoldButton
extends XRToolsHoldButton
## XR Tools' HoldButton, plus a hand zone: the ring only fills while a hand is inside HandZone,
## and drains back down when the hand leaves. Works without XR Tools' Staging scene.
## Connect its "pressed" signal to whatever it should do.

## On: the hand in the zone also has to hold the trigger. Off: just keeping a hand there fills it.
@export var require_trigger: bool = false
## On: after one press it switches itself off (like XR Tools' original button).
## Off: take your hand out of the zone and it can be pressed again.
@export var one_shot: bool = false
## How deep the hand zone is, in meters (half in front of the ring, half behind).
## Its width and height follow Size.
@export var zone_depth: float = 0.2:
	set(value):
		zone_depth = value
		_update_size()

var _hands_inside: Array[Node3D] = [] # hand colliders in the zone right now (one hand has a few)
var _wait_for_hand_out := false # just pressed: the hand has to leave before it can fill again


func _ready() -> void:
	super() # XR Tools' setup: the ring material, size, color, enabled
	if Engine.is_editor_hint():
		return
	var zone := get_node_or_null("HandZone") as Area3D
	if zone == null:
		push_warning("%s: has no HandZone Area3D, so no hand can press it" % name)
		return
	# hands are areas or bodies on the "Player Hands" layer, depending on the hand setup
	zone.area_entered.connect(_on_hand_entered)
	zone.area_exited.connect(_on_hand_exited)
	zone.body_entered.connect(_on_hand_entered)
	zone.body_exited.connect(_on_hand_exited)


# Replaces XR Tools' version, which asks the Staging scene whether VR is on (and errors without it).
func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var held := _is_held()
	if _wait_for_hand_out:
		if held:
			return # still there from the last press: don't start again yet
		_wait_for_hand_out = false
	if held:
		_set_time_held(time_held + delta)
		if time_held > hold_time:
			if one_shot:
				set_enabled(false) # done for good, until something turns it back on
			else:
				_set_time_held(0.0)
				_wait_for_hand_out = true
			pressed.emit()
	else:
		_set_time_held(maxf(0.0, time_held - delta)) # let go: the ring drains back down


# Is someone holding it right now?
func _is_held() -> bool:
	if not get_viewport().use_xr:
		# desktop mode: there are no hands, so the keyboard holds it instead
		return Input.is_action_pressed(activate_action_desktop)
	for hand in _hands_inside:
		if not is_instance_valid(hand):
			continue
		if not require_trigger:
			return true
		# which controller this hand collider belongs to, so we can read ITS trigger
		var controller := XRHelpers.get_xr_controller(hand)
		if controller and controller.is_button_pressed(activate_action):
			return true
	return false


func _on_hand_entered(hand: Node3D) -> void:
	if not _hands_inside.has(hand):
		_hands_inside.append(hand)


func _on_hand_exited(hand: Node3D) -> void:
	_hands_inside.erase(hand)


# XR Tools' version sizes the ring. This also sizes the hand zone to match it.
func _update_size():
	super()
	var shape_node := get_node_or_null("HandZone/CollisionShape3D") as CollisionShape3D
	if shape_node and shape_node.shape is BoxShape3D:
		(shape_node.shape as BoxShape3D).size = Vector3(size.x, size.y, zone_depth)
