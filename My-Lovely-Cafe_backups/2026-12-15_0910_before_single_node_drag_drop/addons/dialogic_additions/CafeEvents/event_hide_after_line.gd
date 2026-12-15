@tool
class_name CafeHideAfterLineEvent
extends DialogicEvent
## "Disappear at text end", for Dialogic timelines: put it just BEFORE a line. Once that line has
## finished typing, the 3D box hides after this many seconds. The dialogue doesn't move on by
## itself: the box comes back when the next line shows up (after a click, or after a
## Wait For Item is done).

## How long the finished line stays up before the box hides, in seconds.
@export var seconds := 2.0


#region --------- EXECUTE ---------
func _execute() -> void:
	var box = dialogic.get_tree().get_first_node_in_group(&"dialogic_box") # untyped: it's the box's own function
	if box and box.has_method("hide_after_next_line"):
		box.hide_after_next_line(seconds)
	finish()
#endregion ------------------------


#region --------- INITIALIZE ---------
func _init() -> void:
	event_name = "Hide Box After Line"
	event_description = "Put it before a line: once that line finishes typing, the 3D box hides after a few seconds, until the next line."
	set_default_color("Color5")
	event_category = "Cafe"
	event_sorting_index = 3


func _get_icon() -> Resource:
	return load("res://addons/dialogic/Modules/Clear/clear_textbox.svg")
#endregion ------------------------


#region --------- SAVING / LOADING ---------
# In the timeline's text it looks like: [hide_after_line seconds="2.0"]
func get_shortcode() -> String:
	return "hide_after_line"


func get_shortcode_parameters() -> Dictionary:
	return {
		"seconds": {"property": "seconds", "default": 2.0},
	}
#endregion ------------------------


#region --------- EDITOR ---------
func build_event_editor() -> void:
	add_header_edit("seconds", ValueType.NUMBER, {"left_text": "Hide the box", "right_text": "seconds after the next line finishes typing", "min": 0.0})
#endregion ------------------------
