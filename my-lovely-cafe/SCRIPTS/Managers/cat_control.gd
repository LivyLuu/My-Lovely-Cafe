@tool
class_name CatControl
extends Node3D

@export_group("Main") #color: #6d97a7
const SPEED = 4.0

# MAKE SURE VARIABLE HAS "setter" so it works in game
@export var look_at_player: bool = true:
	set(value):
			look_at_player = value
			if is_node_ready():   # see the note below
				_apply_look_at()
			
## The AnimationTree that moves this cat. Drag it in from the Scene dock.
## Left empty, the first AnimationTree inside this cat gets used (KittyCar/AnimationTree).
@export var animation_tree: AnimationTree:
	set(value):
		animation_tree = value
		notify_property_list_changed() # refill the Starting Animation dropdown from the new tree
## The animation this cat plays when it loads in: the states in its AnimationTree.
## An Animation trigger in the dialogue can change it later.
## Empty = whatever the state machine's Start arrow goes to.
@export var starting_animation: String = ""

var state_machine: AnimationNodeStateMachinePlayback
@export_group("Appearance") #color: #6d97a7
@export var blend_shapes: String

func _ready() -> void:
	var tree := _get_animation_tree()
	if tree == null:
		push_warning("%s: no AnimationTree found. Drag one into Animation Tree." % name)
		return
	tree.active = true
	state_machine = tree.get("parameters/playback")
	if not Engine.is_editor_hint(): # only when the game runs, not while you're editing
		_play_starting_animation(tree)
	
		

	# Connect a custom signal or an autoload SignalBus signal

func _on_change_character_anim(target_state: StringName) -> void:
	# Smoothly transitions along your configured StateMachine arrows
	state_machine.travel(target_state)


#region --------- STARTING ANIMATION ---------
func _play_starting_animation(tree: AnimationTree) -> void:
	if starting_animation.is_empty():
		return # nothing picked: let the Start arrow decide
	var machine := tree.tree_root as AnimationNodeStateMachine
	if machine == null or not machine.has_node(starting_animation):
		push_warning("%s: %s has no animation called '%s'" % [name, tree.name, starting_animation])
		return
	# start, not travel: jump straight there, no blending in from the Start arrow's animation
	state_machine.start(starting_animation)

# The dragged-in AnimationTree, or if that's empty, the first one inside this cat.
func _get_animation_tree() -> AnimationTree:
	if animation_tree:
		return animation_tree
	# false = also look inside instanced scenes (KittyCar is one)
	for tree in find_children("*", "AnimationTree", true, false):
		return tree as AnimationTree
	return null

# Fills the Inspector's dropdown, the same way the dialogue's Animation trigger does.
func _validate_property(property: Dictionary) -> void:
	if property.name == "starting_animation" and Engine.is_editor_hint():
		var choices := _animation_choices()
		if choices.is_empty():
			# gray text in the empty box, so it's clear why there's no dropdown
			property.hint = PROPERTY_HINT_PLACEHOLDER_TEXT
			property.hint_string = "no AnimationTree states found"
		else:
			property.hint = PROPERTY_HINT_ENUM
			property.hint_string = ",".join(choices)

# The states in this cat's AnimationTree (minus Start and End, which aren't animations).
func _animation_choices() -> PackedStringArray:
	var names := PackedStringArray()
	var tree := _get_animation_tree()
	if tree == null:
		return names
	var machine := tree.tree_root as AnimationNodeStateMachine
	if machine == null:
		return names # this tree isn't a state machine, so it has no states to pick
	for state in machine.get_node_list():
		if state != &"Start" and state != &"End":
			names.append(state)
	return names
	
func _apply_look_at() -> void:
	if Engine.is_editor_hint():
		return   # @tool script: don't change the modifiers while editing (it would save into the scene)
	for modifier in find_children("*", "LookAtModifier3D", true, false):
		modifier.active = look_at_player
		
#endregion ------------------------
