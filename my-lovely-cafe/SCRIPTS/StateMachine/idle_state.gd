extends CatState

@export var animations: Array[String] = ["idle", "Sit", "Sleep"]
@export var min_seconds := 3.0
@export var max_seconds := 8.0
var _time_left := 0.0
var _playing := ""

func enter() -> void:
	_pick_next()

func physics_update(delta: float) -> void:
	_time_left -= delta
	if _time_left <= 0.0:
		_pick_next()

func _pick_next() -> void:
	var choices := animations.filter(func(a: String) -> bool: return a != _playing) # no repeats
	if choices.is_empty():
		choices = animations
	_playing = choices.pick_random()
	cat.state_machine.travel(_playing)
	_time_left = randf_range(min_seconds, max_seconds)
