@tool
class_name CafePlayerAttentionEvent
extends DialogicEvent
## Grabs the player's attention: turns them to face a Marker3D, moves them closer if you want a
## zoom, stays there for a few seconds, then puts them back exactly where they were.
## The next thing in the timeline plays once they're back.
##
## Good to know for VR:
##  - The headset controls the camera, so a script can't move it. This moves the whole player
##    (the XROrigin3D) around their head instead, and they can still look around meanwhile.
##  - It only turns left and right, never tilts the world up or down: that makes people sick.
##  - A headset can't change its field of view either, so "zoom" means moving closer.

const Helpers := preload("cafe_dialogic_helpers.gd")
const NODE_PICK_FIELD := "res://addons/dialogic_additions/CafeEvents/field_node_pick.tscn"

const SHORTEST_GLIDE := 0.7 # seconds each way, at least. Far turns and moves take longer:
const TURN_SPEED := 120.0 # degrees per second
const MOVE_SPEED := 4.0 # meters per second
const CLOSEST := 0.5 # never zoom in closer to the marker than this (meters)

## The marker to look at (a name, or a path from the scene's root).
@export var marker := ""
## How long to stay on it, in seconds. Getting there and back comes on top of this.
@export var seconds := 2.0
## How far to move in. 0 = only turn, 5 = halfway to the marker, 10 = right up to it.
@export var zoom := 3.0


#region --------- EXECUTE ---------
func _execute() -> void:
	var tree := dialogic.get_tree()
	var target := Helpers.find_node(tree, marker) as Node3D
	var camera := tree.root.get_camera_3d()
	# What carries the camera: the XROrigin3D in VR, or the Desktop Mode player without a headset.
	var player := camera.get_parent_node_3d() if camera else null
	if target == null:
		push_warning("Dialogic Player Attention: can't find a Marker3D called '%s' in the scene" % marker)
	elif player == null:
		push_warning("Dialogic Player Attention: can't find the player's camera")
	else:
		await _look_at_for_a_while(player, camera, target.global_position)
		if not _still_playing():
			return # something else ended the dialogue meanwhile
	finish()


func _look_at_for_a_while(player: Node3D, camera: Camera3D, spot: Vector3) -> void:
	var start := player.global_transform
	var eye := camera.global_position
	var up := start.basis.y.normalized()
	var to_spot := spot - eye

	# How far to turn: the angle between where they face and the marker, seen from above.
	# up x right = forward. Using "right" means it also works while they look down at their hands.
	var facing := up.cross(camera.global_basis.x)
	var wanted := to_spot.slide(up) # the direction to the marker, without the up/down part
	var turn := 0.0
	if wanted.length() > 0.05: # (a marker right above or below them has no direction to turn to)
		turn = facing.signed_angle_to(wanted, up)

	# How far to move in: a part of the way to the marker, but never right into it.
	var distance := to_spot.length()
	var closer := minf(distance * clampf(zoom, 0.0, 10.0) / 10.0, maxf(distance - CLOSEST, 0.0))
	var step := to_spot.normalized() * closer

	var glide := maxf(SHORTEST_GLIDE, maxf(absf(rad_to_deg(turn)) / TURN_SPEED, closer / MOVE_SPEED))
	var stay := maxf(seconds, 0.0)
	var switched_off := _switch_off_controls(player)

	# 0 = where they were, 1 = looking at the marker
	var place := _place_player.bind(player, start, eye, up, turn, step)
	var move := player.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	move.tween_method(place, 0.0, 1.0, glide)
	move.tween_interval(stay)
	move.tween_method(place, 1.0, 0.0, glide)
	# Wait with a timer, not for the tween: if the scene changes, the tween is gone with the player
	# and would never say it's finished, which would leave the dialogue stuck.
	await dialogic.get_tree().create_timer(glide + stay + glide, false).timeout

	if is_instance_valid(player):
		move.kill()
		player.global_transform = start # exactly back
	for part in switched_off:
		if is_instance_valid(part):
			_switch(part, true)


# Puts the player `amount` (0 to 1) of the way: turned around their own head, and moved in.
func _place_player(amount: float, player: Node3D, start: Transform3D, eye: Vector3, up: Vector3, turn: float, step: Vector3) -> void:
	var spin := Basis(up, turn * amount)
	player.global_transform = Transform3D(spin * start.basis, eye + step * amount + spin * (start.origin - eye))


# While the view moves: no walking or falling, and no pressing buttons by accident with a laser or
# a fingertip that gets swept past them. Returns what was on, so only that gets switched on again.
func _switch_off_controls(player: Node3D) -> Array[Node]:
	var were_on: Array[Node] = []
	for part in player.find_children("*", "", true, false):
		if (part is XRToolsPlayerBody or part is XRToolsFunctionPointer or part is XRToolsPoke) and part.enabled:
			were_on.append(part)
			_switch(part, false)
	return were_on


func _switch(part: Node, on: bool) -> void:
	if part is XRToolsPlayerBody:
		# Only pause it. Its "enabled" would also remove its collider, and areas in the scene
		# would think the player left and came back.
		part.set_physics_process(on)
	else:
		part.enabled = on


# Is the dialogue still at this event?
func _still_playing() -> bool:
	var index := dialogic.current_event_idx
	var events := dialogic.current_timeline_events
	return index >= 0 and index < events.size() and events[index] == self
#endregion ------------------------


#region --------- INITIALIZE ---------
func _init() -> void:
	event_name = "Player Attention"
	event_description = "Turns the player to look at a marker for some seconds, with an optional zoom, then puts them back."
	set_default_color("Color6")
	event_category = "Cafe"
	event_sorting_index = 0


func _get_icon() -> Resource:
	# get_singleton, because writing EditorInterface directly would break the exported game
	if Engine.has_singleton(&"EditorInterface"):
		var theme: Theme = Engine.get_singleton(&"EditorInterface").get_editor_theme()
		if theme and theme.has_icon(&"Camera3D", &"EditorIcons"):
			return theme.get_icon(&"Camera3D", &"EditorIcons")
	return load("res://addons/dialogic/Modules/Wait/icon.svg")
#endregion ------------------------


#region --------- SAVING / LOADING ---------
# In the timeline's text it looks like: [player_attention marker="Look Here" time="2.0" zoom="3.0"]
func get_shortcode() -> String:
	return "player_attention"


func get_shortcode_parameters() -> Dictionary:
	return {
		"marker": {"property": "marker", "default": ""},
		"time": {"property": "seconds", "default": 2.0},
		"zoom": {"property": "zoom", "default": 3.0},
	}
#endregion ------------------------


#region --------- EDITOR ---------
func build_event_editor() -> void:
	add_header_edit("marker", ValueType.CUSTOM, {"path": NODE_PICK_FIELD, "left_text": "Look at", "placeholder": "Marker3D (drag in)",
			"mode": 3, "suggestions_func": Helpers.node_suggestions})
	add_header_edit("seconds", ValueType.NUMBER, {"left_text": "for", "right_text": "seconds,", "min": 0.0})
	add_header_edit("zoom", ValueType.NUMBER, {"left_text": "zoom intensity (0-10)", "min": 0.0, "max": 10.0})
#endregion ------------------------
