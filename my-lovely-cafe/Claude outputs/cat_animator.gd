class_name CatAnimator
extends Node
## Listens to the Customer's signals and drives the cat's AnimationTree.
## Keep gameplay logic in Customer; this node only picks animations.

@export var customer: Customer
@export var tree: AnimationTree

var _playback: AnimationNodeStateMachinePlayback


func _ready() -> void:
	tree.active = true
	_playback = tree.get("parameters/playback")
	_playback.start(&"idle")
	customer.customer_starts_walking.connect(play.bind(&"walk"))
	customer.customer_stops_walking.connect(play.bind(&"idle"))
	customer.order_result.connect(_on_order_result)


func play(state: StringName) -> void:
	_playback.travel(state)


func _on_order_result(correct: bool, _payment: int) -> void:
	play(&"happy" if correct else &"upset")
