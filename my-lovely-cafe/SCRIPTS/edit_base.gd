@tool
class_name EditBase
extends Node
## Edit Base: one cat mesh, many faces.
##
## HOW TO USE: add this node as a CHILD of a MeshInstance3D (for example CatBase).
## It finds every blend shape (Blender shape key) on that mesh and shows one slider per shape
## in the Inspector, under "Shapes".
##
## Each slider is an EXTRA amount added on top of whatever the animations are doing:
##     final shape value = what the animation / the file wants + your slider
## 0 = leave that shape alone. "Nose Foreward" at 0.3 = the nose sits a bit further forward ALL
## the time, while the AnimationTree keeps playing as normal. Negative values work too.
##
## The slider values are saved in the scene, so every cat scene can have its own face.

# Slider names look like "shapes/Blink". The slash makes the Inspector build a "Shapes" section.
const PREFIX := "shapes/"

# Order each frame: the AnimationTree / AnimationPlayer run first (priority 0) and write the
# animated face, then WE add the sliders, then FinalFur (priority 1000) copies the finished face
# onto the fur. 900 sits between the two.
const PROCESS_PRIORITY := 900

# The slider values you set, by shape name, e.g. { "Blink": 0.3 }. This is what gets saved.
var _values := {}

# Everything below is a working copy, rebuilt whenever the mesh changes.
# "Shape number" is the shape's position in the mesh (0, 1, 2 ...).
var _mi: MeshInstance3D  # the mesh we edit (our parent)
var _mesh: Mesh  # the mesh the lists below were built for
var _keys := PackedStringArray()  # shape number -> slider name
var _offsets := PackedFloat32Array()  # shape number -> slider value
var _base := PackedFloat32Array()  # shape number -> value WITHOUT our slider
var _written := PackedFloat32Array()  # shape number -> last value WE wrote (NAN = never)
var _busy := false  # true = there is work to do next frame


func _enter_tree() -> void:
	process_priority = PROCESS_PRIORITY
	_mi = get_parent() as MeshInstance3D
	_rebuild_lists()


func _exit_tree() -> void:
	# Deleted, moved or scene closed: hand the mesh back exactly as we found it.
	_restore_base()
	_mi = null


func _process(_delta: float) -> void:
	if _mi == null:
		return
	if _mi.mesh != _mesh:  # the mesh was swapped, for example the .glb was re-imported
		_rebuild_lists()
	if _busy:  # nothing to do while every slider is 0, so this costs almost nothing
		_apply()


func _notification(what: int) -> void:
	# The editor sends these just before and just after it saves the scene.
	if what == NOTIFICATION_EDITOR_PRE_SAVE:
		# Without this the mesh would save "base + slider" as ITS OWN blend shape values, and the
		# slider would be counted twice the next time the scene loads.
		_restore_base()
	elif what == NOTIFICATION_EDITOR_POST_SAVE:
		_busy = true  # put the sliders back on next frame


# ---------------------------------------------------------------------------------------------
# The sliders. Godot lets a script invent properties at runtime with four small functions:
#   _get_property_list = "these properties exist"      _get = "what is its value?"
#   _set = "it changed, store it"                      _property_can_revert = the little undo arrow
# We make one property per blend shape, named "shapes/<shape name>".
# ---------------------------------------------------------------------------------------------


func _get_property_list() -> Array[Dictionary]:
	var props: Array[Dictionary] = []
	var mi := get_parent() as MeshInstance3D
	if mi == null or mi.mesh == null:
		return props
	for i in mi.mesh.get_blend_shape_count():
		var key := _key_for(mi.mesh.get_blend_shape_name(i))
		# EDITOR = show it in the Inspector. STORAGE = write it into the .tscn.
		# Only shapes you actually touched get STORAGE, so scene files stay small.
		var usage := PROPERTY_USAGE_EDITOR
		if _values.has(key):
			usage |= PROPERTY_USAGE_STORAGE
		var info := {
			"name": PREFIX + key,
			"type": TYPE_FLOAT,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "-1,1,0.01,or_less,or_greater",
			"usage": usage,
		}
		props.append(info)
	return props


func _get(property: StringName) -> Variant:
	var prop := String(property)
	if prop.begins_with(PREFIX):
		return _values.get(prop.trim_prefix(PREFIX), 0.0)
	return null  # null = "not mine", Godot handles the property normally


func _set(property: StringName, value: Variant) -> bool:
	var prop := String(property)
	if not prop.begins_with(PREFIX):
		return false  # false = "not mine"
	var key := prop.trim_prefix(PREFIX)
	_values[key] = float(value)
	# While a scene is loading we do not know the shape list yet; _rebuild_lists() reads
	# _values later. Once the list exists, update the fast copy as well.
	var i := _keys.find(key)
	if i != -1:
		_offsets[i] = float(value)
	_busy = true
	return true


func _property_can_revert(property: StringName) -> bool:
	return String(property).begins_with(PREFIX)


func _property_get_revert(property: StringName) -> Variant:
	if String(property).begins_with(PREFIX):
		return 0.0
	return null


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	var mi := get_parent() as MeshInstance3D
	if mi == null:
		warnings.append("Edit Base must be a CHILD of a MeshInstance3D (for example CatBase).")
	elif mi.mesh == null:
		warnings.append("The parent MeshInstance3D has no mesh.")
	elif mi.mesh.get_blend_shape_count() == 0:
		warnings.append("This mesh has no blend shapes (Blender glTF export: turn on Shape Keys).")
	return warnings


# ---------------------------------------------------------------------------------------------
# The work.
# ---------------------------------------------------------------------------------------------


# Reads the mesh and rebuilds the working lists.
func _rebuild_lists() -> void:
	_mesh = _mi.mesh if _mi != null else null
	var count := _mesh.get_blend_shape_count() if _mesh != null else 0
	_keys.resize(count)
	_offsets.resize(count)
	_base.resize(count)
	_written.resize(count)
	for i in count:
		var key := _key_for(_mesh.get_blend_shape_name(i))
		_keys[i] = key
		_offsets[i] = _values.get(key, 0.0)
		_base[i] = _mi.get_blend_shape_value(i)
		_written[i] = NAN
	# A saved slider whose shape is gone (renamed in Blender?) cannot be shown any more.
	for saved_key in _values:
		if not _keys.has(saved_key):
			var msg := "EditBase on '%s': saved shape '%s' is not on the mesh any more"
			msg += " (renamed in Blender?). It is dropped the next time you save."
			push_warning(msg % [_mi.name, saved_key])
	_busy = not _values.is_empty()
	notify_property_list_changed()  # tells the Inspector to redraw the slider list
	if Engine.is_editor_hint():
		update_configuration_warnings()


# For every shape: final value = base + slider.
# "Base" is whatever the animation (or the file) says. We cannot hook the animation system, so
# we watch the mesh instead: if the value is NOT what we wrote last time, somebody else changed
# it (the AnimationTree), and that new value becomes the base. This is what lets the sliders
# stack on top of a running animation without ever drifting.
func _apply() -> void:
	var any_slider := false
	for i in _keys.size():
		var current := _mi.get_blend_shape_value(i)
		if not is_equal_approx(current, _written[i]):
			_base[i] = current
		var target := _base[i] + _offsets[i]
		if not is_equal_approx(target, current):
			_write(i, target)
		if _offsets[i] != 0.0:
			any_slider = true
	_busy = any_slider  # all sliders at 0 = one last pass restored the base, now we can sleep


func _write(i: int, value: float) -> void:
	_mi.set_blend_shape_value(i, value)
	# Read it back instead of remembering "value": the mesh stores 32-bit floats, so the number
	# it hands back can differ in the last digits.
	_written[i] = _mi.get_blend_shape_value(i)


# Puts every shape we touched back to its base value (no sliders).
func _restore_base() -> void:
	if not is_instance_valid(_mi) or _mi.mesh != _mesh:
		return
	for i in _keys.size():
		if is_nan(_written[i]):
			continue  # we never touched this shape
		var current := _mi.get_blend_shape_value(i)
		if not is_equal_approx(current, _written[i]):
			_base[i] = current  # an animation changed it since our last write
		_write(i, _base[i])


# Blender names can contain a slash, which the Inspector would read as a new section.
static func _key_for(shape_name: StringName) -> String:
	return String(shape_name).replace("/", "_")
