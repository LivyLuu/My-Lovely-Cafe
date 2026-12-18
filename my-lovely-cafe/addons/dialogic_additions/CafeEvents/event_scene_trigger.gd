@tool
class_name CafeSceneTriggerEvent
extends DialogicEvent
## Does something in the scene: reveal, hide or destroy nodes, send a SignalBus signal, play an
## animation, or walk a character along markers. The same as the EventTrigger in the normal
## dialogue box (it hands the work to an EventTrigger), but written in a Dialogic timeline.
## Nodes are named instead of dragged in: a path from the scene's root, or just a name.
## The dialogue carries straight on, except for Move To Mark: that one waits until the character gets
## there, unless "Move while talking" is ticked.

const Helpers := preload("cafe_dialogic_helpers.gd")

enum Types { REVEAL, HIDE, DESTROY, EMIT_SIGNAL, ANIMATION, MOVE_TO_MARK }

## What happens.
@export var trigger_type := Types.REVEAL
## Reveal / Hide / Destroy: the nodes (names, or paths from the scene's root).
@export var nodes: Array = []
## Emit Signal: the SignalBus signal to send (one that sends nothing, like start_day).
@export var signal_name := ""
## Animation: the node with the AnimationTree (or anything it's inside of, like a whole cat).
@export var target := ""
## Animation: which state of that AnimationTree to play.
@export var animation := ""
## Animation: keep playing it, instead of playing once and going back to what was playing before.
@export var loop_animation := false
## Move To Mark: the character to walk (like a whole cat).
@export var character := ""
## Move To Mark: where to walk, in order (Marker3Ds or any Node3D). At the last one the character
## turns to face the way it points (the arrow on move_to_mark.tscn).
@export var markers: Array = []
## Move To Mark: the animation on the way to each of those markers, in the same order.
## Empty = the walk animation.
@export var marker_animations: Array = []
## Move To Mark: walking speed in meters per second.
@export var walk_speed := 1.0
## Move To Mark: the animation while walking, and the one once it arrives (empty = keep walking anim).
@export var walk_animation := ""
@export var end_animation := ""
## Move To Mark: turn this on if the character walks backwards.
@export var flip_facing := false
## Move To Mark: which bone leads the way, like the Head. Empty = the model's +Z (and Flip).
@export var face_bone := ""
## Move To Mark: on = the dialogue carries on while the character walks.
## Off = it waits until the character has reached the last marker.
@export var move_while_talking := false
## Wait this many seconds before doing it. The dialogue carries on meanwhile (except for a
## Move To Mark without "Move while talking", which the dialogue waits for).
@export var delay := 0.0


#region --------- EXECUTE ---------
func _execute() -> void:
	var trigger := _build_trigger()
	if trigger_type == Types.MOVE_TO_MARK and not move_while_talking:
		if delay > 0.0:
			await dialogic.get_tree().create_timer(delay).timeout
		await trigger.play_and_wait(dialogic.get_tree().root)
		if not _still_playing():
			return # something else ended the dialogue while they were walking
	elif delay > 0.0:
		_play_later(trigger) # not awaited: like the normal box, the dialogue carries straight on
	else:
		trigger.play(dialogic.get_tree().root)
	finish()


func _play_later(trigger: EventTrigger) -> void:
	await dialogic.get_tree().create_timer(delay).timeout
	trigger.play(dialogic.get_tree().root)


# Is the dialogue still at this event?
func _still_playing() -> bool:
	var index := dialogic.current_event_idx
	var events := dialogic.current_timeline_events
	return index >= 0 and index < events.size() and events[index] == self


# An EventTrigger set up like this event. The paths it gets are full paths ("/root/..."), so it
# finds the nodes no matter where it starts looking from.
func _build_trigger() -> EventTrigger:
	var tree := dialogic.get_tree()
	var trigger := EventTrigger.new()
	match trigger_type:
		Types.REVEAL:
			trigger.triggered_event_type = EventTrigger.TriggeredEventType.REVEAL
			trigger.nodes_to_reveal = Helpers.paths_for(tree, nodes, event_name)
		Types.HIDE:
			trigger.triggered_event_type = EventTrigger.TriggeredEventType.HIDE
			trigger.nodes_to_hide = Helpers.paths_for(tree, nodes, event_name)
		Types.DESTROY:
			trigger.triggered_event_type = EventTrigger.TriggeredEventType.DESTROY
			trigger.nodes_to_destroy = Helpers.paths_for(tree, nodes, event_name)
		Types.EMIT_SIGNAL:
			trigger.triggered_event_type = EventTrigger.TriggeredEventType.EMIT_SIGNAL
			trigger.signal_to_emit = signal_name
		Types.ANIMATION:
			trigger.triggered_event_type = EventTrigger.TriggeredEventType.ANIMATION
			trigger.animation_tree = Helpers.path_for(tree, target, event_name)
			trigger.animation_to_play = animation
			trigger.loop_animation = loop_animation
		Types.MOVE_TO_MARK:
			trigger.triggered_event_type = EventTrigger.TriggeredEventType.MOVE_TO_MARK
			trigger.character_to_move = Helpers.path_for(tree, character, event_name)
			for i in markers.size():
				# one at a time, so a marker that can't be found doesn't shift the other ones' animations
				for path in Helpers.paths_for(tree, [markers[i]], event_name):
					trigger.path_markers.append(path)
					trigger.marker_animations.append(str(marker_animations[i]) if i < marker_animations.size() else "")
			trigger.walk_speed = walk_speed
			trigger.walk_animation = walk_animation
			trigger.end_animation = end_animation
			trigger.flip_facing = flip_facing
			trigger.face_bone = face_bone
	return trigger
#endregion ------------------------


#region --------- INITIALIZE ---------
func _init() -> void:
	event_name = "Scene Trigger"
	event_description = "Reveal, hide or destroy nodes, send a SignalBus signal, play an animation, or walk a character to markers."
	set_default_color("Color6")
	event_category = "Cafe"
	event_sorting_index = 0
	disable_editor_button = true # the quick-add buttons (Reveal, Hide...) replace this one


# Each type gets the Godot editor's own icon for it (an eye for Reveal, a trash can for
# Destroy...), so the buttons and blocks are easy to tell apart, even with the button list
# shrunk down to icons only.
const TYPE_ICONS := {
	Types.REVEAL: &"GuiVisibilityVisible",
	Types.HIDE: &"GuiVisibilityHidden",
	Types.DESTROY: &"Remove",
	Types.EMIT_SIGNAL: &"Signals",
	Types.ANIMATION: &"Animation",
	Types.MOVE_TO_MARK: &"Marker3D",
}


func _get_icon() -> Resource:
	# get_singleton, because writing EditorInterface directly would break the exported game
	if Engine.has_singleton(&"EditorInterface"):
		var theme: Theme = Engine.get_singleton(&"EditorInterface").get_editor_theme()
		var icon_name: StringName = TYPE_ICONS.get(trigger_type, &"")
		if theme and theme.has_icon(icon_name, &"EditorIcons"):
			return theme.get_icon(icon_name, &"EditorIcons")
	return load("res://addons/dialogic/Modules/Signal/icon.png")
#endregion ------------------------


#region --------- SAVING / LOADING ---------
# In the timeline's text it looks like: [scene_trigger type="hide" nodes="["Door", "Lamp"]"]
func get_shortcode() -> String:
	return "scene_trigger"


func get_shortcode_parameters() -> Dictionary:
	return {
		"type": {"property": "trigger_type", "default": Types.REVEAL, "suggestions": _type_suggestions},
		"nodes": {"property": "nodes", "default": []},
		"signal": {"property": "signal_name", "default": ""},
		"target": {"property": "target", "default": ""},
		"animation": {"property": "animation", "default": ""},
		"loop": {"property": "loop_animation", "default": false},
		"character": {"property": "character", "default": ""},
		"markers": {"property": "markers", "default": []},
		"marker_animations": {"property": "marker_animations", "default": []},
		"speed": {"property": "walk_speed", "default": 1.0},
		"walk_animation": {"property": "walk_animation", "default": ""},
		"end_animation": {"property": "end_animation", "default": ""},
		"flip": {"property": "flip_facing", "default": false},
		"face": {"property": "face_bone", "default": ""},
		"while_talking": {"property": "move_while_talking", "default": false},
		"delay": {"property": "delay", "default": 0.0},
	}


func _type_suggestions() -> Dictionary:
	return {
		"Reveal": {"value": Types.REVEAL, "text_alt": ["reveal", "show"]},
		"Hide": {"value": Types.HIDE, "text_alt": ["hide"]},
		"Destroy": {"value": Types.DESTROY, "text_alt": ["destroy", "delete"]},
		"Emit Signal": {"value": Types.EMIT_SIGNAL, "text_alt": ["signal", "emit_signal"]},
		"Animation": {"value": Types.ANIMATION, "text_alt": ["animation", "animate"]},
		"Move To Mark": {"value": Types.MOVE_TO_MARK, "text_alt": ["move", "move_to_mark"]},
	}
#endregion ------------------------


#region --------- EDITOR ---------
const NODE_LIST_FIELD := "res://addons/dialogic_additions/CafeEvents/field_node_list.tscn"
const MARKER_LIST_FIELD := "res://addons/dialogic_additions/CafeEvents/field_marker_list.tscn"
const NODE_PICK_FIELD := "res://addons/dialogic_additions/CafeEvents/field_node_pick.tscn"
const WHILE_TALKING_CHECKBOX := "res://addons/dialogic_additions/CafeEvents/field_move_while_talking.tscn"


func build_event_editor() -> void:
	add_header_edit("trigger_type", ValueType.FIXED_OPTIONS, {"options": [
		{"label": "Reveal", "value": Types.REVEAL},
		{"label": "Hide", "value": Types.HIDE},
		{"label": "Destroy", "value": Types.DESTROY},
		{"label": "Emit Signal", "value": Types.EMIT_SIGNAL},
		{"label": "Animation", "value": Types.ANIMATION},
		{"label": "Move To Mark", "value": Types.MOVE_TO_MARK},
	]})
	add_header_edit("signal_name", ValueType.DYNAMIC_OPTIONS, {"placeholder": "SignalBus signal",
			"mode": 3, "suggestions_func": Helpers.signal_suggestions}, "trigger_type == Types.EMIT_SIGNAL")
	# One-node boxes: Dialogic's dropdown plus drag and drop from the Scene dock (field_node_pick.tscn).
	add_header_edit("target", ValueType.CUSTOM, {"path": NODE_PICK_FIELD, "left_text": "on", "placeholder": "node (drag in)",
			"mode": 3, "suggestions_func": Helpers.node_suggestions}, "trigger_type == Types.ANIMATION")
	add_header_edit("animation", ValueType.DYNAMIC_OPTIONS, {"left_text": "play", "placeholder": "animation",
			"mode": 3, "suggestions_func": func(filter: String) -> Dictionary: return Helpers.animation_suggestions(filter, target)},
			"trigger_type == Types.ANIMATION")
	add_header_edit("character", ValueType.CUSTOM, {"path": NODE_PICK_FIELD, "left_text": "walk", "placeholder": "character (drag in)",
			"mode": 3, "suggestions_func": Helpers.node_suggestions}, "trigger_type == Types.MOVE_TO_MARK")

	# The lists of nodes use Dialogic's list field plus drag and drop from the Scene dock
	# (field_node_list.tscn). Typing a name or path in a box still works too.
	add_body_edit("nodes", ValueType.CUSTOM, {"path": NODE_LIST_FIELD, "left_text": "Nodes (drag in, or type names/paths):"},
			"trigger_type <= Types.DESTROY")
	add_body_edit("loop_animation", ValueType.BOOL, {"left_text": "Keep looping:"}, "trigger_type == Types.ANIMATION")
	add_body_edit("markers", ValueType.CUSTOM, {"path": MARKER_LIST_FIELD, "left_text": "Markers, in order (drag in):"},
			"trigger_type == Types.MOVE_TO_MARK")
	add_body_line_break("trigger_type == Types.MOVE_TO_MARK")
	add_body_edit("walk_speed", ValueType.NUMBER, {"left_text": "Speed:", "right_text": "m/s", "min": 0.01},
			"trigger_type == Types.MOVE_TO_MARK")
	add_body_edit("walk_animation", ValueType.DYNAMIC_OPTIONS, {"left_text": "Walk animation:", "placeholder": "(none)",
			"mode": 3, "suggestions_func": func(filter: String) -> Dictionary: return Helpers.animation_suggestions(filter, character)},
			"trigger_type == Types.MOVE_TO_MARK")
	add_body_edit("end_animation", ValueType.DYNAMIC_OPTIONS, {"left_text": "Then:", "placeholder": "(end animation)",
			"mode": 3, "suggestions_func": func(filter: String) -> Dictionary: return Helpers.animation_suggestions(filter, character)},
			"trigger_type == Types.MOVE_TO_MARK")
	add_body_edit("face_bone", ValueType.DYNAMIC_OPTIONS, {"left_text": "Face with:", "placeholder": "(pick the head bone)",
			"mode": 3, "suggestions_func": func(filter: String) -> Dictionary: return Helpers.bone_suggestions(filter, character),
			"tooltip": "The bone that should lead the way, like the Head. The character turns so it points where it walks."},
			"trigger_type == Types.MOVE_TO_MARK")
	# Only without a face bone: the bone already says which way is the front.
	add_body_edit("flip_facing", ValueType.BOOL, {"left_text": "Walks backwards (flip facing):"},
			"trigger_type == Types.MOVE_TO_MARK and face_bone.is_empty()")
	add_body_line_break()
	add_body_edit("move_while_talking", ValueType.CUSTOM, {"path": WHILE_TALKING_CHECKBOX,
			"tooltip": "On: the dialogue carries on while the character walks.\nOff: it waits until the character gets there."},
			"trigger_type == Types.MOVE_TO_MARK")
	add_body_edit("delay", ValueType.NUMBER, {"left_text": "Delay:", "right_text": "seconds", "min": 0.0})
#endregion ------------------------
