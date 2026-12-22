extends Node3D
## A tap that pours whatever MenuItem is in Fill With Resource into any cup under it.
## Reusable: put this on a coffee machine or a juice tap and give it a different .tres.

var water_running: bool = false
## The Area3D under the tap: cups inside it get filled.
@export var pour_zone: Area3D
@export var pour_timer: Timer
## What comes out of the tap: drag in a menu item, like RESOURCES/water.tres.
@export var fill_with_resource: MenuItem
## On: only fill empty cups, so a coffee can't get topped up with water.
## Off: cups can be refilled or switched to this drink.
@export var only_fill_empty_cups: bool = true

func _ready() -> void:
	hide() # the water starts off

func _on_hand_hold_button_pressed() -> void:
	water_running = not water_running
	visible = water_running
	pour_timer.start()
	if water_running and pour_zone:
		# a cup already sitting under the tap never "enters", so check what's there now
		for body in pour_zone.get_overlapping_bodies():
			_try_fill(body)

# connected from Area3D's body_entered (Node tab)
func _on_body_entered(body: Node3D) -> void:
	_try_fill(body)

func _try_fill(body: Node3D) -> void:
	if body.is_in_group("Glass") and water_running:
		_fill_cup(body)

func _fill_cup(glass: Node3D) -> void:
	if fill_with_resource == null:
		push_warning("%s: nothing set in Fill With Resource" % name)
		return
	var contents := glass.get_node_or_null("Contents") as ItemContainer
	if contents == null:
		return # in the Glass group but has no Contents: nothing to fill
	if only_fill_empty_cups and contents.current_item != null:
		return # already has something in it: don't mix drinks
	contents.current_item = fill_with_resource
	print(glass.name, " filled with ", fill_with_resource.display_name)
	SignalBus.cup_filled.emit(fill_with_resource) # still tells anything else (sounds, dialogue) "a cup got filled"


func _on_timer_timeout() -> void:
	water_running = false
	hide()
	
	


func _on_area_3d_body_entered(body: Node3D) -> void:
	_try_fill(body)
