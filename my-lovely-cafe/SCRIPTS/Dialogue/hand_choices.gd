extends Node3D
## A question's options on the player's left hand, for "Choices on hand" in Dialogic.
## Left joystick up / down moves the highlight, and the left trigger picks it.
##
## DialogicBox puts one of these on the left hand and calls open() and close().
## While it's open, the left joystick doesn't walk and the left laser is off, so picking an answer
## can't do something else at the same time. Both come back once you let go of the stick and trigger.
##
## To change how big it is: open hand_choices.tscn and scale the root node.

const CHOICE_BUTTON_SCENE := preload("res://! PREFABS/dialogue_choice_button.tscn")

## Sent when the player picks an option.
signal picked(choice: Dictionary)

## How far above the hand the bottom option floats, in meters.
@export var height_above_hand := 0.14
## How far apart the options are (before the root node's scale).
@export var spacing := 0.2
## The joystick that moves the highlight, and the button that picks (names from your OpenXR action map).
@export var joystick_action := "primary"
@export var pick_action := "trigger_click"
## Hold the joystick up or down to keep moving: seconds between steps.
@export var repeat_seconds := 0.4
## The trigger does nothing for this long after the options appear, so a click that was meant for
## the dialogue box doesn't pick the first answer by accident.
@export var ignore_trigger_seconds := 0.4

const STICK_PUSHED := 0.6 # the joystick counts as pushed past this...
const STICK_CENTERED := 0.3 # ...and as let go under this

var _hand: XRController3D
var _choices: Array[Dictionary] = []
var _buttons: Array[Node3D] = []
var _selected := -1 # which option is highlighted (-1 = none can be picked)
var _is_open := false
var _open_seconds := 0.0
var _stick_wait := 0.0 # seconds until a held joystick moves again
var _stick_was_centered := false
var _paused_nodes := {} # the hand's walking and laser nodes -> whether they were on before


func _ready() -> void:
	visible = false
	_hand = get_parent() as XRController3D
	if _hand:
		_hand.button_pressed.connect(_on_button_pressed)


## Show these options. Each one needs a "text", and "disabled" if it can't be picked.
func open(choices: Array[Dictionary]) -> void:
	_remove_buttons()
	_choices = choices
	for i in choices.size():
		var button := CHOICE_BUTTON_SCENE.instantiate()
		add_child(button)
		button.position.y = spacing * (choices.size() - 1 - i) # first option at the top
		button.collision_layer = 0 # picked with the joystick, so lasers pass through
		button.set_text(choices[i].text)
		if choices[i].get("disabled", false):
			button.label.modulate = Color(0.55, 0.55, 0.6, 0.6)
		_buttons.append(button)
	_is_open = true
	_open_seconds = 0.0
	_stick_was_centered = false # still walking when the question came up? let go of the stick first
	_pause_hand()
	_selected = -1
	_move_highlight(1) # start on the first option that can be picked
	visible = not _hand_menu_is_open()
	_face_player()


## Hide the options again.
func close() -> void:
	_is_open = false
	visible = false
	_remove_buttons()


func _process(delta: float) -> void:
	if not _is_open:
		_unpause_hand_when_let_go()
		return
	visible = not _hand_menu_is_open() # your hand menu is in the same spot, so it goes first
	if not visible:
		return
	_open_seconds += delta
	_face_player()
	_read_joystick(delta)


# Floats above the hand, turned toward the player's eyes, however the hand is tilted.
func _face_player() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or _hand == null:
		return
	global_position = _hand.global_position + Vector3.UP * height_above_hand
	var to_eyes := camera.global_position - global_position
	if to_eyes.length() > 0.05 and absf(to_eyes.normalized().y) < 0.98: # look_at can't look straight up
		look_at(camera.global_position, Vector3.UP, true) # true: the FRONT (+Z) faces them


#region --------- PICKING ---------
func _read_joystick(delta: float) -> void:
	var stick_y := _hand.get_vector2(joystick_action).y
	if absf(stick_y) < STICK_CENTERED:
		_stick_was_centered = true
		_stick_wait = 0.0 # the next push moves right away
		return
	if absf(stick_y) < STICK_PUSHED or not _stick_was_centered:
		return
	_stick_wait -= delta
	if _stick_wait <= 0.0:
		_stick_wait = repeat_seconds
		_move_highlight(-1 if stick_y > 0.0 else 1) # up on the stick = up the list


# Moves to the next option that can be picked. Past the end it goes around to the other side.
func _move_highlight(step: int) -> void:
	var next := _selected
	for i in _buttons.size():
		next = wrapi(next + step, 0, _buttons.size())
		if not _choices[next].get("disabled", false):
			break
	if _buttons.is_empty() or _choices[next].get("disabled", false) or next == _selected:
		return
	if _selected >= 0:
		_buttons[_selected]._set_hovered(false)
		_hand.trigger_haptic_pulse("haptic", 0.0, 0.2, 0.04, 0.0) # a tiny tick in the hand
	_selected = next
	_buttons[_selected]._set_hovered(true)


func _on_button_pressed(action: String) -> void:
	if action != pick_action or not _is_open or not visible:
		return
	if _selected < 0 or _open_seconds < ignore_trigger_seconds:
		return
	picked.emit(_choices[_selected])


func _remove_buttons() -> void:
	for button in _buttons:
		button.queue_free()
	_buttons.clear()
	_choices = []
#endregion ------------------------


#region --------- SHARING THE HAND ---------
# Turns off walking and the laser on this hand, and remembers how they were set.
func _pause_hand() -> void:
	if not _paused_nodes.is_empty():
		return # still paused from the last question
	for node in _hand.get_children():
		if node is XRToolsMovementDirect or node is XRToolsFunctionPointer:
			_paused_nodes[node] = node.enabled
			node.enabled = false


# Not until the stick and trigger are let go: otherwise picking an answer would also click whatever
# the laser points at, or walk you forward.
func _unpause_hand_when_let_go() -> void:
	if _paused_nodes.is_empty() or _hand.is_button_pressed(pick_action):
		return
	if _hand.get_vector2(joystick_action).length() > STICK_CENTERED:
		return
	for node in _paused_nodes:
		if is_instance_valid(node):
			node.enabled = _paused_nodes[node]
	_paused_nodes.clear()


func _hand_menu_is_open() -> bool:
	for node in _hand.get_children():
		if node is MenuToggle and node.target and node.target.visible:
			return true
	return false
#endregion ------------------------
