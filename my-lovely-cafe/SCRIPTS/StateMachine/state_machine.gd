extends Node
class_name StateMachine

@export var starting_state: CatState
var current_state: CatState

func _ready() -> void:
	var cat := _find_cat()
	if cat == null:
		push_warning("%s: there's no cat above me" % name)
		return
	if not cat.is_collectable:
		queue_free() # a story cat like Grandpa: the dialogue moves him, not the AI
		return
	for state in get_children():
		if state is CatState:
			state.cat = cat
			state.state_finished.connect(func(next: String): change_state(get_node_or_null(next) as CatState))
	if not cat.is_node_ready():
		await cat.ready # children get ready before their parent, so wait for the cat
	change_state(starting_state)

# Climbs up from here until it finds the cat.
func _find_cat() -> CatControl:
	var node := get_parent()
	while node and not node is CatControl:
		node = node.get_parent()
	return node

func change_state(new_state: CatState) -> void:
	if new_state == null:
		return # no such state (or its node has no script yet): stay in this one
	if current_state:
		current_state.exit()
	current_state = new_state
	current_state.enter()

func _physics_process(delta: float) -> void:
	if current_state:
		current_state.physics_update(delta)
