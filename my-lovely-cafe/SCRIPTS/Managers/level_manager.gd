@tool
extends Node
class_name LevelManager
# update customer_location at the end of each task
# add point for
# add point for table and you can edit so its next available table later
# share time it took and score when you end level as well!

#region ----VARIABLES----
@export_group("Updates") #color: #63C4B9
@export var money_earned_this_level: int = 0

@export_group("📝 Level") #color: #394A51
@export var current_level_menu: String
@export var day_duration: float = 180.0
@export var customers_required: int = 2
@export var move_speed: float = 2.0
@export var possible_orders: Array[MenuItem] = []

@export_group("🌍 World") #color: #394A51
@export var start_day_on_load: bool = false  # the checkbox: start as soon as the level loads
var day_active := false                        # hidden: is a day running right now?
@export var Main_Menu: PackedScene

@export_group("⚙️ Settings") # color: #424242
@export var spawn_interval_range: Vector2 = Vector2(8.0, 15.0)
@export var arrival_threshold: float = 0.05
@export var customer_path: Array[Node3D] = []
@export_subgroup("Refference Scenes")
@export var customer_scene: PackedScene
@export var coffee_maker: CoffeeMaker

#endregion --------------
#region ----RECIEVER----

#endregion --------------
#region --HIDDEN VARIABLES--
var day_timer: float
var spawn_timer: float
var current_customer: Node3D = null
var customer_location: int = 0
var customers_served: int = 0
var orders_correct: int = 0

#endregion --------------
#region -----SIGNALS-----
#signal level_complete(won: bool)
#endregion --------------

func _ready() -> void:
	if Engine.is_editor_hint():
		return

	#region ------ recieve signals ------------
	SignalBus.brewing_started.connect(coffee_brewing)
	SignalBus.brewing_ended.connect(coffee_stopped_brewing)
	SignalBus.customer_is_ordering.connect(display_customer_order)
	SignalBus.coffee_ready_to_sell.connect(waiting_for_checkout)
	SignalBus.start_day.connect(start_day) 
	SignalBus.end_day.connect(_end_day)
	SignalBus.item_profit_being_totalled.connect(_on_item_profit)
	SignalBus.cash_collected.connect(customer_dismissed) 
	GameManager.current_menu.emit(current_level_menu)
	#endregion -------------------------------
	
	if start_day_on_load:
		start_day()
	
func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not day_active:
		return
		
	day_timer -= delta
	if day_timer <= 0.0:
		_end_day()
		return
	if current_customer == null:
		spawn_timer -= delta
		if spawn_timer <= 0.0:
			_spawn_customer()

func start_day() -> void:
	print("day started !")
	if day_active:
		return # already running: don't reset the timer or spawn a second customer
	day_active = true
	day_timer = day_duration
	_spawn_customer()
	
func _spawn_customer() -> void:
	var spawn_tile := get_spawn_point()
	var customer := customer_scene.instantiate()
	add_child(customer)
	customer.global_position = spawn_tile.global_position
	customer.order_result.connect(_on_customer_order_result)
	customer.place_order(possible_orders)
	customer.state = customer.State.ENTERING
	customer.current_tile = spawn_tile
	var walk_path: Array[Node3D] = customer_path.filter(func(t): return t.tile_type != CafeTile.TileType.SPAWN)
	customer.start_walking(walk_path)
	current_customer = customer
	
func get_spawn_point() -> Node3D:
	for tile in customer_path:
		if tile.tile_type == CafeTile.TileType.SPAWN:
			return tile
	return null
#when customer reaches x point they change from entering to ordering
func _on_customer_order_result(correct: bool, payment: int) -> void:
	register_order_result(correct, payment)
	current_customer = null
	spawn_timer = randf_range(spawn_interval_range.x, spawn_interval_range.y)
func _end_day() -> void:
	day_active = false
	# Whoever is still here goes home, so nobody from this day is left asking for the old menu
	if is_instance_valid(current_customer):
		current_customer.go_home()
	end_level()
	
func register_order_result(correct: bool, payment: int) -> void:
	customers_served += 1
	if correct:
		orders_correct += 1
		money_earned_this_level += payment

func coffee_brewing() -> void:
	print("coffee started brewing!")


func coffee_stopped_brewing() -> void:
	print("coffee stopped brewing!")

func display_customer_order(item: MenuItem) -> void:
	pass

func waiting_for_checkout(item: MenuItem) -> void:
	print(item.display_name, "is ready to sell! waiting for checkout!")
	_sell_items()
	
func _sell_items() -> void:
	SignalBus.sell_items_checkout.emit()

func customer_dismissed() -> void:
	print("level manager sees that cash is collected and customer is dismissed !")
	
	pass

func _on_item_profit(item_profit: int) -> void:
	money_earned_this_level += item_profit
	
func end_level() -> void:
	print("level ended!")
	#var did_win := orders_correct >= customers_required
	#GameManager.complete_level(money_earned_this_level, did_win)
	#level_complete.emit(did_win)
	
	
