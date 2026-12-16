@tool
extends CafeTriggerShortcut
## Quick-add button: a Scene Trigger that walks a character to markers.


func _init() -> void:
	super()
	_quick_add("Move To Mark", Types.MOVE_TO_MARK, "Walks a character along markers, then plays an end animation.")
