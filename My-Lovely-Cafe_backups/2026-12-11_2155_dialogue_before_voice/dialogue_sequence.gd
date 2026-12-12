@tool
extends Node3D
class_name DialogueSequence

@export var dialogue_entrance: StringName = &"idle"
@export_group("Dialogue") # color: #816da7
@export var follow_user: bool = false
@export var events: Array[DialogueEvent] = []
@export var replay_entrance_after_beat: bool = false
# Found by name, so they work in both dialogue boxes (the labels sit at
# DialogueDisplay/... in the old box and Root/Skeleton3D/Bone/DialogueDisplay/... in the new one)
@onready var speaker_label := find_child("SpeakerName", true, false) as Label3D
@onready var dialogue_label := find_child("DialogueText", true, false) as Label3D
@onready var animator := get_node_or_null("AnimationTree") as AnimationTree # the old box has none

@export_group("⚙️ Settings") # color: #424242
@export var characters_per_second: float = 30.0
## Pressing next while a line is still typing makes it type this many times faster.
## The line always finishes typing before a press can move on to the next one.
@export var speed_up_multiplier: float = 5.0
## After a BEAT, play the Dialogue Entrance animation again as the box comes back.
@export var scene_change_after_dialogue: bool = false:
	set(value):
		scene_change_after_dialogue = value
		notify_property_list_changed() 
@export var next_scene: PackedScene
@export var left_controller: XRController3D
@export var right_controller: XRController3D

func _validate_property(property: Dictionary) -> void:
	if property.name == "next_scene":
		if scene_change_after_dialogue:
			property.usage = PROPERTY_USAGE_DEFAULT
		else:
			property.usage = PROPERTY_USAGE_NO_EDITOR
	elif property.name == "dialogue_entrance":
		# get_node_or_null because @onready vars aren't filled in the editor
		var anim_tree := get_node_or_null("AnimationTree") as AnimationTree
		if anim_tree and anim_tree.tree_root is AnimationNodeStateMachine:
			var states := PackedStringArray()
			for node_name in (anim_tree.tree_root as AnimationNodeStateMachine).get_node_list():
				if node_name != &"Start" and node_name != &"End":
					states.append(String(node_name))
			property.hint = PROPERTY_HINT_ENUM
			property.hint_string = ",".join(states)
		else:
			# no AnimationTree in this dialogue box: nothing to pick, so hide the field
			property.usage = PROPERTY_USAGE_NO_EDITOR


func _ready() -> void:
	if Engine.is_editor_hint():
		return # editor: nothing to play or wire up
	_play_entrance()
	if left_controller:
		left_controller.button_pressed.connect(_on_button_pressed)
	if right_controller:
		right_controller.button_pressed.connect(_on_button_pressed)
	_show_current_beat()


# Plays the chosen entrance, then moves on to idle once it has finished.
func _play_entrance() -> void:
	if animator == null or not animator.tree_root is AnimationNodeStateMachine:
		return # this dialogue box has no state machine (the old box)
	var states := animator.tree_root as AnimationNodeStateMachine
	if dialogue_entrance == &"" or not states.has_node(dialogue_entrance):
		return # nothing picked, or a state this tree doesn't have
	animator.active = true
	var playback := animator.get("parameters/playback") as AnimationNodeStateMachinePlayback
	playback.start(dialogue_entrance)
	if dialogue_entrance != &"idle" and states.has_node(&"idle"):
		# the entrance -> idle transition is "At End", so travel waits for the entrance to finish
		playback.travel(&"idle")
	
var _event_index: int = 0
var _line_index: int = 0
var _in_beat := false # true while a BEAT has the dialogue box hidden
var _typing: Tween # the tween typing out the current line
var _line_typed := false # true once the current line has finished typing

func _on_button_pressed(action_name: String) -> void:
	if action_name == "trigger_click":
		advance()
func _show_current_beat() -> void:
	if _event_index >= events.size():
		_on_dialogue_finished()
		return

	var event := events[_event_index]
	if event is TextEvent:
		if speaker_label:
			speaker_label.text = event.character_id
		_type_line(event.events[_line_index])
	elif event is BEAT:
		_play_beat(event)
	elif event is EventTrigger:
		_play_trigger(event) # not awaited: a delayed trigger waits on its own...
		_next_event() # ...while the dialogue carries straight on
	elif event is WaitForInput:
		_wait_for_input(event)
	elif event is OptionsEvent:
		pass
	else:
		# Not playable yet: skip it rather than getting stuck here.
		push_warning("%s: skipping %s (DialogueSequence doesn't play this kind of event yet)"
				% [name, event.get_script().get_global_name() if event.get_script() else "an event"])
		_next_event()


# A BEAT: hide the whole dialogue box (window and text) for beat_length seconds, then bring it
# back and carry on with the next event. Trigger presses during the pause are ignored.
func _play_beat(beat: BEAT) -> void:
	_in_beat = true
	visible = false # hiding this node hides everything under it: the window mesh and the labels
	await get_tree().create_timer(maxf(beat.beat_length, 0.0)).timeout
	if not is_inside_tree():
		return # the scene changed while we were waiting
	visible = true
	_in_beat = false
	if replay_entrance_after_beat:
		_play_entrance()
	_next_event()


# An EventTrigger: fire it now, or after delay_time if Delayed Trigger is on.
func _play_trigger(trigger: EventTrigger) -> void:
	if trigger.delayed_trigger:
		await get_tree().create_timer(maxf(trigger.delay_time, 0.0)).timeout
		if not is_inside_tree():
			return # the scene changed while we were waiting
	trigger.play(self)


# A WaitForInput: keep the last line up until the player picks up / moves the item, then carry on.
# Trigger presses do nothing meanwhile, because advance() only moves TextEvents along.
func _wait_for_input(wait: WaitForInput) -> void:
	await wait.wait_until_done(self)
	if not is_inside_tree():
		return # the scene changed while we were waiting
	_next_event()


# Move on to the first line of the next event.
func _next_event() -> void:
	_line_index = 0
	_event_index += 1
	_show_current_beat()


func _on_dialogue_finished() -> void:
	if scene_change_after_dialogue:
		get_tree().change_scene_to_packed(next_scene)


func _type_line(line: String) -> void:
	if _typing:
		_typing.kill() # stop the previous line's typing if it was still going
	if dialogue_label == null:
		push_warning("%s: no DialogueText label found" % name)
		_line_typed = true # nothing to type, so don't block presses
		return
	dialogue_label.text = ""
	_line_typed = false

	var duration := line.length() / characters_per_second
	_typing = create_tween()
	_typing.tween_method(_reveal_up_to.bind(line), 0, line.length(), duration)
	_typing.finished.connect(_on_line_typed) # finished = the tween reached the end


# The current line has finished typing (on its own, or sped up). Now a press can move on.
func _on_line_typed() -> void:
	_line_typed = true
	if _event_index >= events.size() or not events[_event_index] is TextEvent:
		return
	# If that was the event's last line and a WaitForInput comes next, start waiting right away.
	# That way the player can do it while reading the line, without pressing next first.
	var event := events[_event_index] as TextEvent
	var next := _event_index + event.skip_ahead
	if _line_index >= event.events.size() - 1 and next < events.size() and events[next] is WaitForInput:
		_line_index = 0
		_event_index = next
		_show_current_beat() # the line stays on screen: a WaitForInput doesn't change the text


func _reveal_up_to(char_count: int, full_line: String) -> void:
	dialogue_label.text = full_line.substr(0, char_count)


func advance() -> void:
	if _in_beat or _event_index >= events.size():
		return # during a beat, presses do nothing
	var event := events[_event_index]
	if event is TextEvent:
		if not _line_typed:
			# Still typing: the press speeds it up (pressing again changes nothing),
			# and only a press after it has finished can move on.
			if _typing and _typing.is_valid():
				_typing.set_speed_scale(maxf(speed_up_multiplier, 1.0))
			return
		_line_index += 1
		if _line_index >= event.events.size():
			_line_index = 0
			_event_index += event.skip_ahead
		_show_current_beat()
