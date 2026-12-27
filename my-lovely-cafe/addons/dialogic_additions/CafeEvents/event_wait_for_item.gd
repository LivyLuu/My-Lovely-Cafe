@tool
class_name CafeWaitForItemEvent
extends DialogicEvent
## Pauses the dialogue until the player does something with an item: picks it up, moves it, or
## presses a button, or until something enters its collision. The same as the WaitForInput in the
## normal dialogue box (it hands the work to a WaitForInput), but written in a Dialogic timeline.
## It can also wait until a SignalBus signal is sent.
## Put it right after a line: the 3D box starts waiting as soon as that line has finished typing,
## so the player can do it while reading, and clicking the box doesn't skip the wait.

const Helpers := preload("cafe_dialogic_helpers.gd")

# The first four are in the same order as WaitForInput.WaitFor, so the number can be handed straight
# over. SIGNAL is only in this event: it doesn't need an item, so it doesn't use a WaitForInput.
enum WaitFor { PICKED_UP, MOVED, BUTTON_PRESSED, ENTERED, SIGNAL }

## The item to wait on (a name, or a path from the scene's root). For Button Pressed: the button,
## or the whole station it's in (like the coffee maker). For Entered: the Area3D or solid body.
@export var item := ""
## Picked Up: an XR Tools pickable. Moved: anything. Button Pressed: an XR Tools area button.
## Entered: something goes inside an Area3D (its Collision Mask decides what), or touches a solid.
## Signal: a signal in signal_bus.gd is sent, by any script or by an Emit Signal event.
@export var wait_for := WaitFor.PICKED_UP
## Moved: how far (meters) it has to move to count.
@export var move_distance := 0.05
## Signal: the name of the SignalBus signal to wait for.
@export var signal_name := ""


#region --------- EXECUTE ---------
func _execute() -> void:
	if wait_for == WaitFor.SIGNAL:
		if SignalBus.has_signal(signal_name):
			await Signal(SignalBus, signal_name) # pauses here until something sends the signal
		else:
			push_warning("Dialogic %s: SignalBus has no signal called '%s', so not waiting" % [event_name, signal_name])
		finish()
		return

	var tree := dialogic.get_tree()
	var waiter := WaitForInput.new()
	waiter.wait_for = int(wait_for) as WaitForInput.WaitFor
	waiter.item = Helpers.path_for(tree, item, event_name) # a full path: found from anywhere
	waiter.move_distance = move_distance
	if not waiter.item.is_empty():
		await waiter.wait_until_done(tree.root)
	finish()
#endregion ------------------------


#region --------- INITIALIZE ---------
func _init() -> void:
	event_name = "Wait For Input"
	event_description = "Waits until the player picks up or moves an item, presses a button, something enters a collision, or a signal is sent. Clicking the box doesn't skip it."
	set_default_color("Color5")
	event_category = "Cafe"
	event_sorting_index = 1


func _get_icon() -> Resource:
	return load("res://addons/dialogic/Modules/WaitInput/icon.svg")
#endregion ------------------------


#region --------- SAVING / LOADING ---------
# In the timeline's text it looks like: [wait_for_item item="GlassPickup" wait_for="picked_up"]
func get_shortcode() -> String:
	return "wait_for_item"


func get_shortcode_parameters() -> Dictionary:
	return {
		"item": {"property": "item", "default": ""},
		"wait_for": {"property": "wait_for", "default": WaitFor.PICKED_UP, "suggestions": _wait_for_suggestions},
		"distance": {"property": "move_distance", "default": 0.05},
		"signal": {"property": "signal_name", "default": ""},
	}


func _wait_for_suggestions() -> Dictionary:
	return {
		"Picked Up": {"value": WaitFor.PICKED_UP, "text_alt": ["picked_up", "pickup"]},
		"Moved": {"value": WaitFor.MOVED, "text_alt": ["moved", "move"]},
		"Button Pressed": {"value": WaitFor.BUTTON_PRESSED, "text_alt": ["button_pressed", "button"]},
		"Entered": {"value": WaitFor.ENTERED, "text_alt": ["entered", "collision"]},
		"Signal": {"value": WaitFor.SIGNAL, "text_alt": ["signal"]},
	}
#endregion ------------------------


#region --------- EDITOR ---------
func build_event_editor() -> void:
	add_header_label("Wait until")
	# Dialogic's dropdown plus drag and drop: drag the item in from the Scene dock.
	add_header_edit("item", ValueType.CUSTOM, {"path": "res://addons/dialogic_additions/CafeEvents/field_node_pick.tscn",
			"placeholder": "item (drag in)", "mode": 3, "suggestions_func": Helpers.node_suggestions}, "wait_for != WaitFor.SIGNAL")
	add_header_edit("signal_name", ValueType.DYNAMIC_OPTIONS, {"placeholder": "SignalBus signal",
			"mode": 3, "suggestions_func": _signal_suggestions}, "wait_for == WaitFor.SIGNAL")
	add_header_edit("wait_for", ValueType.FIXED_OPTIONS, {"options": [
		{"label": "is picked up", "value": WaitFor.PICKED_UP},
		{"label": "is moved", "value": WaitFor.MOVED},
		{"label": "is pressed (button)", "value": WaitFor.BUTTON_PRESSED},
		{"label": "is entered (collision)", "value": WaitFor.ENTERED},
		{"label": "is sent (signal)", "value": WaitFor.SIGNAL},
	], "tooltip": "is entered (collision):\nAn Area3D waits until something goes inside it. Its Collision Mask decides what counts.\nA solid thing (a cat, a counter) waits until something new touches it.\n\nis sent (signal):\nWaits until a signal from signal_bus.gd is sent. It has to be sent after the wait starts."})
	add_body_edit("move_distance", ValueType.NUMBER, {"left_text": "Counts as moved after:", "right_text": "meters",
			"min": 0.0, "step": 0.01}, "wait_for == WaitFor.MOVED")


# Every signal in signal_bus.gd. (Emit Signal's dropdown leaves out the ones that send something
# along, like cup_filled, because it can't fill that in. Waiting for those works fine.)
func _signal_suggestions(filter: String) -> Dictionary:
	var result := {}
	# the autoload setting is "*uid://..." (the * means "make it a global"): strip it to get the file
	var bus := load(str(ProjectSettings.get_setting("autoload/SignalBus", "")).trim_prefix("*")) as Script
	for info in bus.get_script_signal_list():
		if filter.is_empty() or filter.to_lower() in info.name.to_lower():
			result[info.name] = {"value": info.name}
	return result
#endregion ------------------------
