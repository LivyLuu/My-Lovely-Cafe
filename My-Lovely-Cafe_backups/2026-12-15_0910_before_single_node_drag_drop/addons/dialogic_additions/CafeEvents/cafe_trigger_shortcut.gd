@tool
class_name CafeTriggerShortcut
extends CafeSceneTriggerEvent
## The quick-add buttons in Dialogic's Cafe section: Reveal, Hide, Destroy, Emit Signal, Animation
## and Move To Mark. Each one is just a Scene Trigger with its type already picked.
##
## They save as a normal [scene_trigger type="..."] line, so the timeline's text is the same as
## before. When the timeline is opened again, those lines come back as a plain Scene Trigger,
## which looks and works exactly the same (the type dropdown shows the type).
## That's what is_valid_event() below is for: Dialogic asks every event "is this line yours?",
## and these always say no, so the plain Scene Trigger is the one that reads the line.


## Called from each button's _init(): its name in the button list and the type it starts as.
func _quick_add(button_name: String, type: Types, description: String) -> void:
	event_name = button_name
	event_description = description
	trigger_type = type
	disable_editor_button = false # the plain Scene Trigger hides its button: these replace it
	event_sorting_index = 0 # at the top of the Cafe section, in the order index.gd lists them


func is_valid_event(_string: String) -> bool:
	return false # lines in the timeline always load as the plain Scene Trigger
