extends Node3D

func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("trigger_click"):
		_on_trigger_clicked()

func _on_trigger_clicked() -> void:
	print("Trigger clicked")
	# Put the action you want here
