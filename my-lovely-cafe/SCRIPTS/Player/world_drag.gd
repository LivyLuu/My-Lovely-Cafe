@tool
class_name WorldDrag
extends XRToolsMovementProvider
## A playspace mover: drag yourself through the world while a button is held. Holding the button
## "grabs the air" where your hand is, and moving the hand pulls you along. Pulling down lifts you
## and pushing up lowers you, and that height STAYS when you let go: it's stored as the
## PlayerBody's height offset, so your feet stay on the floor and walking/collisions still work.
## With both hands held you can also turn (and, if allowed, scale the world).
##
## Drop world_drag.tscn anywhere under the XROrigin3D (it uses both hands), like the XR Tools
## movement scenes. Needs an XRToolsPlayerBody under the XROrigin3D.

## Emitted when you start dragging (a hand's button went down).
signal drag_started
## Emitted when you stop dragging (no hand is holding the button any more).
signal drag_ended

## Movement provider order (same as XR Tools' world grab).
@export var order : int = 15

## Which button drags while held. The list comes from your OpenXR action map, and you can also type a name.
@export var drag_action : String = "grip_click"

## Which hands can drag.
@export var use_left_hand := true
@export var use_right_hand := true

## Dragging up/down changes your height, and the new height stays after you let go.
## (Limited by the PlayerBody's Player Height Min / Max, and by the ceiling.)
@export var drag_height := true

## Squatting and standing up in real life always move you in the game too, whatever height you
## dragged yourself to. (See _set_start_height.)
@export var follow_real_height := true

@export_group("Both Hands")
## Holding the button on both hands and moving them around each other turns you.
@export var allow_rotate := true
## Holding both and moving your hands apart / together changes the world scale (like world grab).
@export var allow_scale := false
## Smallest world scale
@export var world_scale_min := 0.5
## Largest world scale
@export var world_scale_max := 2.0

# Where each hand "grabbed the air", in world space (it stays put while you drag)
var _left_anchor = null # Vector3, or null while that hand isn't dragging
var _right_anchor = null

# Height dragging: the height offset and the hands' height in the playspace when the grab started.
# Measured in the playspace (not the world), so the height can't overshoot while PlayerBody catches up.
var _grab_hands := "" # which hands were holding when we last took the starting point
var _grab_height_offset := 0.0
var _grab_hand_y := 0.0
var _start_height_offset = null # the height offset before the first drag (see reset_height)

const GOT_UP := 0.35 # suddenly this much taller = the headset was just put on, or you got up from a chair
const SETTLE_TIME := 0.5 # seconds of tracking before the headset's height is trusted
const JUMPED := 0.35 # nobody's head moves this many meters in one frame: the headset re-centered
var _real_height = null # your real eye height when the game last set your height
var _height_timer := 0.0
var _hold_extra := 0.0 # while your height is being set: how far above the Standard Height your eyes are held
var _last_real = null # your real eye height one frame ago

@onready var _left_controller := XRHelpers.get_left_controller(self)
@onready var _right_controller := XRHelpers.get_right_controller(self)


func is_xr_class(xr_name: String) -> bool:
	return xr_name == "WorldDrag" or super(xr_name)


## Called by the PlayerBody every physics frame. Return true while dragging, so gravity and
## other movement stay out of the way (exactly what XR Tools' world grab does).
func physics_movement(delta: float, player_body: XRToolsPlayerBody, disabled: bool):
	if disabled or not enabled:
		_left_anchor = null
		_right_anchor = null
		_set_dragging(false)
		return

	if follow_real_height:
		_set_start_height(delta, player_body)

	# Grab the air when the button goes down, let go when it comes up
	_left_anchor = _update_anchor(_left_anchor, _left_controller, use_left_hand)
	_right_anchor = _update_anchor(_right_anchor, _right_controller, use_right_hand)

	if _left_anchor == null and _right_anchor == null:
		_grab_hands = ""
		_set_dragging(false)
		return
	_set_dragging(true)

	if drag_height:
		_drag_height(player_body)

	var offset := Vector3.ZERO
	if _left_anchor != null and _right_anchor == null:
		offset = _left_controller.global_position - _left_anchor
	elif _right_anchor != null and _left_anchor == null:
		offset = _right_controller.global_position - _right_anchor
	else:
		# Both hands: turn (and maybe scale) around the middle of the two hands
		var anchor_l2r: Vector3 = (_right_anchor - _left_anchor).slide(player_body.up_player)
		var anchor_mid: Vector3 = (_left_anchor + _right_anchor) * 0.5
		var hand_l2r := (_right_controller.global_position - _left_controller.global_position).slide(player_body.up_player)
		var hand_mid := (_left_controller.global_position + _right_controller.global_position) * 0.5
		if allow_rotate and anchor_l2r.length() > 0.01 and hand_l2r.length() > 0.01:
			player_body.rotate_player(anchor_l2r.signed_angle_to(hand_l2r, player_body.up_player))
		if allow_scale and hand_l2r.length() > 0.01:
			XRServer.world_scale = clamp(XRServer.world_scale * anchor_l2r.length() / hand_l2r.length(),
					world_scale_min, world_scale_max)
		offset = hand_mid - anchor_mid

	# Up/down is handled by _drag_height (it changes your height instead of lifting your body,
	# so you don't fall back down), so only move along the floor here.
	offset = offset.slide(player_body.up_player)

	# Move the player the opposite way to the hands, so the hands stay where they grabbed
	player_body.move_player(-offset / delta)
	player_body.velocity = Vector3.ZERO
	return true


# Pull down = taller, push up = shorter. Uses how far the hands moved in the PLAYSPACE since the
# grab started, and stores the result as the PlayerBody's height offset, which it keeps.
func _drag_height(player_body: XRToolsPlayerBody) -> void:
	if _start_height_offset == null:
		_start_height_offset = player_body.player_height_offset
	var hands := ("L" if _left_anchor != null else "") + ("R" if _right_anchor != null else "")
	var hand_y := _hands_playspace_y()
	if hands != _grab_hands:
		# a hand was added or let go: start measuring again from here, so nothing jumps
		_grab_hands = hands
		_grab_height_offset = player_body.player_height_offset
		_grab_hand_y = hand_y
		return
	var ws := maxf(XRServer.world_scale, 0.001)
	var new_offset := _grab_height_offset - (hand_y - _grab_hand_y) / ws
	# keep the player's height inside the PlayerBody's own limits, so there is no dead zone later
	var base := player_body.camera_node.transform.origin.y / ws + player_body.player_head_height
	new_offset = clampf(new_offset, player_body.player_height_min - base, player_body.player_height_max - base)
	player_body.player_height_offset = new_offset


# While the game loads in, the headset's first few heights are often wrong (it may still be on your desk),
# so this holds your eyes at the Standard Height (Project Settings > Godot XR Tools > Player) until it has
# been tracking for a moment. After that nothing holds your head: real up and down is 1:1.
func _set_start_height(delta: float, player_body: XRToolsPlayerBody) -> void:
	var headset := XRServer.get_tracker(&"head") as XRPositionalTracker
	var pose: XRPose = headset.get_pose(&"default") if headset else null
	var tracking := pose != null and pose.tracking_confidence != XRPose.XR_TRACKING_CONFIDENCE_NONE
	var real := player_body.camera_node.transform.origin.y / maxf(XRServer.world_scale, 0.001)
	var last_real = _last_real
	_last_real = real
	if last_real != null and absf(real - last_real) > JUMPED:
		_real_height = null # the old height means nothing now, so set it again
		_height_timer = 0.0
		_hold_extra = 0.0
	if _real_height != null and real < _real_height + GOT_UP:
		_height_timer = 0.0
		_hold_extra = GOT_UP # if you suddenly get much taller, stop there instead of at the ceiling
		return # the normal case: just follow the real head
	_hold_eyes_at(_hold_extra, real, last_real, player_body)
	if not tracking:
		return
	_height_timer += delta
	if _height_timer < SETTLE_TIME:
		return
	_hold_extra = move_toward(_hold_extra, 0.0, delta) # then glide back down to the Standard Height
	if _hold_extra > 0.0:
		return
	_height_timer = 0.0
	_real_height = real


# Puts your eyes at the Standard Height plus `extra` meters, whatever the headset says right now.
# Your feet stay exactly where they were, so this can't lift you up or push you through the floor.
func _hold_eyes_at(extra: float, real: float, last_real, player_body: XRToolsPlayerBody) -> void:
	var up := player_body.up_player
	var ws := XRServer.world_scale
	var origin := player_body.origin_node
	var head := player_body.player_head_height
	# where your feet were a moment ago, measured from the XROrigin3D (when the game starts: right on it)
	var feet := 0.0
	if last_real != null:
		feet = last_real + head - _body_height(last_real, player_body)
	player_body.calibrate_player_height()
	player_body.player_height_offset += extra
	var body_fix := up * up.dot(origin.global_position + up * feet * ws - player_body.global_position)
	var view_fix := up * (feet - real - head + _body_height(real, player_body)) * ws
	player_body.global_position += body_fix
	origin.global_position += view_fix - body_fix # (the PlayerBody adds body_fix to the origin by itself)


# How tall the PlayerBody makes you for a real eye height, with its own Player Height Min / Max.
func _body_height(real: float, player_body: XRToolsPlayerBody) -> float:
	return clampf(real + player_body.player_head_height + player_body.player_height_offset,
			player_body.player_height_min, player_body.player_height_max)


# Average height of the holding hands inside the playspace (relative to the XROrigin3D).
func _hands_playspace_y() -> float:
	var total := 0.0
	var count := 0
	if _left_anchor != null:
		total += _left_controller.transform.origin.y
		count += 1
	if _right_anchor != null:
		total += _right_controller.transform.origin.y
		count += 1
	return total / maxi(count, 1)


## Put your height back to what it was before you first dragged it (e.g. from a menu button).
func reset_height() -> void:
	var body := XRToolsPlayerBody.find_instance(self)
	if body and _start_height_offset != null:
		body.player_height_offset = _start_height_offset


# The new anchor for one hand: set where the hand is when the button goes down,
# kept while it's held, cleared when it's let go.
func _update_anchor(anchor, controller: XRController3D, allowed: bool):
	var held := allowed and controller != null and controller.get_is_active() \
			and controller.is_button_pressed(drag_action)
	if not held:
		return null
	if anchor == null:
		return controller.global_position # just pressed: grab the air right here
	return anchor


func _set_dragging(active: bool) -> void:
	if active == is_active:
		return
	is_active = active
	if is_active:
		drag_started.emit()
	else:
		drag_ended.emit()


# Turns Drag Action into a dropdown of the button (on/off) actions in your OpenXR action map.
func _validate_property(property: Dictionary) -> void:
	if property.name == "drag_action":
		var actions := _button_actions()
		if not actions.is_empty():
			property.hint = PROPERTY_HINT_ENUM_SUGGESTION
			property.hint_string = ",".join(actions)


static func _button_actions() -> PackedStringArray:
	var out := PackedStringArray()
	var path: String = ProjectSettings.get_setting("xr/openxr/default_action_map", "res://openxr_action_map.tres")
	var map := load(path) as OpenXRActionMap if ResourceLoader.exists(path) else null
	if map == null:
		return out
	for action_set in map.action_sets:
		for action in action_set.actions:
			# an action's name (like "grip_click") is stored as its resource_name
			if action.action_type == OpenXRAction.OPENXR_ACTION_BOOL and not out.has(action.resource_name):
				out.append(action.resource_name)
	return out


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := super() # XR Tools checks the PlayerBody and the movement_providers group
	if use_left_hand and not XRHelpers.get_left_controller(self):
		warnings.append("Can't find the left hand (an XRController3D under the XROrigin3D).")
	if use_right_hand and not XRHelpers.get_right_controller(self):
		warnings.append("Can't find the right hand (an XRController3D under the XROrigin3D).")
	return warnings
