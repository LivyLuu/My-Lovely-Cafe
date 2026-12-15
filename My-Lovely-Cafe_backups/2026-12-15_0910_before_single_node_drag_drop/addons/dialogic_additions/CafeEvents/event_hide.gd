@tool
extends CafeTriggerShortcut
## Quick-add button: a Scene Trigger that hides nodes.


func _init() -> void:
	super()
	_quick_add("Hide", Types.HIDE, "Hides nodes (they stay in the scene, just invisible).")
