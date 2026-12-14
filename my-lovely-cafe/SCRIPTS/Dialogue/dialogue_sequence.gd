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
@onready var voice_player := find_child("Voice", true, false) as AudioStreamPlayer3D # the speaker's voice comes out of this

@export_group("⚙️ Settings") # color: #424242
@export var characters_per_second: float = 30.0
## Pressing next while a line is still typing makes it type this many times faster.
## The line always finishes typing before a press can move on to the next one.
@export var speed_up_multiplier: float = 5.0
## On: the player has to POINT at the dialogue box and pull the trigger to go to the next line,
## so a stray trigger press (like grabbing a cup) can't skip anything. The click lands on the
## box's PointTarget (a StaticBody3D on layer 21 "Pointable Objects", which XR Tools' pointer hits).
## Off: a trigger press anywhere moves the dialogue on (the old way).
@export var point_to_advance: bool = true
## After a BEAT, play the Dialogue Entrance animation again as the box comes back.
@export var scene_change_after_dialogue: bool = false:
	set(value):
		scene_change_after_dialogue = value
		notify_property_list_changed() 
@export var next_scene: PackedScene
@export var left_controller: XRController3D
@export var right_controller: XRController3D
@export_subgroup("Voice")
## The shortest time (seconds) between voice sounds while a line types. Lower = chattier.
@export var voice_gap: float = 0.1
## How much of the speaker's voice clip plays each time, in seconds. Grandpa's clip is three
## "mrrp"s of about 0.15 s each, so 0.15 plays just the first one.
@export var voice_blip_length: float = 0.15
## Random pitch change on each sound so it doesn't sound robotic. 0.1 = up to 10% higher or lower.
@export_range(0.0, 0.5, 0.01) var voice_pitch_variation: float = 0.1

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
	_hook_up_next_input()
	if voice_player == null: # a dialogue box with no Voice node (like the old box): make one
		voice_player = AudioStreamPlayer3D.new()
		voice_player.name = "Voice"
		add_child(voice_player)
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
var _line_number := 0 # goes up every time a line starts, so an old disappear timer can tell it's out of date
var _hidden_by_disappear := false # true while a Text event's "disappear at text end" has the box hidden

# Decides what moves the dialogue on: pointing at the box and clicking, or the trigger anywhere.
func _hook_up_next_input() -> void:
	var point_target := find_child("PointTarget", true, false)
	if point_to_advance and point_target and point_target.has_signal("pointer_event"):
		point_target.pointer_event.connect(_on_pointer_event)
		return
	if point_to_advance:
		# no PointTarget in this box: fall back to the trigger anywhere so the dialogue can't get stuck
		push_warning("%s: Point To Advance is on, but this box has no PointTarget. Using the trigger anywhere." % name)
	if left_controller:
		left_controller.button_pressed.connect(_on_button_pressed)
	if right_controller:
		right_controller.button_pressed.connect(_on_button_pressed)

# XR Tools' pointer reports everything it does to the thing it's pointing at: entered, moved,
# pressed, released, exited. Only "pressed" (trigger pulled while pointing at the box) means next.
func _on_pointer_event(event: XRToolsPointerEvent) -> void:
	if event.event_type == XRToolsPointerEvent.Type.PRESSED:
		advance()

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
		_use_voice_of(event.character_id)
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
	_line_number += 1
	if _hidden_by_disappear: # "disappear at text end" hid the box: a new line brings it back
		_hidden_by_disappear = false
		visible = true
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
	var last_line := _line_index >= event.events.size() - 1
	if last_line and event.disappear_at_text_end:
		_disappear_after(event.disappear_after_seconds) # not awaited: presses still work meanwhile
	var next := _event_index + event.skip_ahead
	if last_line and next < events.size() and events[next] is WaitForInput:
		_line_index = 0
		_event_index = next
		_show_current_beat() # the line stays on screen: a WaitForInput doesn't change the text


# A Text event with "disappear at text end": hide the box `seconds` after its last line finished
# typing. The dialogue doesn't move on by itself: the box stays hidden until the next line shows
# (after a press, or after a WaitForInput is done), and that line brings it back.
func _disappear_after(seconds: float) -> void:
	var line_at_start := _line_number
	await get_tree().create_timer(maxf(seconds, 0.0)).timeout
	if not is_inside_tree() or line_at_start != _line_number or _in_beat:
		return # the player already moved on to a new line (or a BEAT is running): leave the box alone
	_hidden_by_disappear = true
	visible = false


func _reveal_up_to(char_count: int, full_line: String) -> void:
	var shown_before := dialogue_label.text.length()
	dialogue_label.text = full_line.substr(0, char_count)
	if char_count > shown_before:
		_voice_for_letters(full_line.substr(shown_before, char_count - shown_before)) # the letters that just appeared


#region --------- VOICE ---------
const QUIET_CHARACTERS := " \t\n.,!?;:-'\"()…~*" # typing these makes no sound

var _next_voice_msec := 0 # the earliest time (Time.get_ticks_msec) the next voice sound may play
var _voice_id := 0 # counts sounds, so an older sound's stop timer can't cut off a newer one

# Puts the speaker's voice (from their CharacterData in the Characters autoload) into the Voice player.
func _use_voice_of(speaker: String) -> void:
	if voice_player == null:
		return
	voice_player.stream = null # stays quiet if this speaker has no voice
	for character in Characters.characters:
		if character and character.display_name == speaker:
			voice_player.stream = character.voice
			return

# Gets the letters that just appeared. Plays one short voice sound if there's a real letter
# among them and at least voice_gap seconds have passed since the last sound.
func _voice_for_letters(new_letters: String) -> void:
	if voice_player == null or voice_player.stream == null:
		return
	if Time.get_ticks_msec() < _next_voice_msec:
		return # too soon: even sped-up text only makes one sound per voice_gap
	var has_letter := false
	for letter in new_letters:
		if not QUIET_CHARACTERS.contains(letter):
			has_letter = true
			break
	if not has_letter:
		return
	_next_voice_msec = Time.get_ticks_msec() + int(voice_gap * 1000.0)
	voice_player.pitch_scale = 1.0 + randf_range(-voice_pitch_variation, voice_pitch_variation)
	voice_player.play()
	# Only play the start of the clip: stop it after voice_blip_length, unless a newer sound took over.
	_voice_id += 1
	var my_id := _voice_id
	await get_tree().create_timer(voice_blip_length).timeout
	if my_id == _voice_id and is_instance_valid(voice_player):
		voice_player.stop()
#endregion ------------------------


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
