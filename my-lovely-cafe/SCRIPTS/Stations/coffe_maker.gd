extends Node3D
class_name CoffeeMaker
@onready var snap_zone: XRToolsSnapZone = $SnapZone
@onready var button: XRToolsInteractableAreaButton = $RigidBody3D2/Button
@export var coffee_item: MenuItem
var is_pouring = false
var coffee_maker_open = false
@export var pop_up_lid: MeshInstance3D
@export var lid_button: XRToolsInteractableAreaButton
@export var k_cup_snap_zone: XRToolsSnapZone

func _on_ready() -> void:
	coffee_maker_open = false
	lid_button.show()
	k_cup_snap_zone.hide()
	$SnapZone2.hide()

func _on_button_button_pressed(_button: Variant) -> void:
	if not snap_zone.has_snapped_object():
		return  # no cup, nothing happens
	SignalBus.brewing_started.emit()
	$Pour.show()
	is_pouring = true
	$BrewTime.start()


func _on_brew_time_timeout() -> void:
	SignalBus.brewing_ended.emit()
	is_pouring = false
	$Pour.hide()
	_fill_cup()


func _fill_cup() -> void:
	if not snap_zone.has_snapped_object():
		return  # cup was removed mid-brew, nothing to fill
	var glass := snap_zone.picked_up_object
	var contents := glass.get_node("Contents") as ItemContainer
	contents.current_item = coffee_item   # Contents also turns the glass's liquid coffee-colored
	SignalBus.cup_filled.emit(coffee_item)   # still tells anything else (sounds, dialogue) "a cup got filled"


func _on_snap_zone_has_picked_up(what: Variant) -> void:
	print("coffee maker sees empty cup in snap zone")
	if is_pouring:
		print("filling the cup!")
		_fill_cup()   # the cup that just snapped in, not every cup


func _open_coffee_maker() -> void:
	print("coffee maker top is opening")
	coffee_maker_open = true
	lid_button.hide()
	k_cup_snap_zone.show()
	pop_up_lid.set_blend_shape_value(pop_up_lid.find_blend_shape_by_name("Pop Top"), 1.0)
	$SnapZone2.show()
	
func _close_coffee_maker() -> void:
	coffee_maker_open = false
	lid_button.show()
	$SnapZone2.hide()

func _on_top_button_button_pressed(button: Variant) -> void:
	if not coffee_maker_open:
		print("top coffee button touched")
		_open_coffee_maker()
