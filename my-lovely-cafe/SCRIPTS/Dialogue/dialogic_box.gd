@tool
extends DialogueSequence
class_name DialogicBox
## Your 3D dialogue box, played by a Dialogic timeline instead of the Events list.
##
## Dialogic does the STORY: lines, choices, conditions, variables, jumps, waits and signals, all
## written in Dialogic's timeline editor (that's where branching trees live).
## This box does the SHOWING, with everything the normal box has: typing, voice blips, speed-up,
## point-to-advance and the entrance animation (it extends DialogueSequence, so it reuses them).
##
## How the two talk to each other:
##   Dialogic -> box:  about_to_show_text + text_started (a line), question_shown (choices),
##                     event_handled (a [wait] that hides the box), signal_event ([signal] lines)
##   box -> Dialogic:  Text.text_finished when our typing is done (Dialogic's own 2D text would
##                     normally say that), Inputs.handle_input() for "next",
##                     Choices._on_choice_selected() when a choice button is clicked.
## Only one DialogicBox should be in a scene at a time: Dialogic plays one timeline at once.

const CHOICE_BUTTON_SCENE := preload("res://! PREFABS/dialogue_choice_button.tscn")
const HAND_CHOICES_SCENE := preload("res://! PREFABS/UI/hand_choices.tscn")
const AWAITING_SCENE := preload("res://! PREFABS/dialogue_awaiting_response.tscn")
const NEXT_UI_NAME := "LoadNextUI" # the mesh in MAIN_DIALOGUE_MANAGER that "Show next UI" shows and hides
const TAG_PATTERN := "\\[[^\\]]*\\]" # Dialogic's [pause], [color] etc. A Label3D can't show them.

## Sent for every [signal arg="..."] line in the timeline, so scene scripts can react to it.
signal dialogic_signal(argument: Variant)

@export_group("Dialogic") # color: #816da7
## Opens this box's timeline (below) in the Dialogic tab, so you can edit it.
@export_tool_button("Open in Dialogic", "Edit") var open_in_dialogic_button: Callable = _open_in_dialogic
## The Dialogic timeline to play: its name in Dialogic, like "dialogic_vr_test".
@export var timeline_name: String = ""
## Start the timeline as soon as the box is ready. Leave off when a scene script starts it
## (the dialogic test cutscene does, after VR has started and the player is facing the right way).
@export var start_on_ready: bool = false
## Dialogic speaker name -> your CharacterData display name, for when the two differ.
## The voice comes from your CharacterData (the Characters autoload), like in the normal box.
@export var voice_names: Dictionary[String, String] = {"Grandpa Cat": "Grandfather Cat"}
## How far apart choice buttons are, and how far below the box's center the first one sits.
@export var choice_spacing: float = 0.22
@export var first_choice_height: float = -0.55
## For questions with "Options on side" ticked in Dialogic: how far right of the box's center the
## choice buttons are. The box reaches about 1.4 to the right and a button is 1.42 wide.
@export var side_choice_distance: float = 2.2
## For questions with "Choices on hand" ticked: how far the box rises while the player picks, so the
## "awaiting player response . . ." bar under it isn't hidden behind the speaker's head (0 = stay put).
@export var hand_choice_rise: float = 0.36

var _tag_regex := RegEx.new()
var _choices_showing := false
var _choice_buttons: Array[Node3D] = []
var _next_ui: Node3D # the LoadNextUI mesh, for lines with "Show next UI" ticked (null if there's none)
var _hand_choices: Node3D # the options on the left hand, for "Choices on hand" (made the first time)
var _waiting_for_hand := {} # a "Choices on hand" question that's at the box until the hand wakes up
var _awaiting: Node3D # the "awaiting player response . . ." bar, while it's showing
var _hidden_by_wait := false # true while a [wait] has the box hidden
var _full_line := "" # the current line without tags, so an appended part ([n+]) can add onto it
var _hide_after_next_line := -1.0 # seconds, set by a "Hide Box After Line" event (-1 = off)
var _pauses: Array[Dictionary] = [] # the [pause=1] tags in the current line: where, and how long
var _slide: Tween # slides the box for "Translate Dialogue Box on choice prompt"
var _slide_seconds := 0.5
var _slid_away := false # true from the start of a slide until the box is back where it belongs
var _home := Vector3.ZERO # where that is


# The Events list belongs to the normal box: here the timeline replaces it, so hide it.
func _validate_property(property: Dictionary) -> void:
	super._validate_property(property)
	if property.name == "events":
		property.usage = PROPERTY_USAGE_NO_EDITOR


# The "Open in Dialogic" button. Editor only.
func _open_in_dialogic() -> void:
	if not Engine.has_singleton(&"EditorInterface"):
		return
	if timeline_name.is_empty():
		push_warning("%s: type a Timeline Name first, then press Open in Dialogic." % name)
		return
	var timeline: Resource = null
	if "://" in timeline_name: # a file path, like "res://DIALOGUE/demo_tutorial.dtl"
		if ResourceLoader.exists(timeline_name):
			timeline = load(timeline_name)
	else: # a name from Dialogic's list, like "dialogic_vr_test"
		timeline = DialogicResourceUtil.get_timeline_resource(timeline_name)
	if timeline == null:
		push_warning("%s: no Dialogic timeline called \"%s\"." % [name, timeline_name])
		return
	# get_singleton, because writing EditorInterface directly would break the exported game
	var editor = Engine.get_singleton(&"EditorInterface")
	editor.edit_resource(timeline) # Dialogic's editor plugin picks this up and opens the timeline
	editor.set_main_screen_editor("Dialogic") # and switch to the Dialogic tab at the top


func _ready() -> void:
	if Engine.is_editor_hint():
		return # editor: nothing to play or wire up
	_tag_regex.compile(TAG_PATTERN)
	add_to_group(&"dialogic_box") # how the Cafe Dialogic events (Beat, Hide Box After Line...) find this box
	_hook_up_next_input() # point at the box + trigger (or trigger anywhere), same as the normal box
	if voice_player == null: # a box with no Voice node: make one
		voice_player = AudioStreamPlayer3D.new()
		voice_player.name = "Voice"
		add_child(voice_player)
	if speaker_label:
		speaker_label.text = ""
	if dialogue_label:
		dialogue_label.text = ""
	visible = false # appears when the timeline starts
	_next_ui = find_child(NEXT_UI_NAME, true, false) as Node3D
	_show_next_ui(false) # so it can stay visible in the editor while you work on it

	Dialogic.timeline_started.connect(_on_timeline_started)
	Dialogic.timeline_ended.connect(_on_timeline_ended)
	Dialogic.Text.about_to_show_text.connect(_on_about_to_show_text)
	Dialogic.Text.text_started.connect(_on_text_started)
	Dialogic.Choices.question_shown.connect(_on_question_shown)
	Dialogic.Choices.choice_selected.connect(_on_choice_selected)
	Dialogic.event_handled.connect(_on_event_handled)
	Dialogic.signal_event.connect(_on_signal_event)

	if Dialogic.current_timeline:
		_on_timeline_started() # a timeline was already running before this box was ready
	elif start_on_ready and not timeline_name.is_empty():
		Dialogic.start_timeline(timeline_name)


#region --------- TIMELINE ---------
func _on_timeline_started() -> void:
	_hidden_by_wait = false
	visible = true
	_play_entrance()


func _on_timeline_ended() -> void:
	_clear_choices()
	visible = false
	_show_next_ui(false)
	_slide_box_home(true) # nobody sees it, so no need to slide
	if speaker_label:
		speaker_label.text = ""
	if dialogue_label:
		dialogue_label.text = ""
	_on_dialogue_finished() # the normal box's "Scene Change After Dialogue" still works


# [wait] hides the box while it waits (Dialogic's "Hide text" option, on by default), like a BEAT.
# [wait_input] does NOT hide it here: it waits for a click, and you click by pointing at the box.
func _on_event_handled(event: DialogicEvent) -> void:
	if event is DialogicWaitEvent and (event as DialogicWaitEvent).hide_text:
		_hidden_by_wait = true
		visible = false


func _on_signal_event(argument: Variant) -> void:
	print("%s: Dialogic signal \"%s\"" % [name, argument])
	dialogic_signal.emit(argument)
#endregion ------------------------


#region --------- LINES ---------
# A new line is about to show: set the speaker's name and voice, and bring the box back if a
# [wait] hid it.
func _on_about_to_show_text(info: Dictionary) -> void:
	var character := info.get("character") as DialogicCharacter
	var speaker := Dialogic.Text.get_character_name_parsed(character) if character else ""
	if speaker_label:
		speaker_label.text = speaker
	_use_voice_of(voice_names.get(speaker, speaker))
	# The "Show next UI" checkbox of the line that's about to play (event_text_next_ui.gd).
	var line_event: DialogicEvent = Dialogic.current_timeline_events[Dialogic.current_event_idx]
	_show_next_ui(line_event.get("show_next_ui") == true)
	if _hidden_by_wait:
		_hidden_by_wait = false
		visible = true
		if replay_entrance_after_beat:
			_play_entrance()


# The LoadNextUI mesh: .show() or .hide().
func _show_next_ui(on: bool) -> void:
	if _next_ui:
		_next_ui.visible = on


# Dialogic has the line ready: type it out with the normal box's typing (voice blips included).
func _on_text_started(info: Dictionary) -> void:
	var line := _tag_regex.sub(String(info.get("text", "")), "", true)
	var starts_at := 0
	if info.get("append", false):
		starts_at = _full_line.length()
		line = _full_line + line # an [n+] part adds onto the line already showing
	_full_line = line
	_pauses = _find_pauses(starts_at)
	_type_line(line)
	if _line_typed:
		_on_line_typed.call_deferred() # nothing to type (no label): tell Dialogic right away


# Dialogic cuts [pause=1] out of the text, but remembers where it was and for how long.
func _find_pauses(starts_at: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for effect: Dictionary in Dialogic.Text.parsed_text_effect_info:
		if effect["execution_info"]["callable"].get_method() != &"effect_pause":
			continue # some other tag, like [speed]
		var value := String(effect["value"]).trim_suffix("!")
		found.append({
			"at": starts_at + int(effect["index"]), # how many letters come before the pause
			"seconds": float(value) if value else 0.5, # a plain [pause] is half a second
		})
	return found


# Types like the normal box, but stops for a moment at each [pause].
func _type_line(line: String) -> void:
	super(line)
	if _pauses.is_empty() or dialogue_label == null:
		return
	_typing.kill() # swap the normal typing for one with the pauses in it
	_typing = create_tween()
	var from := 0
	for pause in _pauses:
		_type_part(line, from, pause.at)
		_typing.tween_interval(pause.seconds)
		from = pause.at
	_type_part(line, from, line.length())
	_typing.finished.connect(_on_line_typed)


func _type_part(line: String, from: int, to: int) -> void:
	if to > from:
		_typing.tween_method(_reveal_up_to.bind(line), from, to, (to - from) / characters_per_second)


# Our typing finished (on its own, or sped up). Dialogic is waiting to hear this: its own 2D text
# node would normally say it, but our text is a Label3D, so we say it instead. Without this the
# timeline would wait forever.
func _on_line_typed() -> void:
	_line_typed = true
	Dialogic.current_state = DialogicGameHandler.States.IDLE
	Dialogic.Text.text_finished.emit({"text": Dialogic.Text.dialog_text, "character": Dialogic.Text.speaker_identifier})
	if _hide_after_next_line >= 0.0: # a "Hide Box After Line" event came before this line
		_disappear_after(_hide_after_next_line) # not awaited: the line stays clickable meanwhile
		_hide_after_next_line = -1.0
	if _next_event_waits_for_item():
		# Start waiting right away, with the line still showing, so the player can do it while
		# reading, like the normal box. (This is Dialogic's "next" signal, sent for the player.)
		Dialogic.Inputs.dialogic_action.emit.call_deferred()


# Is the event after this line a "Wait For Item"? (Not for a line split into parts with [n]:
# only its last part should start the wait, so those wait for a click as usual.)
func _next_event_waits_for_item() -> bool:
	var timeline_events: Array = Dialogic.current_timeline_events
	var next := Dialogic.current_event_idx + 1
	if next <= 0 or next >= timeline_events.size():
		return false
	var current = timeline_events[next - 1]
	if current is DialogicTextEvent and "[n" in String(current.text):
		return false
	return timeline_events[next] is CafeWaitForItemEvent


# "Next": from pointing at the box and pulling the trigger (or the trigger anywhere, if
# Point To Advance is off).
func advance() -> void:
	if _in_beat:
		return # during a Beat, presses do nothing
	if _choices_showing:
		return # choices are picked by pointing at a choice button, not the box
	if not _line_typed:
		# Still typing: the press speeds it up, and only a press after it finished moves on.
		if _typing and _typing.is_valid():
			_typing.set_speed_scale(maxf(speed_up_multiplier, 1.0))
		return
	Dialogic.Inputs.handle_input() # Dialogic's "next": moves on from a line or a [wait_input]
#endregion ------------------------


#region --------- CAFE EVENTS (called by addons/dialogic_additions/CafeEvents) ---------
## Beat: hide the whole box for `seconds`, then bring it back. The Beat event awaits this.
func play_beat(seconds: float, replay_entrance: bool) -> void:
	_in_beat = true
	visible = false
	await get_tree().create_timer(maxf(seconds, 0.0)).timeout
	if not is_inside_tree():
		return # the scene changed while we were waiting
	visible = true
	_in_beat = false
	if replay_entrance:
		_play_entrance()


## Hide Box After Line: once the next line finishes typing, hide the box `seconds` later.
func hide_after_next_line(seconds: float) -> void:
	_hide_after_next_line = maxf(seconds, 0.0)
#endregion ------------------------


#region --------- CHOICES ---------
# Dialogic reached a question: make one pointable button per choice, under the box, or stacked to
# the right of it if "Options on side" is ticked on one of the choices. With "Choices on hand"
# ticked they go on the player's left hand instead.
func _on_question_shown(info: Dictionary) -> void:
	_clear_choices()
	_choices_showing = true
	_show_next_ui(false) # the player has to pick now, "next" does nothing
	var holder: Node3D = dialogue_label.get_parent() if dialogue_label else self # DialogueDisplay
	# Leave out choices whose condition failed and that are set to hide.
	var choices: Array = info.get("choices", []).filter(func(choice): return choice.get("visible", true))
	if _is_ticked(info, "hand") and _show_choices_on_hand(choices):
		# Make room for the bar. ("Translate Dialogue Box" replaces this if it's ticked too.)
		_slide_box("y", (_home if _slid_away else position).y + hand_choice_rise * scale.y, 0.25)
		_slide_box_for(info)
		return
	if _is_ticked(info, "hand"):
		_waiting_for_hand = info
	var on_side := _is_ticked(info, "side")
	for slot in choices.size():
		var choice: Dictionary = choices[slot]
		var button := CHOICE_BUTTON_SCENE.instantiate()
		holder.add_child(button)
		button.position = _choice_position(slot, choices.size(), on_side)
		button.set_text(_tag_regex.sub(String(choice.get("text", "")), "", true))
		if choice.get("disabled", false):
			button.label.modulate = Color(0.55, 0.55, 0.6, 0.6) # shown, but can't be picked
		else:
			button.chosen.connect(_on_choice_button_clicked.bind(choice))
		_choice_buttons.append(button)
	_slide_box_for(info)


# The checkboxes (event_choice_on_side.gd) arrive in a choice's info: "side" for "Options on side"
# and "hand" for "Choices on hand". One ticked choice is enough for the whole question.
func _is_ticked(info: Dictionary, checkbox: String) -> bool:
	for choice: Dictionary in info.get("choices", []):
		if str(choice.get(checkbox, "false")) == "true":
			return true
	return false


# "Choices on hand": puts the options on the left hand and the "awaiting player response" bar under
# the box. Returns false if there's no left controller to use (it's off, or you're playing without a
# headset), and then the options show at the box like normal, so the player can still answer.
func _show_choices_on_hand(choices: Array) -> bool:
	var hand := _find_left_hand()
	if hand == null:
		return false
	if not is_instance_valid(_hand_choices):
		_hand_choices = HAND_CHOICES_SCENE.instantiate()
		hand.add_child(_hand_choices)
		_hand_choices.picked.connect(_on_hand_choice_picked)
	var options: Array[Dictionary] = []
	for choice: Dictionary in choices:
		var option := choice.duplicate()
		option.text = _tag_regex.sub(String(choice.get("text", "")), "", true)
		option.choice = choice # the original, which Dialogic wants back
		options.append(option)
	_hand_choices.open(options)
	_awaiting = AWAITING_SCENE.instantiate()
	(dialogue_label.get_parent() if dialogue_label else self).add_child(_awaiting)
	return true


# The left controller, or null while it's off or not awake yet.
func _find_left_hand() -> XRController3D:
	var hand := left_controller
	var camera := get_viewport().get_camera_3d()
	if hand == null and camera:
		hand = XRHelpers.get_left_controller(camera) # the camera and the hands share an XROrigin3D
	if hand and hand.get_is_active() and hand.get_has_tracking_data():
		return hand
	return null


# Controllers take a moment to wake up when a level loads. If a question came up before that, its
# options are at the box: move them to the hand as soon as it's there.
func _process(_delta: float) -> void:
	if not _waiting_for_hand.is_empty() and _find_left_hand():
		_on_question_shown(_waiting_for_hand)


func _on_hand_choice_picked(option: Dictionary) -> void:
	if _choices_showing:
		Dialogic.Choices._on_choice_selected(option.choice)


# Where choice number `slot` (0 = the first) goes, measured from the middle of the box.
func _choice_position(slot: int, count: int, on_side: bool) -> Vector3:
	if not on_side:
		return Vector3(0.0, first_choice_height - choice_spacing * slot, 0.03) # under the box
	# To the right: the stack is centered on the box, so it grows up and down evenly.
	var top := choice_spacing * (count - 1) / 2.0
	return Vector3(side_choice_distance, top - choice_spacing * slot, 0.03)


# Dialogic's own choice buttons call _on_choice_selected when clicked. Ours are 3D, so we call it.
# (If it's clicked in the first 0.2 s, Dialogic ignores it and the buttons simply stay up.)
func _on_choice_button_clicked(_button_index: int, choice: Dictionary) -> void:
	if _choices_showing:
		Dialogic.Choices._on_choice_selected(choice)


# Dialogic accepted a choice: the buttons go away and the chosen branch plays.
func _on_choice_selected(_info: Dictionary) -> void:
	_choices_showing = false
	_clear_choices()
	_slide_box_home()


# "Translate Dialogue Box on choice prompt" (event_choice_on_side.gd) arrives as "move_box" in a
# choice's info. The first choice that has it ticked decides for the whole question.
func _slide_box_for(info: Dictionary) -> void:
	for choice: Dictionary in info.get("choices", []):
		if choice.get("move_box") is Dictionary:
			var move: Dictionary = choice["move_box"]
			_slide_box(move.axis, move.to, move.seconds)
			return


# Slides the whole box, options included, until one number of its Position (the one you see in the
# Inspector) is `to`. The other two stay the same.
func _slide_box(axis: String, to: float, seconds: float) -> void:
	if not _slid_away: # (if it's still sliding back from the last question, keep that home)
		_home = position
		_slid_away = true
	var target := _home
	target["xyz".find(axis)] = to # x, y and z are number 0, 1 and 2 of a Vector3
	_slide_seconds = seconds
	_slide_to(target)


func _slide_box_home(instantly := false) -> void:
	if not _slid_away:
		return
	if instantly:
		if _slide:
			_slide.kill()
		position = _home
		_slid_away = false
		return
	_slide_to(_home)
	_slide.finished.connect(func(): _slid_away = false)


# Starts slow, speeds up, and slows down again at the end.
func _slide_to(target: Vector3) -> void:
	if _slide:
		_slide.kill()
	_slide = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_slide.tween_property(self, "position", target, maxf(_slide_seconds, 0.0))


func _clear_choices() -> void:
	_choices_showing = false # also when a timeline ends in the middle of a question
	_waiting_for_hand = {}
	for button in _choice_buttons:
		if is_instance_valid(button):
			button.queue_free()
	_choice_buttons.clear()
	if is_instance_valid(_hand_choices):
		_hand_choices.close()
	if is_instance_valid(_awaiting):
		_awaiting.queue_free()
#endregion ------------------------
