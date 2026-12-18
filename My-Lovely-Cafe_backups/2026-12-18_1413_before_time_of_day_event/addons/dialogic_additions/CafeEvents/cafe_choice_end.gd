@tool
extends "res://addons/dialogic/Modules/Choice/ui_choice_end.gd"
## The "+ Add Choice" button under a choice. The same as Dialogic's, except that the choice it adds
## is the Cafe one (event_choice_on_side.gd), so new choices have the "Options on side" checkbox.


func _on_add_choice_pressed() -> void:
	var timeline := find_parent("VisualEditor")
	if timeline:
		var resource := CafeChoiceEvent.new()
		resource.created_by_button = true # puts the cursor in the new choice's text box
		timeline.add_event_undoable(resource, get_parent().get_index() + 1)
		timeline.indent_events()
		timeline.something_changed()
		resource.created_by_button = false # so a redo doesn't grab the cursor again
