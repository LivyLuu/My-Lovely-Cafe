extends Node3D

var water_running: bool = false

func _on_ready() -> void:
	$".".hide()

func _on_hand_hold_button_pressed() -> void:
	if not water_running:
		$".".show()
		water_running = true
	else:
		$".".hide()
		water_running = false
