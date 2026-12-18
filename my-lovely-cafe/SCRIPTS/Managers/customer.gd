extends Node3D
class_name Customer

enum State { ENTERING, WAITING_TO_ORDER, ORDERING, WAITING_FOR_ORDER, VERIFYING, LEAVING_HAPPY, LEAVING_UPSET }
var order: MenuItem

@onready var vision_area: Area3D = $VisionArea
@onready var look_at_modifier_3d: LookAtModifier3D = $Customer/Skeleton3D/LookAtModifier3D
signal order_placed(item: MenuItem)
signal order_result(correct: bool, payment: int)
signal customer_starts_walking
signal customer_stops_walking
signal waypoint_reached(marker: Node3D)
signal path_completed
var served_item: MenuItem = null   # WHAT is on the counter
# on ready/spawn get the "path" from the level manager in scene and walk it
var state: State = State.ENTERING
var desired_item: MenuItem
var customer_plans_to_walk: Array[Node3D] = []
var current_index: int = 0
var current_tile
var waiting_for_sale: bool = false
var walk_tween: Tween   # the walk to the next tile, so leaving can stop it
var item_profit: int = 0

@export var sink_depth: float = 2.5   # meters to drop below the floor
@export var sink_time: float = 1.5    # seconds it takes
@export var face_marker: Node3D
@export var move_speed: float = 2.0  # meters per second

func _ready() -> void:
	SignalBus.coffee_ready_to_sell.connect(_on_item_ready_to_sell)   
	SignalBus.cash_collected.connect(_on_item_sold) 
	SignalBus.sell_items_checkout.connect(_on_register_clicked)


func place_order(possible_orders: Array[MenuItem]) -> void:
	desired_item = possible_orders.pick_random()
	state = State.WAITING_TO_ORDER
	order_placed.emit(desired_item)

#func receive_item(served_item: MenuItem) -> void:
	#state = State.VERIFYING
	#var correct := served_item != null and served_item.id == desired_item.id
	#state = State.LEAVING_HAPPY if correct else State.LEAVING_UPSET
	#order_result.emit(correct, desired_item.price)

#region -----Customer WALK-----
func start_walking(waypoints: Array[Node3D]) -> void:
	customer_plans_to_walk = waypoints
	current_index = 0
	customer_starts_walking.emit()
	_advance()
 
func _face_toward(target: Vector3) -> void:
	# Uses the Face marker as the source of truth for "which way is
	# forward" instead of assuming Godot's default -Z convention — so
	# it works correctly no matter how the character mesh is modeled.
	var current_dir := face_marker.global_position - global_position
	current_dir.y = 0.0
	current_dir = current_dir.normalized()
 
	var desired_dir := target - global_position
	desired_dir.y = 0.0
	desired_dir = desired_dir.normalized()
 
	if current_dir.length() > 0.001 and desired_dir.length() > 0.001:
		var angle := current_dir.signed_angle_to(desired_dir, Vector3.UP)
		rotate_y(angle)
 
func _advance() -> void:
	if current_index >= customer_plans_to_walk.size():
		customer_stops_walking.emit()
		path_completed.emit()
		return
 
	var next_tile = customer_plans_to_walk[current_index]
	var distance := global_position.distance_to(next_tile.global_position)
	var duration := distance / move_speed
 
	_face_toward(next_tile.global_position)
 
	walk_tween = create_tween()
	walk_tween.tween_property(self, "global_position", next_tile.global_position, duration)
	await walk_tween.finished
 
	current_tile = next_tile
	current_index += 1
	waypoint_reached.emit(next_tile)
 
	if next_tile.tile_type == CafeTile.TileType.ORDER:
		state = State.ORDERING
		customer_stops_walking.emit()
		state = State.ORDERING
		SignalBus.customer_is_ordering.emit(desired_item)
		return  # paused here — level manager / order system resumes it later
 
	_advance()

func _on_item_ready_to_sell(item: MenuItem) -> void:
	if state == State.LEAVING_HAPPY or state == State.LEAVING_UPSET:
		return   # already on the way out
	print("customer sees ", item.display_name, " on the counter")
	served_item = item
	waiting_for_sale = true

func _on_register_clicked() -> void:
	if not waiting_for_sale:
		return   # register clicked, but there's nothing on the counter for me
	waiting_for_sale = false   # used it up: the next click needs a new cup
	if served_item.name_in_code == desired_item.name_in_code:
		state = State.LEAVING_HAPPY
		_leave_happy()
	else:
		print("that's not what I ordered!")
	SignalBus.collect_cash.emit()
	
func _on_item_sold(item: MenuItem) -> void:   # the data shows up here
	print("customer sees ", item.display_name, " on the counter")

func _find_nearest_seat() -> CafeTile:
	print("customer is leaving to seat")
	var nearest: CafeTile = null
	var nearest_distance := INF          # INF = infinitely far, so the first seat always wins
	for seat in get_tree().get_nodes_in_group("seat"):
		var distance := global_position.distance_squared_to(seat.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = seat
	return nearest                       # null if there are no seats
	# Change the group of that chair to occupied
	# signal chair_taken(#?)
	#seat.remove_from_group("seats")     # no longer in the list of free seats
	#seat.add_to_group("occupied")       # now in the "taken" list

func _on_check_player_timer_timeout() -> void:
	var player = get_tree().get_first_node_in_group("player_body")
	var bodies = vision_area.get_overlapping_bodies()
	if player in bodies:
		look_at_modifier_3d.target_node = player.get_path()
		look_at_modifier_3d.active = true
	else:
		look_at_modifier_3d.active = false

func _leave_happy():
	print ("customer is leaving happy")
	#update GameManager total_money to desired_item.
	#add points + 1 to customers served
	SignalBus.item_profit_being_totalled.emit(desired_item.price)
	_sink_and_leave()

# The day is over: leave without buying anything. Called by the level manager.
func go_home() -> void:
	if state == State.LEAVING_HAPPY or state == State.LEAVING_UPSET:
		return   # already leaving
	state = State.LEAVING_UPSET
	waiting_for_sale = false
	_sink_and_leave()

func _sink_and_leave() -> void:
	if walk_tween:
		walk_tween.kill()   # stop walking, or the walk and the sinking would pull against each other
	$Customer/Skeleton3D/Collider.collision_layer = 0   # don't bump cups or the player on the way down
	SignalBus.customer_exiting.emit()
	var tween := create_tween()
	tween.tween_property(self, "global_position:y", global_position.y - sink_depth, sink_time) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)   # tiny hop up, then down
	tween.tween_callback(queue_free)   # runs only after the slide is done
	pass
#endregion --------------------------------------
