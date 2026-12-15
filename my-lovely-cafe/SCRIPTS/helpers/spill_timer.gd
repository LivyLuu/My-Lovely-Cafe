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
	spill.hide()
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
	if contents.current_item != null:
		amount_left = contents.current_item.fill   # copy, don't change the MenuItem
	
func _is_spilling() -> void:
	print("is spilling !")
	spill_mat.set_shader_parameter("liquid_color", Color(contents.current_item.fill_color, 0.85))
	spill.show()
	start() # starts timer since script is attatched to it directly 

func _on_tick() -> void:
	amount_left -= spill_per_tick
	if amount_left <= 0:
		glass_is_emptied()
	
func glass_is_emptied() -> void:
	print("container is emptied")
	contents.current_item = null   # Contents' setter hides the liquid for you
	$"../Fill".hide()
	_stopped_spilling()
	
func _stopped_spilling() -> void:
	print("stopped spilling")
	spill.hide()
	stop()
	

func _on_timeout() -> void:
	_on_tick()
