extends Node3D

@onready var controller: XRController3D = get_parent() # the RightHand controller
@onready var mesh: MeshInstance3D = $L_Controller


func _process(_delta: float) -> void:
	mesh.set("blend_shapes/Trigger_Click", controller.get_float("trigger"))
	mesh.set("blend_shapes/Grip_Click", controller.get_float("grip"))
	mesh.set("blend_shapes/A_Btn_Pressed", float(controller.is_button_pressed("ax_button")))
	mesh.set("blend_shapes/B_Button_Pressed", float(controller.is_button_pressed("by_button")))
	
