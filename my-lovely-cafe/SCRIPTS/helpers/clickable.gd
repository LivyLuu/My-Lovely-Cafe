@tool
class_name Clickable
extends Node
## Gives anything the hand pointer can click a "clicked" signal, so you can hook it up in the
## Signals tab with a double click, like the cash register's button.
##
## How to use it:
##   1. Select the body that's on layer 21 "Pointable Objects" (a StaticBody3D, a pickable...).
##   2. Add Child Node (Ctrl+A) > Clickable.
##   3. Select the Clickable, open the Signals tab and double-click "clicked".
## A yellow triangle on the node means something is missing: hover it to see what.
##
## The body's own script (if it has one) keeps working: this only listens in.

## The player pointed at it and pulled the trigger.
signal clicked
## A hand started pointing at it. Good for turning on an outline or a glow.
signal pointed_at
## No hand is pointing at it anymore.
signal pointed_away

const POINTABLE_LAYER := 21 # "Pointable Objects", what XR Tools' pointer looks for

var _pointers: Array[Node3D] = [] # the hands pointing at it right now (it can be both)
var _shown_problem := "" # editor: what the yellow triangle says now


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	set_process(false) # only the editor needs _process
	var body := get_parent() as CollisionObject3D
	if body == null:
		push_warning("%s: %s" % [name, _problem()])
		return
	# XR Tools tells the body it hits about every point and click, through a signal called
	# "pointer_event". Scripts like cash_register.gd make that signal themselves. A body without
	# one gets it here.
	if not body.has_signal(&"pointer_event"):
		body.add_user_signal("pointer_event", [{"name": "event", "type": TYPE_OBJECT}])
		if body.has_method(&"pointer_event"):
			# XR Tools skips this function once there's a signal, so pass the events on to it
			body.connect(&"pointer_event", Callable(body, &"pointer_event"))
	body.connect(&"pointer_event", _on_pointer_event)


func _on_pointer_event(event: XRToolsPointerEvent) -> void:
	match event.event_type:
		XRToolsPointerEvent.Type.PRESSED:
			clicked.emit()
		XRToolsPointerEvent.Type.ENTERED:
			if not _pointers.has(event.pointer):
				_pointers.append(event.pointer)
				if _pointers.size() == 1: # the first hand, not the second one joining in
					pointed_at.emit()
		XRToolsPointerEvent.Type.EXITED:
			if _pointers.has(event.pointer):
				_pointers.erase(event.pointer)
				if _pointers.is_empty(): # the last hand left
					pointed_away.emit()


#region --------- EDITOR (the yellow triangle) ---------
# Ticking a layer on the body doesn't tell us anything, so look again each frame in the editor.
func _process(_delta: float) -> void:
	var problem := _problem()
	if problem != _shown_problem:
		_shown_problem = problem
		update_configuration_warnings()


func _get_configuration_warnings() -> PackedStringArray:
	var problem := _problem()
	return PackedStringArray() if problem.is_empty() else PackedStringArray([problem])


# What's stopping it from being clicked, or "" if it's fine.
func _problem() -> String:
	var body := get_parent() as CollisionObject3D
	if body == null:
		return "Put this directly under the thing you want to click: a StaticBody3D, a pickable, or another physics body."
	if body is Area3D:
		return "The hand pointer ignores Area3Ds. Put this under a StaticBody3D instead."
	if not body.get_collision_layer_value(POINTABLE_LAYER):
		return "%s isn't on layer 21 \"Pointable Objects\", so the pointer goes right through it. Tick it under Collision > Layer." % body.name
	return ""
#endregion ------------------------
