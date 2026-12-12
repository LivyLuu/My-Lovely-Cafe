extends Node3D

var water_running: bool = false
@export var pour_collider: CollisionShape3D
@export var fill_with_resource: MenuItem

func _on_ready() -> void:
	$".".hide()

func _on_hand_hold_button_pressed() -> void:
	if not water_running:
		$".".show()
		water_running = true
	else:
		$".".hide()
		water_running = false
		
func _on_body_entered(body: Node3D) -> void:
	_try_fill(body)

func _try_fill(body: Node3D) -> void:
	if body.is_in_group("glass") and water_running:
		_fill_cup(body)

func _fill_cup(body: Node3D) -> void:
	#var contents := glass.get_node_or_null("Contents") as ItemContainer
	#if contents == null:
		#return   # something in the Glass group without Contents: nothing to fill
	#contents.current_item = water_item
	#SignalBus.cup_filled.emit()   # still tells anything else (sounds, dialogue) "a cup got filled"
	pass
