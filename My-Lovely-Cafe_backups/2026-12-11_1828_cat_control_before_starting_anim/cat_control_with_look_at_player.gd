@tool
class_name CatControl
extends Node3D

const SPEED = 4.0

@export var look_at_player: bool = true

@onready var animation_tree: AnimationTree = $KittyCar/AnimationTree
@onready var state_machine: AnimationNodeStateMachinePlayback = animation_tree.get("parameters/playback")

func _ready() -> void:
	animation_tree.active = true
	
	# Connect a custom signal or an autoload SignalBus signal

func _on_change_character_anim(target_state: StringName) -> void:
	# Smoothly transitions along your configured StateMachine arrows
	state_machine.travel(target_state)
