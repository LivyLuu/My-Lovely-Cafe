extends Node
class_name StateMachine

@export var starting_state: CatState
var current_state: CatState

func _ready() -> void:
	var cat := get_parent() as CatControl
	for state in get_children():
		if state is CatState:
			state.cat = cat
			state.state_finished.connect(func(next: String): change_state(get_node_or_null(next) as CatState))
	if not cat.is_node_ready():
		await cat.ready # children get ready before their parent, so wait for the cat
	change_state(starting_state)
	
func change_state(new_state: CatState) -> void:
	if current_state:
		current_state.exit()
	current_state = new_state
	current_state.enter()
	if new_state == null:
		return

func _physics_process(delta: float) -> void:
	if current_state:
		current_state.physics_update(delta)
