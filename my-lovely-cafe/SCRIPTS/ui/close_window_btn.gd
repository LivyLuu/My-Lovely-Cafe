extends Button
class_name CloseWindowButton

@export var windows_to_close: Array[Node]

func _ready() -> void:
	# Connects the button's own "pressed" signal to a function inside this script
	pressed.connect(_on_pressed)

func _on_pressed() -> void:
	for window in windows_to_close:
		if window: # skips empty slots
			window.hide()
