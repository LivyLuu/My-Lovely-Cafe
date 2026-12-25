@tool
class_name CafeTextEvent
extends DialogicTextEvent
## Dialogic's own Text event (a line someone says) plus a "Show next UI" checkbox.
## Ticked: the 3D box shows its LoadNextUI mesh (the paw) while this line is up. Not ticked: hidden.
##
## It takes the place of Dialogic's Text event (see index.gd), so every line gets the checkbox and
## Dialogic's own files stay untouched. In the timeline's text a ticked line looks like:
##     "Grandpa Cat": Hey kid how you doin [next_ui]
## How the box finds out: DialogicBox looks at show_next_ui on the line that's playing.

const CHECKBOX_FIELD := "res://addons/dialogic_additions/CafeEvents/field_show_next_ui.tscn"
const TAG := "[next_ui]"

## Show the box's LoadNextUI while this line is up.
@export var show_next_ui := false


#region --------- SAVING / LOADING ---------
func to_text() -> String:
	return super() + " " + TAG if show_next_ui else super()


func from_text(string: String) -> void:
	show_next_ui = TAG in string
	super(string.replace(" " + TAG, "").replace(TAG, "")) # the tag isn't part of what they say
#endregion ------------------------


#region --------- EDITOR ---------
func build_event_editor() -> void:
	super()
	add_header_edit("show_next_ui", ValueType.CUSTOM, {"path": CHECKBOX_FIELD,
			"tooltip": "Show the dialogue box's LoadNextUI (the paw) while this line is up.\nNot ticked = hidden."})


# Dialogic asks each event for its icon while it makes the "add event" buttons, and its own Text
# event comes right after this one. Switching that one's button off here leaves just one Text button.
func _get_icon() -> Resource:
	for event in DialogicResourceUtil.event_cache:
		if event is DialogicTextEvent and not event is CafeTextEvent:
			event.disable_editor_button = true
	return load("res://addons/dialogic/Modules/Text/icon.svg") # Dialogic looks next to the script, there is none here
#endregion ------------------------
