@tool
class_name CafeBeatEvent
extends DialogicEvent
## A BEAT: hides the 3D dialogue box (window and text) for a moment, then brings it back and
## carries on. The same as the BEAT in the normal dialogue box, written in a Dialogic timeline.
## Clicks during the beat do nothing.

## How long the box stays hidden, in seconds.
@export var length := 2.0
## Play the box's entrance animation again as it comes back.
@export var replay_entrance := true


#region --------- EXECUTE ---------
func _execute() -> void:
	var box = dialogic.get_tree().get_first_node_in_group(&"dialogic_box") # untyped: play_beat is the box's own function
	if box and box.has_method("play_beat"):
		await box.play_beat(length, replay_entrance)
	else:
		await dialogic.get_tree().create_timer(maxf(length, 0.0)).timeout # no 3D box: just pause
	finish()
#endregion ------------------------


#region --------- INITIALIZE ---------
func _init() -> void:
	event_name = "Beat"
	event_description = "Hides the 3D dialogue box for a moment, then brings it back and carries on."
	set_default_color("Color5")
	event_category = "Cafe"
	event_sorting_index = 2


func _get_icon() -> Resource:
	return load("res://addons/dialogic/Modules/Wait/icon.svg")
#endregion ------------------------


#region --------- SAVING / LOADING ---------
# In the timeline's text it looks like: [beat length="1.5"]
func get_shortcode() -> String:
	return "beat"


func get_shortcode_parameters() -> Dictionary:
	return {
		"length": {"property": "length", "default": 2.0},
		"replay_entrance": {"property": "replay_entrance", "default": true},
	}
#endregion ------------------------


#region --------- EDITOR ---------
func build_event_editor() -> void:
	add_header_edit("length", ValueType.NUMBER, {"left_text": "Beat: hide the box for", "right_text": "seconds", "min": 0.0})
	add_body_edit("replay_entrance", ValueType.BOOL, {"left_text": "Replay the entrance animation after:"})
#endregion ------------------------
