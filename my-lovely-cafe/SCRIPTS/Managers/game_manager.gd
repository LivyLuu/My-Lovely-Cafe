extends Node

signal money_changed(new_total: int)

#region ---------DESKTOP MODE SCENE ---------
@export var desktop_player_scene: PackedScene = preload("res://! PREFABS/Player/desktop_mode.tscn")
#endregion ------------------------------

#region ---------GAME SAVE DATA ---------
@export var levels: Array[PackedScene] = []
#endregion ------------------------------

@export var current_level_menu: Menu
enum Menu { MAIN, IN_GAME, ALLEY, SHOP }
signal menu_changed(menu: Menu)
var current_menu := Menu.MAIN:
	set(value):
		current_menu = value
		menu_changed.emit(value)
		
var total_money: int = 0
var current_level: int = 1
var highest_level_unlocked: int = 1

func _ready() -> void:
	print("Game manager running")
	#region ------ recieve signals ------------
	SignalBus.start_desktop_mode.connect(on_xr_failed_to_initialize)
	print("GM obtained desktop scene -- ready, listening for nodes")
	#endregion -------------------------------
func _desktop_starting(node: Node) -> void:
	if node is XRToolsStartXR:
		print("added desktop scene : found a StartXR node")
		node.xr_failed_to_initialize.connect(on_xr_failed_to_initialize)
		
func on_xr_failed_to_initialize() -> void:
	print(" XR signal to receive")
	_enter_desktop_mode.call_deferred()
	
func _enter_desktop_mode() -> void:
	print("no open XR detected, appending Desktop Mode Scene")
	var scene := get_tree().current_scene
	var origin := scene.find_children("*", "XROrigin3D", true, false).front() as XROrigin3D
	var desktop_player := desktop_player_scene.instantiate() as Node3D
	scene.add_child(desktop_player)
	if origin:
		desktop_player.global_transform = origin.global_transform  # spawn where the rig was
		origin.visible = false
		origin.process_mode = Node.PROCESS_MODE_DISABLED
	desktop_player.get_node("Camera3D").current = true
	#
#region --------- SAVE ---------
func get_current_level_scene() -> PackedScene:
	return levels[current_level - 1]
#endregion ------------------------

func add_money(amount: int) -> void:
	total_money += amount
	money_changed.emit(total_money)

func complete_level(money_earned: int, did_win: bool) -> void:
	add_money(money_earned)
	if did_win and current_level == highest_level_unlocked:
		highest_level_unlocked += 1
