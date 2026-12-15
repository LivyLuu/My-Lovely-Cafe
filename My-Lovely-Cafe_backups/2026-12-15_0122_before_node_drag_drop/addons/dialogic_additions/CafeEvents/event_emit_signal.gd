@tool
extends CafeTriggerShortcut
## Quick-add button: a Scene Trigger that sends a SignalBus signal.


func _init() -> void:
	super()
	_quick_add("Emit Signal", Types.EMIT_SIGNAL, "Sends a SignalBus signal, like start_day.")
