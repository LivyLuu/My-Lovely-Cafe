@tool
extends CafeTriggerShortcut
## Quick-add button: a Scene Trigger that deletes nodes.


func _init() -> void:
	super()
	_quick_add("Destroy", Types.DESTROY, "Deletes nodes for good, and everything inside them.")
