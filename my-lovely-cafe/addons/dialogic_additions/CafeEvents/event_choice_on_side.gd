@tool
class_name CafeChoiceEvent
extends DialogicChoiceEvent
## Dialogic's own Choice event plus three checkboxes:
## - "Options on side": the 3D box stacks the options to the RIGHT of itself instead of underneath.
## - "Choices on hand": the options show on the player's left hand (joystick to move, trigger to pick).
## - "Translate Dialogue Box on choice prompt": the box slides along X, Y or Z while the question is
##   up, and slides back once the player has picked an answer.
## Ticking one on a single choice is enough: it counts for the whole question.
##
## It takes the place of Dialogic's Choice event (see index.gd), so every choice gets the checkboxes
## and Dialogic's own files stay untouched. In the timeline's text a ticked choice looks like:
##     - Yes! I love pouring water! | [side="true"]
##     - Yes! I love pouring water! | [hand="true"]
##     - Yes! I love pouring water! | [move_box="true" move_axis="x" move_to="-0.4"]
## (Settings that are still at their default are left out of the text.)
## How the box finds out: when the game runs, Dialogic puts whatever is in a choice's extra_data
## into the info it sends with question_shown. These are in there, and DialogicBox looks for them.

const CHECKBOX_FIELD := "res://addons/dialogic_additions/CafeEvents/field_options_on_side.tscn"
const HAND_CHECKBOX := "res://addons/dialogic_additions/CafeEvents/field_choices_on_hand.tscn"
const MOVE_CHECKBOX := "res://addons/dialogic_additions/CafeEvents/field_move_box.tscn"
const CHOICE_END := "res://addons/dialogic_additions/CafeEvents/cafe_choice_end.tscn"

## Show this question's options to the right of the dialogue box.
@export var options_on_side := false
## Show this question's options on the player's left hand instead of at the dialogue box.
@export var choices_on_hand := false
## Slide the dialogue box somewhere else while this question is up, then back after the answer.
@export var move_box := false:
	set(value):
		move_box = value
		if value and editor_node and editor_node.has_method("_on_ToggleBodyVisibility_toggled"):
			editor_node._on_ToggleBodyVisibility_toggled(true) # just ticked: open the row with its settings
## Which number of the box's Position (in the Inspector) changes: "x", "y" or "z".
@export var move_axis := "y"
## What that number becomes while the question is up. The box slides there from wherever it is.
@export var move_to := 1.0
## How long the slide takes, in seconds. Sliding back takes just as long.
@export var move_seconds := 0.5


#region --------- SAVING / LOADING ---------
func get_shortcode_parameters() -> Dictionary:
	_fix_empty_settings()
	var params := super()
	params["side"] = {"property": "options_on_side", "default": false}
	params["hand"] = {"property": "choices_on_hand", "default": false}
	params["move_box"] = {"property": "move_box", "default": false}
	params["move_axis"] = {"property": "move_axis", "default": "y"}
	params["move_to"] = {"property": "move_to", "default": 1.0}
	params["move_seconds"] = {"property": "move_seconds", "default": 0.5}
	return params


func from_text(string: String) -> void:
	super(string)
	_fix_empty_settings()
	# Dialogic also copies everything it doesn't know into extra_data. In the game that's what we
	# want (it's how the box hears about it). In the editor the checkboxes already hold it, and
	# keeping a second copy would save it twice and bring it back after unticking.
	if Engine.is_editor_hint():
		for key in ["side", "hand", "move_box", "move_axis", "move_to", "move_seconds"]:
			extra_data.erase(key)
		expand_by_default = move_box # so its settings are in view when you open the timeline
	elif move_box:
		# defaults aren't in the text, so hand the box the real settings
		extra_data["move_box"] = {"axis": move_axis, "to": move_to, "seconds": move_seconds}


# If this script changes while Dialogic is open, Godot gives the choices that are already loaded an
# empty value (null) for every new setting. The dropdown then says "Placeholder Text", and it gets
# saved as move_axis="null". So anything empty goes back to its default here.
func _fix_empty_settings() -> void:
	if get("choices_on_hand") == null:
		choices_on_hand = false
	if not get("move_axis") in ["x", "y", "z"]:
		move_axis = "y"
	if get("move_to") == null:
		move_to = 1.0
	if get("move_seconds") == null:
		move_seconds = 0.5
#endregion ------------------------


#region --------- EDITOR ---------
func build_event_editor() -> void:
	_fix_empty_settings()
	# The second row (under the choice), only there while "Translate Dialogue Box" is ticked.
	add_body_edit("move_axis", ValueType.FIXED_OPTIONS, {"left_text": "Translate", "options": [
			{"label": "X", "value": "x"},
			{"label": "Y", "value": "y"},
			{"label": "Z", "value": "z"},
			], "tooltip": "The same X, Y and Z as the box's Position in the Inspector.\nX: right (minus = left)\nY: up (minus = down)\nZ: toward the player (minus = away)"}, "move_box")
	add_body_edit("move_to", ValueType.NUMBER, {"left_text": "to",
			"tooltip": "The new number for the box's Position in the Inspector. It slides there from wherever it is now.\nTip: move the box in the 3D view, copy the number from its Position, then undo the move."}, "move_box")
	add_body_edit("move_seconds", ValueType.NUMBER, {"left_text": "in", "right_text": "seconds, and back after the answer", "min": 0.0,
			"tooltip": "How long the slide takes. Bigger = slower."}, "move_box")
	add_body_line_break()
	super()
	add_header_edit("options_on_side", ValueType.CUSTOM, {"path": CHECKBOX_FIELD,
			"tooltip": "Stack this question's options to the right of the 3D dialogue box, instead of under it.\nTicking it on one choice moves all of them."})
	add_header_edit("choices_on_hand", ValueType.CUSTOM, {"path": HAND_CHECKBOX,
			"tooltip": "Show this question's options on the player's left hand: left joystick up / down to choose, left trigger to pick.\nThe dialogue box shows \"awaiting player response . . .\" meanwhile.\nTicking it on one choice is enough, and it wins over Options on side."})
	add_header_edit("move_box", ValueType.CUSTOM, {"path": MOVE_CHECKBOX,
			"tooltip": "Slide the 3D dialogue box (and its options) while this question is up, then slide it back once the player has answered.\nTicking it on one choice is enough."})


# The "+ Add Choice" button under a choice. Dialogic's makes its plain Choice, this one makes ours.
func _get_end_branch_control() -> Control:
	return load(CHOICE_END).instantiate()
#endregion ------------------------
