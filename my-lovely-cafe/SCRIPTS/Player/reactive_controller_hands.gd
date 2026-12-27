extends Node3D

@onready var controller: XRController3D = get_parent() # the RightHand controller
@export var highlight_mesh: MeshInstance3D
@export var player_hand: Node3D
@export var root_node: Node3D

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
	SignalBus.highlight_x_btn.connect(highlight_x)
	SignalBus.tutorial_hands.connect(tutorial_hands_on)
	SignalBus.tutorial_hands_disabled.connect(tutorial_hands_off)
	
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

#0 is Y
func highlight_x() -> void:
	print("highlighting x button")
	highlight_mesh.get_surface_override_material(4).next_pass.set_shader_parameter("outline_color", Color("#2b1418"))

func tutorial_hands_on() -> void:
	print("tutorial hands on")
	root_node.show()
	player_hand.hide()
	
func tutorial_hands_off() -> void:
	print("tutorial hands off")
	root_node.hide()
	player_hand.show()
