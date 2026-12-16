@tool
extends DialogicIndexer
## Tells Dialogic about the cafe's own timeline events. They show up in Dialogic's event list
## under "Cafe". (Dialogic looks in addons/dialogic_additions/ for folders with an index.gd.)


func _get_events() -> Array:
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
		this_folder.path_join("event_wait_for_item.gd"),
		this_folder.path_join("event_beat.gd"),
		this_folder.path_join("event_hide_after_line.gd"),
	]
