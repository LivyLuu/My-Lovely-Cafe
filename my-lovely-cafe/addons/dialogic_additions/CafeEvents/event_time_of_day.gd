@tool
class_name CafeTimeOfDayEvent
extends DialogicEvent
## Changes the time of day: fades the lights to day, midday or night. Drag in the lighting node
## (the 💡 with light_settings.gd on it), pick a time, and set how long the fade takes.
## The dialogue carries straight on: it doesn't wait for the wait time or the fade.

const Helpers := preload("cafe_dialogic_helpers.gd")
const NODE_PICK_FIELD := "res://addons/dialogic_additions/CafeEvents/field_node_pick.tscn"

## The lighting node (a name, or a path from the scene's root). Empty = the first one in the scene.
@export var light_node := ""
## The time to change to: a name from LightSettings.TimeOfDay, in small letters ("night").
@export var time_of_day := "day"
## How long the fade takes, in seconds. 0 = right away.
@export var transition := 2.0
## Wait this many seconds before the fade starts.
@export var wait_time := 0.0


#region --------- EXECUTE ---------
func _execute() -> void:
	var lights := _find_lights(dialogic.get_tree())
	if lights == null:
		push_warning("Dialogic Change Time Of Day: can't find a lighting node at '%s'" % light_node)
	elif not LightSettings.TimeOfDay.has(time_of_day.to_upper()):
		push_warning("Dialogic Change Time Of Day: the lights have no time called '%s'" % time_of_day)
	else:
		_change(lights, LightSettings.TimeOfDay[time_of_day.to_upper()], transition, wait_time)
	finish()


# Not awaited above, so the dialogue goes on while this waits.
func _change(lights: LightSettings, new_time: int, fade_seconds: float, wait_seconds: float) -> void:
	if wait_seconds > 0.0:
		await lights.get_tree().create_timer(wait_seconds).timeout
		if not is_instance_valid(lights) or not lights.is_inside_tree():
			return # the scene changed while we were waiting
	lights.change_time_of_day(new_time as LightSettings.TimeOfDay, fade_seconds)


# The lighting node that was dragged in, or the first one inside whatever was dragged in.
func _find_lights(tree: SceneTree) -> LightSettings:
	var node: Node = tree.current_scene if light_node.is_empty() else Helpers.find_node(tree, light_node)
	if node == null or node is LightSettings:
		return node as LightSettings
	var inside := node.find_children("*", "LightSettings", true, false)
	return inside[0] as LightSettings if inside else null
#endregion ------------------------


#region --------- INITIALIZE ---------
func _init() -> void:
	event_name = "Change Time Of Day"
	event_description = "Fades the lights to another time of day, like night. The dialogue carries on meanwhile."
	set_default_color("Color6")
	event_category = "Cafe"
	event_sorting_index = 0


func _get_icon() -> Resource:
	# get_singleton, because writing EditorInterface directly would break the exported game
	if Engine.has_singleton(&"EditorInterface"):
		var theme: Theme = Engine.get_singleton(&"EditorInterface").get_editor_theme()
		if theme and theme.has_icon(&"DirectionalLight3D", &"EditorIcons"):
			return theme.get_icon(&"DirectionalLight3D", &"EditorIcons")
	return load("res://addons/dialogic/Modules/Wait/icon.svg")
#endregion ------------------------


#region --------- SAVING / LOADING ---------
# In the timeline's text it looks like: [time_of_day light="💡" time="night" transition="5.0"]
func get_shortcode() -> String:
	return "time_of_day"


func get_shortcode_parameters() -> Dictionary:
	return {
		"light": {"property": "light_node", "default": ""},
		"time": {"property": "time_of_day", "default": "day"},
		"transition": {"property": "transition", "default": 2.0},
		"wait": {"property": "wait_time", "default": 0.0},
	}
#endregion ------------------------


#region --------- EDITOR ---------
func build_event_editor() -> void:
	add_header_edit("light_node", ValueType.CUSTOM, {"path": NODE_PICK_FIELD, "left_text": "Change", "placeholder": "lighting node (drag in)",
			"mode": 3, "suggestions_func": Helpers.node_suggestions})
	# Read from light_settings.gd, so a time you add to its TimeOfDay list shows up here by itself.
	var times := []
	for time: String in LightSettings.TimeOfDay:
		times.append({"label": time.capitalize(), "value": time.to_lower()})
	add_header_edit("time_of_day", ValueType.FIXED_OPTIONS, {"left_text": "to", "options": times})
	add_header_edit("transition", ValueType.NUMBER, {"left_text": "over", "right_text": "seconds", "min": 0.0})
	add_header_edit("wait_time", ValueType.NUMBER, {"left_text": "after waiting", "right_text": "seconds", "min": 0.0})
#endregion ------------------------
