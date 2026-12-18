@tool
extends "res://addons/dialogic/Editor/Events/Fields/field_file.gd"
## Dialogic's file box, made to accept a scene dragged in from the FileSystem dock.
##
## Why it needs help: as soon as a dragged scene passes over the timeline, Dialogic decides you
## want a Background event and grabs the drag, so letting go over this box made a Background block
## and left the box empty. While the mouse is over this box, we tell Dialogic to let go of it.
## Move off the box again and Dialogic takes over like before.
## Editor only: Dialogic shows this field in its timeline editor. The game never loads it.


func _ready() -> void:
	super() # the normal file box's setup
	# The folder and reset buttons catch the mouse themselves, so have them pass drops on too.
	for part: Control in [%OpenButton, %ClearButton, %EditButton]:
		part.set_drag_forwarding(Callable(), _can_drop_data_fw, _drop_data_fw)


# Godot asks this each time the mouse moves over the box during a drag.
func _can_drop_data_fw(at_position: Vector2, data: Variant) -> bool:
	if not super(at_position, data):
		return false # not a scene file
	_stop_dialogics_drag()
	return true


func _stop_dialogics_drag() -> void:
	var editor := find_parent("VisualEditor")
	var area := editor.get_node_or_null("%TimelineArea") if editor else null
	if area and area.dragging and area.drag_type == area.DragTypes.GENERATED_EVENT:
		area.dragging = false
		area.queue_redraw() # wipe the line that shows where the Background block would have gone
