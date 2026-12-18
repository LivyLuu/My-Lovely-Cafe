@tool
extends CafeTriggerShortcut
## Quick-add button: a Scene Trigger that shows nodes.


func _init() -> void:
	super()
	_quick_add("Reveal", Types.REVEAL, "Shows nodes: they appear.")
