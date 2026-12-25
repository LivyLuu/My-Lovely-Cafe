@tool
extends DialogicIndexer
## Tells Dialogic about the cafe's own timeline events. They show up in Dialogic's event list
## under "Cafe". (Dialogic looks in addons/dialogic_additions/ for folders with an index.gd.)


func _get_events() -> Array:
	_put_cafe_choice_first()
	return [
		# Quick-add buttons, one per Scene Trigger type (in this order in the button list).
		# They save as a plain Scene Trigger, see cafe_trigger_shortcut.gd.
		this_folder.path_join("event_reveal.gd"),
		this_folder.path_join("event_hide.gd"),
		this_folder.path_join("event_destroy.gd"),
		this_folder.path_join("event_emit_signal.gd"),
		this_folder.path_join("event_animation.gd"),
		this_folder.path_join("event_move_to_mark.gd"),
		# The plain Scene Trigger: no button of its own, but it's what reads [scene_trigger] lines.
		# Keep it after the quick-add ones: Dialogic's text editor uses the last event it finds
		# for a shortcode, and that should be this one.
		this_folder.path_join("event_scene_trigger.gd"),
		this_folder.path_join("event_time_of_day.gd"),
		this_folder.path_join("event_scene_change.gd"),
		this_folder.path_join("event_wait_for_item.gd"),
		this_folder.path_join("event_beat.gd"),
		this_folder.path_join("event_hide_after_line.gd"),
		# Dialogic's Text event plus the "Show next UI" checkbox. Keep it last: a text event says
		# "that's mine" to any line, so everything else has to get its turn first.
		this_folder.path_join("event_text_next_ui.gd"),
	]


# Swaps in our Choice event (Dialogic's, plus the "Options on side" checkbox) without editing
# Dialogic. Dialogic reads a timeline line with the first event in its list that says "that's
# mine", so ours goes right in front of Dialogic's own Choice. Dialogic's stays in the list (its
# settings page looks for it), but without a button, so there's only one Choice button.
# This runs while Dialogic fills that list: its own events are already in, ours are next.
func _put_cafe_choice_first() -> void:
	var events := DialogicResourceUtil.event_cache
	for event in events:
		if event is CafeChoiceEvent:
			return # already swapped
	for i in events.size():
		if events[i] is DialogicChoiceEvent:
			events[i].disable_editor_button = true
			events.insert(i, CafeChoiceEvent.new())
			return
