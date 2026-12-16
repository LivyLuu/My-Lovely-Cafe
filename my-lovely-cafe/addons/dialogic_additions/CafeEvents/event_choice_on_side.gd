@tool
class_name CafeChoiceEvent
extends DialogicChoiceEvent
## Dialogic's own Choice event plus one checkbox: "Options on side". Ticked, the 3D box stacks the
## options to the RIGHT of itself instead of underneath.
## Ticking it on one choice is enough: it moves all the options of that question.
##
## It takes the place of Dialogic's Choice event (see index.gd), so every choice gets the checkbox
## and Dialogic's own files stay untouched. In the timeline's text a ticked choice looks like:
##     - Yes! I love pouring water! | [side="true"]
## How the box finds out: when the game runs, Dialogic puts whatever is in a choice's extra_data
## into the info it sends with question_shown. "side" is in there, and DialogicBox looks for it.

const CHECKBOX_FIELD := "res://addons/dialogic_additions/CafeEvents/field_options_on_side.tscn"
const CHOICE_END := "res://addons/dialogic_additions/CafeEvents/cafe_choice_end.tscn"

## Show this question's options to the right of the dialogue box.
@export var options_on_side := false


#region --------- SAVING / LOADING ---------
func get_shortcode_parameters() -> Dictionary:
	var params := super()
	params["side"] = {"property": "options_on_side", "default": false}
	return params


func from_text(string: String) -> void:
	super(string)
	# Dialogic also copies everything it doesn't know into extra_data. In the game that's what we
	# want (it's how the box hears about it). In the editor the checkbox already holds it, and
	# keeping a second copy would save it twice and bring it back after unticking.
	if Engine.is_editor_hint() and extra_data.has("side"):
		extra_data.erase("side")
#endregion ------------------------


#region --------- EDITOR ---------
func build_event_editor() -> void:
	super()
	add_header_edit("options_on_side", ValueType.CUSTOM, {"path": CHECKBOX_FIELD,
			"tooltip": "Stack this question's options to the right of the 3D dialogue box, instead of under it.\nTicking it on one choice moves all of them."})


# The "+ Add Choice" button under a choice. Dialogic's makes its plain Choice, this one makes ours.
func _get_end_branch_control() -> Control:
	return load(CHOICE_END).instantiate()
#endregion ------------------------
