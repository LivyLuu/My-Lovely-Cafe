@tool
class_name MenuToggle
extends Node3D
## Shows and hides a node (like a menu) when you press a controller button.
##
## Use it like XR Tools' crouch: drop menu_toggle.tscn anywhere under LeftHand or RightHand
## (an XRController3D), pick the button in Toggle Action, and drag your menu into Target.


## How the button works
enum ToggleMode {
	TOGGLE, ## Press once to show, press again to hide
	HOLD, ## Shown only while the button is held down
}

## Emitted whenever the target is shown or hidden.
signal toggled(is_visible: bool)

## Which controller button does it. The list comes from your OpenXR action map
## (Project Settings > XR > OpenXR > Action Map), and you can also type a name.
@export var toggle_action: String = "by_button"

## The node to show and hide (your menu).
@export var target: Node3D:
	set(value):
		target = value
		update_configuration_warnings()

## Toggle (press on / press off) or Hold (visible while held).
@export var mode: ToggleMode = ToggleMode.TOGGLE

## Hide the target when the game starts.
@export var start_hidden := true

@export_group("Swap")
## These hide while the target is shown, and come back when it hides (e.g. the hand mesh).
## Drag in the mesh itself, not a parent of your menu, or the menu hides with it.
@export var hide_while_shown: Array[Node3D] = []:
	set(value):
		hide_while_shown = value
		update_configuration_warnings()

## Also pause the nodes above while they're hidden: their scripts stop running
## (e.g. so a hand can't grab things while the menu is open).
@export var disable_hidden := false

var _controller: XRController3D
var _saved_process_modes := {} # node -> its process mode before we paused it


func _enter_tree() -> void:
	_controller = _find_controller()
	update_configuration_warnings()


func _ready() -> void:
	if Engine.is_editor_hint():
		return # in the editor: only show the settings, don't hide anything
	if target and start_hidden:
		target.visible = false
	if target and target.visible:
		_apply_swap(true) # the menu starts open, so start with the swapped nodes hidden
	if _controller:
		# XRController3D tells us the name of every button that goes down or up
		_controller.button_pressed.connect(_on_button_pressed)
		_controller.button_released.connect(_on_button_released)


func _on_button_pressed(action: String) -> void:
	if action != toggle_action or target == null:
		return
	if mode == ToggleMode.TOGGLE:
		set_target_visible(not target.visible)
	else:
		set_target_visible(true)


func _on_button_released(action: String) -> void:
	if action == toggle_action and target and mode == ToggleMode.HOLD:
		set_target_visible(false)


## Show or hide the target from code too, e.g. a "close" button inside the menu.
func set_target_visible(show_it: bool) -> void:
	if target == null or target.visible == show_it:
		return
	target.visible = show_it
	_apply_swap(show_it)
	toggled.emit(show_it)
	SignalBus.menu_is_opened.emit()


# Target shown: hide (and maybe pause) the swap nodes. Target hidden: put them back as they were.
func _apply_swap(target_shown: bool) -> void:
	for node in hide_while_shown:
		if not is_instance_valid(node):
			continue
		node.visible = not target_shown
		if not disable_hidden:
			continue
		if target_shown:
			if not _saved_process_modes.has(node):
				_saved_process_modes[node] = node.process_mode
			node.process_mode = Node.PROCESS_MODE_DISABLED
		elif _saved_process_modes.has(node):
			node.process_mode = _saved_process_modes[node]
			_saved_process_modes.erase(node)


# The XRController3D this node sits under (parent, grandparent, ...), or null.
func _find_controller() -> XRController3D:
	var node := get_parent()
	while node:
		if node is XRController3D:
			return node
		node = node.get_parent()
	return null


# Turns Toggle Action into a dropdown of the button (on/off) actions in your OpenXR action map.
func _validate_property(property: Dictionary) -> void:
	if property.name == "toggle_action":
		var actions := _button_actions()
		if not actions.is_empty():
			property.hint = PROPERTY_HINT_ENUM_SUGGESTION
			property.hint_string = ",".join(actions)


static func _button_actions() -> PackedStringArray:
	var out := PackedStringArray()
	var path: String = ProjectSettings.get_setting("xr/openxr/default_action_map", "res://openxr_action_map.tres")
	var map := load(path) as OpenXRActionMap if ResourceLoader.exists(path) else null
	if map == null:
		return out
	for action_set in map.action_sets:
		for action in action_set.actions:
			# an action's name (like "by_button") is stored as its resource_name
			if action.action_type == OpenXRAction.OPENXR_ACTION_BOOL and not out.has(action.resource_name):
				out.append(action.resource_name)
	return out


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	if _find_controller() == null:
		warnings.append("Put this under LeftHand or RightHand (an XRController3D) so it can hear the buttons.")
	if target == null:
		warnings.append("Drag the node to show and hide (your menu) into Target.")
	for node in hide_while_shown:
		if node == null or not node.is_inside_tree():
			continue
		if target and (node == target or node.is_ancestor_of(target)):
			warnings.append("'%s' holds your Target, so hiding it hides the menu too. Drag in the mesh itself instead (e.g. mesh_Hand_Nails_low_L)." % node.name)
		elif node == self or node.is_ancestor_of(self):
			warnings.append("'%s' holds this MenuToggle, so hiding or pausing it would switch the toggle off too." % node.name)
	return warnings
