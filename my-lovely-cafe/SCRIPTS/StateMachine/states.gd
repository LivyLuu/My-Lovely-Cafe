class_name CatState
extends Node

signal state_finished(next_state: String) # "switch to this state", by its node name

var cat: CatControl # the StateMachine fills this in

func enter() -> void: pass # once, when this state starts
func exit() -> void: pass # once, when it ends
func physics_update(_delta: float) -> void: pass # every physics frame while it's current
