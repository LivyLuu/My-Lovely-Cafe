extends Node3D

@onready var controller: XRController3D = get_parent() # the RightHand controller
@export var highlight_mesh: MeshInstance3D


func _ready() -> void:
	controller.button_pressed.connect(_on_button_pressed)
	controller.button_released.connect(_on_button_released)


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	highlight_mesh.set("blend_shapes/Trigger_Click", controller.get_float("trigger"))
	highlight_mesh.set("blend_shapes/Grip_Click", controller.get_float("grip"))
	highlight_mesh.set("blend_shapes/A_Btn_Pressed", float(controller.is_button_pressed("ax_button")))
	highlight_mesh.set("blend_shapes/B_Button_Pressed", float(controller.is_button_pressed("by_button")))

func _on_button_pressed(action: String) -> void:
	if action == "trigger_click":
		highlight_mesh.set("blend_shapes/Trigger_Click", 1.0)
	if action == "grip_click":
		highlight_mesh.set("blend_shapes/Grip_Click", 1.0)
		
func _on_button_released(action: String) -> void:
	if action == "trigger_click":
		print(controller.name, " trigger let go")
	if action == "grip_click":
		print(controller.name, " grip let go")
