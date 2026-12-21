extends Node
class_name StateMachine

var current_state: State

func change_state(new_state: State) -> void:
	if current_state:
		current_state.exit()
	current_state = new_state
	current_state.emit()

func _physics_process(delta: float) -> void:
	if current_state
		current_state.physics_update(delta)

func _ready() -> void:
	hide() # empty until something fills it
	# Every copy of the glass scene shares ONE liquid material. Give this glass its own copy,
	# or turning one cup blue would turn every cup blue.
	if material_override:
		material_override = material_override.duplicate()

func fill_with(item: MenuItem) -> void:
	var mat := material_override as ShaderMaterial
	if mat:
		mat.set_shader_parameter("_FillColor", item.fill_color)
		mat.set_shader_parameter("_SurfaceColor", item.surface_color)
	show()
