@tool
class_name Spill
extends Timer

@export var container: Node3D
@export var contents: ItemContainer
@export var spill_angle: float = 70.0   # degrees of tilt before it pours out
@export var spill_per_tick: int = 25    # how much drains each tick (Timer Wait Time = 1s)

@onready var spill: MeshInstance3D = $Spill

var amount_left: int = 0
var spill_mat: ShaderMaterial
var spillable: bool = false

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	$"../Spill".hide()
	spill_mat = spill.get_surface_override_material(0).duplicate()   # own copy for THIS glass
	spill.set_surface_override_material(0, spill_mat)
	if contents.current_item != null:
			spillable = true
	SignalBus.cup_filled.connect(_spillable) 

func _physics_process(_delta: float) -> void:
	var tilt := container.global_basis.y.angle_to(Vector3.UP)   # 0 = upright, PI = upside down
	var tipped := tilt > deg_to_rad(spill_angle)
	if tipped and contents.current_item and is_stopped():
		_is_spilling()
	elif not tipped and not is_stopped():
		_stopped_spilling()


func _spillable(item: MenuItem) -> void:
	spill_mat = spill.get_surface_override_material(0).duplicate()   # own copy for THIS glass
	spill.set_surface_override_material(0, spill_mat)
	
func _stopped_spilling() -> void:
	pass
	
func _is_spilling() -> void:
	$".".start() # starts timer
	$"../Spill".show() # show spilling visual
	# every second - fill int
	# change color of spill (get color of liquid from menu item and update color of spil)
	# when fill int = 0 delete contents
	glass_is_emptied()
	
func glass_is_emptied() -> void:
	#delete contents
	$"../Spill".hide()
	#hide liquid 
