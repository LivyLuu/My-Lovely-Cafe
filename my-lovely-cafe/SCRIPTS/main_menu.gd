@tool
extends CanvasLayer
@export_file("*.tscn") var new_game_scene: String = "res://! SCENES/! Game/!Start.tscn"
@export_file("*.tscn") var main_menu_scene: String = "res://! SCENES/! Game/main_menu.tscn"

# get_node_or_null: this script runs on more than one menu, and not every menu has every panel
# (the hand's in-level menu has no Decor Menu). Missing ones are just null and get skipped.
@export var decor_menu: CanvasLayer
@export var level_select: CanvasLayer
@export var alley_menu_main: CanvasLayer
@export var treat_store: CanvasLayer
@export var in_game_menu: CanvasLayer
@export var recipe_menu: CanvasLayer
@onready var recipe_backdrop: ColorRect = $Recipes/Control/MarginContainer/MarginContainer/VBoxContainer/TabContainer/Drinks/RecipeDisplay

func _ready() -> void:
	if Engine.is_editor_hint():
		return # editing: leave the panels visible so you can work on them
	recipe_backdrop.hide()
	# IF ON HIDE THE MENU !
	if decor_menu:
		decor_menu.hide()
	if level_select:
		level_select.hide()
	if alley_menu_main:
		alley_menu_main.hide()
	if treat_store:
		treat_store.hide()
	if recipe_menu:
		recipe_menu.hide()
	if in_game_menu:
		in_game_menu.hide()
	
	SignalBus.in_game_menu_on.connect(_current_menu_in_game)
	# RECIEVE INPUTS TO NOW SHOW MENUS 
	SignalBus.alley_menu_on.connect(_alley_menu)
	
func update_current_menu() -> void:
	
	pass
	
func _on_btn_start_pressed() -> void:
	# check if there are previous saves and play
	
	# start a new game
	new_game()

func _on_btn_new_game_pressed() -> void:
	new_game()

func new_game() -> void:
	get_tree().change_scene_to_file(new_game_scene)

func _on_btn_level_select_pressed() -> void:
	if level_select:
		level_select.show()

func _on_btn_exit_pressed() -> void:
	# exit out of game no save
	get_tree().quit()

func _on_btn_back_to_main_menu_pressed() -> void:
	if level_select:
		level_select.hide()

func _on_btn_restart_level_pressed() -> void:
	get_tree().reload_current_scene()


func _on_btn_quit_pressed() -> void:
	get_tree().change_scene_to_file(main_menu_scene)


func _on_btn_exit_to_previous_scene_pressed() -> void:
	#exits to previous scene
	pass # Replace with function body.


func _on_btn_save_n_exit_pressed() -> void:
	#save
	#exit to previous scene
	pass # Replace with function body.


func _on_btn_save_decor_pressed() -> void:
	#save decor settings
	pass # Replace with function body.


func _on_btn_decor_pressed() -> void:
	if decor_menu:
		decor_menu.show()


func _on_btn_cats_pressed() -> void:
	# show cat select menu
	# u get to place cats !
	pass # Replace with function body.


func _on_btn_shop_pressed() -> void:
	treat_store.show()

func _alley_menu() -> void:
	alley_menu_main.show()


func _on_btn_back_to_alley_menu_pressed() -> void:
	treat_store.hide()

func _current_menu_in_game() -> void:
	in_game_menu.show()
	
func _on_btn_coffee_recipe_pressed() -> void:
	recipe_backdrop.show()
	$Recipes/Control/MarginContainer/MarginContainer/VBoxContainer/TabContainer/Drinks/CoffeeRecipe.show()


func _on_btn_recipes_pressed() -> void:
	recipe_menu.show()


func _on_btn_water_recipe_pressed() -> void:
	recipe_backdrop.show()
	$Recipes/Control/MarginContainer/MarginContainer/VBoxContainer/TabContainer/Drinks/WaterRecipe.show()
