@tool
class_name CafeSceneChangeEvent
extends DialogicEvent
## Ends the dialogue and goes to another scene, right away or after a few seconds.
## It starts when the dialogue reaches it, so after a line that means once the player has clicked
## that line away. While it counts down the last line stays up, and clicking doesn't skip it.
## Nothing after it in the timeline plays, because the dialogue is over.

const WAIT_CHECKBOX := "res://addons/dialogic_additions/CafeEvents/field_wait_first.tscn"
const SCENE_BOX := "res://addons/dialogic_additions/CafeEvents/field_scene_file.tscn"

## The scene to go to.
@export var scene := ""
## On: wait first, then change. Off: change right away.
@export var wait_first := false
## How long to wait, in seconds.
@export var wait_time := 3.0


#region --------- EXECUTE ---------
func _execute() -> void:
	if not ResourceLoader.exists(scene, "PackedScene"):
		push_warning("Dialogic Scene Change: there's no scene at '%s', so staying here" % scene)
		finish() # carry on with the dialogue, instead of getting stuck
		return
	if wait_first and wait_time > 0.0:
		await dialogic.get_tree().create_timer(wait_time).timeout
		if not _still_playing():
			return # something else ended the dialogue meanwhile (like going back to the menu)
	# Dialogic keeps running from scene to scene, so end this timeline before leaving. Otherwise
	# the next scene's dialogue box would think it's still in the middle of this one.
	var tree := dialogic.get_tree()
	var path := scene
	await dialogic.end_timeline(true)
	tree.change_scene_to_file(path)


# Is the dialogue still at this event?
func _still_playing() -> bool:
	var index := dialogic.current_event_idx
	var events := dialogic.current_timeline_events
	return index >= 0 and index < events.size() and events[index] == self
#endregion ------------------------


#region --------- INITIALIZE ---------
func _init() -> void:
	event_name = "Scene Change"
	event_description = "Ends the dialogue and goes to another scene, right away or after some seconds."
	set_default_color("Color6")
	event_category = "Cafe"
	event_sorting_index = 0


func _get_icon() -> Resource:
	# get_singleton, because writing EditorInterface directly would break the exported game
	if Engine.has_singleton(&"EditorInterface"):
		var theme: Theme = Engine.get_singleton(&"EditorInterface").get_editor_theme()
		if theme and theme.has_icon(&"PackedScene", &"EditorIcons"):
			return theme.get_icon(&"PackedScene", &"EditorIcons")
	return load("res://addons/dialogic/Modules/Jump/icon_jump.png")
#endregion ------------------------


#region --------- SAVING / LOADING ---------
# In the timeline's text it looks like: [scene_change scene="res://Cafe.tscn" wait="true" seconds="5.0"]
func get_shortcode() -> String:
	return "scene_change"


func get_shortcode_parameters() -> Dictionary:
	return {
		"scene": {"property": "scene", "default": "", "ext_file": true}, # ext_file: it's a file this timeline needs
		"wait": {"property": "wait_first", "default": false},
		"seconds": {"property": "wait_time", "default": 3.0},
	}
#endregion ------------------------


#region --------- EDITOR ---------
func build_event_editor() -> void:
	add_header_edit("scene", ValueType.CUSTOM, {"path": SCENE_BOX, "left_text": "Change scene to", "placeholder": "scene (drag in)",
			"file_filter": "*.tscn, *.scn; Scene Files",
			"tooltip": "Drag a scene in from the FileSystem dock, or click the folder."})
	add_header_edit("wait_first", ValueType.CUSTOM, {"path": WAIT_CHECKBOX,
			"tooltip": "On: wait this many seconds, then change. Off: change right away."})
	add_header_edit("wait_time", ValueType.NUMBER, {"right_text": "seconds", "min": 0.0}, "wait_first")
#endregion ------------------------
