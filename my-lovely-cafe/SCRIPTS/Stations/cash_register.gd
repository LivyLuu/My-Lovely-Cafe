extends StaticBody3D

@export var outline_object: MeshInstance3D
@export var outline_cash_droor: MeshInstance3D
@export var cash_droor_button: XRToolsInteractableAreaButton
@export var register_rigid: RigidBody3D
var register_open: bool = false
var sale_waiting: bool = false   # a cup landed while the drawer was open

signal pointer_event(event)
const POINTABLE_LAYER := 1 << 20  # layer 21, "Pointable Objects"

@onready var object_to_outline: MeshInstance3D = outline_object
@onready var cash_droor: MeshInstance3D = outline_cash_droor
@onready var cash_button: XRToolsInteractableAreaButton = cash_droor_button
@onready var register: RigidBody3D = register_rigid

func _ready() -> void:
	self.set_collision_layer_value(21, false)
	pointer_event.connect(_on_pointer_event)
	SignalBus.coffee_ready_to_sell.connect(_ready_to_sell)
	object_to_outline.get_surface_override_material(0).next_pass.set_shader_parameter("outline_color", Color("#2b1418"))
	cash_droor.get_surface_override_material(0).next_pass.set_shader_parameter("outline_color",  Color("#2b1418"))
	register_open = false
	cash_button.set_deferred("monitoring", false)
	print("button is inactive")

func _ready_to_sell(_item = null) -> void:
	print("cash register see it is time to sell!")
	if register_open:
		sale_waiting = true   # close the drawer first, then this one can be rung up
		return
	self.set_collision_layer_value(21, true)
	object_to_outline.get_surface_override_material(0).next_pass.set_shader_parameter("outline_color",  Color("#ffffff"))

func _on_pointer_event(event: XRToolsPointerEvent) -> void:
	if event.event_type == XRToolsPointerEvent.Type.PRESSED:
		print("Cash Register Recieved a click!")
		object_to_outline.get_surface_override_material(0).next_pass.set_shader_parameter("outline_color", Color("#2b1418"))
		cash_droor.get_surface_override_material(0).next_pass.set_shader_parameter("outline_color",  Color("#ffffff"))
		SignalBus.sell_items_checkout.emit()
		# button made active VV
		cash_button.set_deferred("monitoring", true)
		self.set_collision_layer_value(21, false)
		if not register_open:
			print("Register is opened")
			register_open = true
			register.global_position.x -= 0.2

func _on_button_button_pressed(button: Variant) -> void:
	print("cash button pressed !")
	if register_open:
		register.global_position.x += 0.2
	cash_droor.get_surface_override_material(0).next_pass.set_shader_parameter("outline_color",  Color("#2b1418"))
	cash_button.set_deferred("monitoring", false)
	SignalBus.cash_collected.emit()
	register_open = false
	self.set_collision_layer_value(21, false)
	if sale_waiting:   # a cup landed while it was open: now it can be rung up
		sale_waiting = false
		_ready_to_sell()
	
