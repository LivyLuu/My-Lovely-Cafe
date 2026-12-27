@tool
class_name CatControl
extends Node3D


### ON READY IF NOT COLLECTABLE DESTTROY STATE MCHINE
@export_group("Data") #color: #6d97a7
@export var character_data: Resource

enum StartingState { ENTERING, IDLE, INTERESTED, EATING, FOLLOWING, COLLECTED }
@export var starting_state: StartingState = StartingState.ENTERING:
	set(value):
		starting_state = value
		if not is_node_ready():
			return # still loading: the @onready lights don't exist yet
		match starting_state:
			StartingState.ENTERING: _entering()
			StartingState.IDLE: _idle()
			StartingState.INTERESTED: _interested()
			StartingState.COLLECTED: _collected()
		starting_state_changed.emit(starting_state)
signal starting_state_changed(new_starting_state: StartingState)
@export var is_collectable: bool = false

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
		if is_node_ready():
			_setup_appearance() # a different tree may move different blend shapes
## The animation this cat plays when it loads in: the states in its AnimationTree.
## An Animation trigger in the dialogue can change it later.
## Empty = whatever the state machine's Start arrow goes to.
@export var starting_animation: String = ""

var state_machine: AnimationNodeStateMachinePlayback
@export_group("Appearance") #color: #6d97a7
## The mesh whose blend shapes give this cat its look. Left empty, the first mesh with blend
## shapes inside this cat gets used (CatBase). Its blend shapes are listed below.
@export var appearance_mesh: MeshInstance3D:
	set(value):
		appearance_mesh = value
		notify_property_list_changed() # list this mesh's blend shapes below
		if is_node_ready():
			_setup_appearance()
## What you set below, saved per blend shape: {"Nose Foreward": {"value": 0.6, "override": true}}.
## Only shapes you've changed are in here, so everything else stays exactly as the cat comes.
@export_storage var appearance := {}
@export_group("Drop-Ins") #color: #6d97a7

@onready var treat_noticing_area: Area3D = $KittyCar/Armature/VisionArea

var _animated_shapes := {} # blend shapes the animations move (name -> true)
var _hooked_tree: AnimationTree # the AnimationTree we listen to, to fix values after each frame
var _shape_mesh: MeshInstance3D # the appearance mesh, looked up once (not every frame)

func _ready() -> void:
	_setup_appearance()
	var tree := _get_animation_tree()
	if tree == null:
		push_warning("%s: no AnimationTree found. Drag one into Animation Tree." % name)
		return
	tree.active = true
	state_machine = tree.get("parameters/playback")
	if not Engine.is_editor_hint(): # only when the game runs, not while you're editing
		_play_starting_animation(tree)
	if Engine.is_editor_hint(): return
		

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


#region --------- APPEARANCE (blend shapes) ---------
# Each blend shape on the appearance mesh shows up in the Inspector as
#   Blend Shapes > <shape name> > Value / Override Animation
# Override Animation ON:  this cat's value always wins, even while an animation moves that shape
#                         (a nose you pushed forward stays forward in every animation).
# Override Animation OFF: the animation takes over while it moves the shape. It starts from this cat's
#                         value and goes from there, so it never stacks on top of it (squinty eyes still
#                         close all the way when the cat blinks, without "double" closing).
const SHAPE_PREFIX := "blend_shapes/"

# The dragged-in mesh, or if that's empty, the first mesh with blend shapes inside this cat.
func _appearance_mesh() -> MeshInstance3D:
	if appearance_mesh:
		return appearance_mesh
	for mesh in find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh and mesh.get_blend_shape_count() > 0:
			return mesh
	return null

# Two Inspector rows per blend shape. They aren't saved on their own: _set() stores them in `appearance`.
func _get_property_list() -> Array[Dictionary]:
	var props: Array[Dictionary] = []
	var mesh := _appearance_mesh()
	if mesh == null:
		return props
	for i in mesh.get_blend_shape_count():
		var shape := String(mesh.mesh.get_blend_shape_name(i))
		props.append({"name": SHAPE_PREFIX + shape + "/value", "type": TYPE_FLOAT,
				"hint": PROPERTY_HINT_RANGE, "hint_string": "0,1,0.01,or_less,or_greater",
				"usage": PROPERTY_USAGE_EDITOR})
		props.append({"name": SHAPE_PREFIX + shape + "/override_animation", "type": TYPE_BOOL,
				"usage": PROPERTY_USAGE_EDITOR})
	return props

# "blend_shapes/Nose Foreward/value" -> ["Nose Foreward", "value"]. Anything else -> [].
func _split_shape_property(property: StringName) -> PackedStringArray:
	var text := String(property)
	if not text.begins_with(SHAPE_PREFIX):
		return PackedStringArray()
	var rest := text.trim_prefix(SHAPE_PREFIX)
	return PackedStringArray([rest.get_base_dir(), rest.get_file()])

func _get(property: StringName) -> Variant:
	var parts := _split_shape_property(property)
	if parts.is_empty():
		return null # not one of ours: Godot handles it normally
	var entry: Dictionary = appearance.get(parts[0], {})
	if parts[1] == "value":
		return entry.get("value", _shape_value_now(parts[0])) # not changed yet: show what the cat has
	return entry.get("override", false)

func _set(property: StringName, value: Variant) -> bool:
	var parts := _split_shape_property(property)
	if parts.is_empty():
		return false
	var shape := parts[0]
	var entry: Dictionary = appearance.get(shape, {"value": _shape_value_now(shape), "override": false})
	if parts[1] == "value":
		entry["value"] = float(value)
	else:
		entry["override"] = bool(value)
	appearance[shape] = entry
	_apply_appearance(false)
	return true

func _shape_value_now(shape: String) -> float:
	var mesh := _appearance_mesh()
	var i := mesh.find_blend_shape_by_name(shape) if mesh else -1
	return mesh.get_blend_shape_value(i) if i != -1 else 0.0

# Listen to the AnimationTree (it says when it has written this frame's values) and note which
# blend shapes its animations move.
func _setup_appearance() -> void:
	if _hooked_tree and _hooked_tree.mixer_applied.is_connected(_on_animation_applied):
		_hooked_tree.mixer_applied.disconnect(_on_animation_applied)
	_hooked_tree = null
	_animated_shapes.clear()
	var mesh := _appearance_mesh()
	_shape_mesh = mesh
	var tree := _get_animation_tree()
	if mesh and tree:
		var root := tree.get_node_or_null(tree.root_node)
		for anim_name in tree.get_animation_list():
			var anim := tree.get_animation(anim_name)
			for t in anim.get_track_count():
				if anim.track_get_type(t) != Animation.TYPE_BLEND_SHAPE:
					continue
				var path := anim.track_get_path(t)
				if root and root.get_node_or_null(NodePath(path.get_concatenated_names())) == mesh:
					_animated_shapes[path.get_concatenated_subnames()] = true
		tree.mixer_applied.connect(_on_animation_applied)
		_hooked_tree = tree
	_apply_appearance(false)

func _on_animation_applied() -> void:
	_apply_appearance(true)

# Puts this cat's blend shape values on the mesh. `after_animation` = the AnimationTree has just
# written this frame's values, so for shapes it moves we can read what it wanted and adjust that.
func _apply_appearance(after_animation: bool) -> void:
	if not is_node_ready():
		return # still loading: _ready() sets things up
	var mesh := _shape_mesh
	if not is_instance_valid(mesh):
		return
	for shape in appearance:
		var i := mesh.find_blend_shape_by_name(shape)
		if i == -1:
			continue # renamed or removed in Blender: skip it
		var mine: float = appearance[shape].get("value", 0.0)
		if appearance[shape].get("override", false) or not _animated_shapes.has(shape) or not after_animation:
			# Override on, a shape no animation moves, or the animation hasn't run yet this frame
			# (right after loading, or while you drag a slider): just this cat's value.
			mesh.set_blend_shape_value(i, mine)
		else:
			# The animation just wrote its value (0 = it isn't moving this shape right now). Start from
			# this cat's value and let the animation carry it the rest of the way to 1, so the two never
			# add up: 0 -> mine, 1 -> 1.
			var from_animation := mesh.get_blend_shape_value(i)
			mesh.set_blend_shape_value(i, lerpf(mine, 1.0, from_animation))
#endregion ------------------------

func _entering() -> void:
	# follow Marker 3D path
	# set vision box settings to small 
	pass
	
func _idle() -> void:
	# choose random animation and direction
	#state_machine.travel(idle_animations.pick_random())
	#_time_left = randf_range(3.0, 8.0)
	
	pass
func _interested() -> void:
	# set vision box settings to large
	# move at X speed 
	pass
func _collected() -> void:
	pass
			
# if is collectable 
#  set state from dropdown "entering" "idle" "interested" "collected"!


func _on_vision_area_body_entered(body: Node3D) -> void:
	var treat_check := get_node_or_null("Crunchy Treat") as Area3D
	if treat_check == null:
		push_warning("this isn't a crunchy treat")
		return

func _on_vision_area_body_exited(body: Node3D) -> void:
	var treat_check := get_node_or_null("Crunchy Treat") as Area3D
	if body == treat_check:
		print("treat left area")
	treat_check = null   # picked back up, so it's not for sale anymore
