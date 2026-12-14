extends Node

@export var level_manager: LevelManager
@export var coffee: MenuItem   # drag latte.tres in (or: preload("res://RESOURCES/latte.tres"))
@export var water: MenuItem

func _on_ready() -> void:
	SignalBus.start_selling_water.connect(water_added_to_menu)
	if not level_manager.possible_orders.has(coffee):   # don't add it twice
		level_manager.possible_orders.append(coffee)

func water_added_to_menu() -> void:
	level_manager.possible_orders = [coffee, water]   # replace the whole list
