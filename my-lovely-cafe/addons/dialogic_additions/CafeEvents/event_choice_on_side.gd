@tool
class_name CafeChoiceEvent
extends DialogicChoiceEvent
## Dialogic's own Choice event plus two checkboxes:
## - "Options on side": the 3D box stacks the options to the RIGHT of itself instead of underneath.
## - "Translate Dialogue Box on choice prompt": the box slides along X, Y or Z while the question is
##   up, and slides back once the player has picked an answer.
## Ticking one on a single choice is enough: it counts for the whole question.
##
## It takes the place of Dialogic's Choice event (see index.gd), so every choice gets the checkboxes
## and Dialogic's own files stay untouched. In the timeline's text a ticked choice looks like:
##     - Yes! I love pouring water! | [side="true"]
##     - Yes! I love pouring water! | [move_box="true" move_axis="x" move_distance="-0.4"]
## (Settings that are still at their default are left out of the text.)
## How the box finds out: when the game runs, Dialogic puts whatever is in a choice's extra_data
## into the info it sends with question_shown. These are in there, and DialogicBox looks for them.

const CHECKBOX_FIELD := "res://addons/dialogic_additions/CafeEvents/field_options_on_side.tscn"
const MOVE_CHECKBOX := "res://addons/dialogic_additions/CafeEvents/field_move_box.tscn"
const CHOICE_END := "res://addons/dialogic_additions/CafeEvents/cafe_choice_end.tscn"

## Show this question's options to the right of the dialogue box.
@export var options_on_side := false
## Slide the dialogue box somewhere else while this question is up, then back after the answer.
@export var move_box := false:
	set(value):
		move_box = value
		if value and editor_node and editor_node.has_method("_on_ToggleBodyVisibility_toggled"):
			editor_node._on_ToggleBodyVisibility_toggled(true) # just ticked: open the row with its settings
## Which number of the box's Position (in the Inspector) changes: "x", "y" or "z".
@export var move_axis := "y"
## How much gets added to that number, in meters. Below zero goes the other way.
@export var move_distance := 0.3
## How long the slide takes, in seconds. Sliding back takes just as long.
@export var move_seconds := 0.5


#region --------- SAVING / LOADING ---------
func get_shortcode_parameters() -> Dictionary:
	var params := super()
	params["side"] = {"property": "options_on_side", "default": false}
	params["move_box"] = {"property": "move_box", "default": false}
	params["move_axis"] = {"property": "move_axis", "default": "y"}
	params["move_distance"] = {"property": "move_distance", "default": 0.3}
	params["move_seconds"] = {"property": "move_seconds", "default": 0.5}
	return params


func from_text(string: String) -> void:
	super(string)
	# Dialogic also copies everything it doesn't know into extra_data. In the game that's what we
	# want (it's how the box hears about it). In the editor the checkboxes already hold it, and
	# keeping a second copy would save it twice and bring it back after unticking.
	if Engine.is_editor_hint():
		for key in ["side", "move_box", "move_axis", "move_distance", "move_seconds"]:
			extra_data.erase(key)
		expand_by_default = move_box # so its settings are in view when you open the timeline
	elif move_box:
		# defaults aren't in the text, so hand the box the real settings
		extra_data["move_box"] = {"axis": move_axis, "distance": move_distance, "seconds": move_seconds}
#endregion ------------------------


#region --------- EDITOR ---------
func build_event_editor() -> void:
	# The second row (under the choice), only there while "Translate Dialogue Box" is ticked.
	add_body_edit("move_axis", ValueType.FIXED_OPTIONS, {"left_text": "Translate", "options": [
			{"label": "X", "value": "x"},
			{"label": "Y", "value": "y"},
			{"label": "Z", "value": "z"},
			], "tooltip": "The same X, Y and Z as the box's Position in the Inspector.\nX: right (minus = left)\nY: up (minus = down)\nZ: toward the player (minus = away)"}, "move_box")
	add_body_edit("move_distance", ValueType.NUMBER, {"left_text": "by", "right_text": "m",
			"tooltip": "How far from where it is now, in meters. It's added to the box's Position:\nif Y is 0.731, then 0.3 moves it to 1.031 and -0.3 moves it to 0.431."}, "move_box")
	add_body_edit("move_seconds", ValueType.NUMBER, {"left_text": "in", "right_text": "seconds, and back after the answer", "min": 0.0,
			"tooltip": "How long the slide takes. Bigger = slower."}, "move_box")
	add_body_line_break()
	super()
	add_header_edit("options_on_side", ValueType.CUSTOM, {"path": CHECKBOX_FIELD,
			"tooltip": "Stack this question's options to the right of the 3D dialogue box, instead of under it.\nTicking it on one choice moves all of them."})
	add_header_edit("move_box", ValueType.CUSTOM, {"path": MOVE_CHECKBOX,
			"tooltip": "Slide the 3D dialogue box (and its options) while this question is up, then slide it back once the player has answered.\nTicking it on one choice is enough."})


# The "+ Add Choice" button under a choice. Dialogic's makes its plain Choice, this one makes ours.
func _get_end_branch_control() -> Control:
	return load(CHOICE_END).instantiate()
#endregion ------------------------
