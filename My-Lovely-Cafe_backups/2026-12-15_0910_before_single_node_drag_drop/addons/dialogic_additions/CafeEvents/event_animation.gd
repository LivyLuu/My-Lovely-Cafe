@tool
extends CafeTriggerShortcut
## Quick-add button: a Scene Trigger that plays an animation.


func _init() -> void:
	super()
	_quick_add("Animation", Types.ANIMATION, "Plays an animation on a character's AnimationTree, once or looping.")
