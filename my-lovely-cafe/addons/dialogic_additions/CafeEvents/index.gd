@tool
extends DialogicIndexer
## Tells Dialogic about the cafe's own timeline events. They show up in Dialogic's event list
## under "Cafe". (Dialogic looks in addons/dialogic_additions/ for folders with an index.gd.)


func _get_events() -> Array:
	return [
		this_folder.path_join("event_scene_trigger.gd"),
		this_folder.path_join("event_wait_for_item.gd"),
		this_folder.path_join("event_beat.gd"),
		this_folder.path_join("event_hide_after_line.gd"),
	]
