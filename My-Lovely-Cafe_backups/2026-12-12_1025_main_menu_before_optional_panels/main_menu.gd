@tool
extends CanvasLayer
@export_file("*.tscn") var new_game_scene: String = "res://! SCENES/! Game/!Start.tscn"
@export_file("*.tscn") var main_menu_scene: String = "res://! SCENES/! Game/main_menu.tscn"

@onready var decor_menu := $"Decor Menu"
@onready var level_select := $"Level Select"

func _ready() -> void:
	decor_menu.hide()
	level_select.hide()

func _on_btn_start_pressed() -> void:
	# check if there are previous saves and play
	
	# start a new game
	new_game()

func _on_btn_new_game_pressed() -> void:
	new_game()

func new_game() -> void:
	get_tree().change_scene_to_file(new_game_scene)

func _on_btn_level_select_pressed() -> void:
	$"Level Select".show()

func _on_btn_exit_pressed() -> void:
	# exit out of game no save
	get_tree().quit()

func _on_btn_back_to_main_menu_pressed() -> void:
	$"Level Select".hide()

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
	decor_menu.show()


func _on_btn_cats_pressed() -> void:
	# show cat select menu
	# u get to place cats !
	pass # Replace with function body.
