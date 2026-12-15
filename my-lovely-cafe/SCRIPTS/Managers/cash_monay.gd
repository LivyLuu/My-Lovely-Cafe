extends Node3D
## Spawns one coin per $ the sold item is worth, and flies them along the markers.

@export var coin_scene: PackedScene
@export var path: Array[Marker3D] = []    # drag in 1, 2, 3 (in order)
@export var time_per_marker: float = 0.4  # seconds to fly between two markers
@export var time_between_coins: float = 0.1

var _coins_flying := 0

func _ready() -> void:
	SignalBus.item_profit_being_totalled.connect(_on_profit)   # no () : hand over the function

# The customer sends the item's price here (coffee = 7, water = 3).
func _on_profit(item_profit: int) -> void:
	for i in item_profit:
		_launch_coin(i * time_between_coins)   # each coin leaves a bit after the one before

func _launch_coin(wait: float) -> void:
	if path.is_empty():
		return
	var coin := coin_scene.instantiate() as Node3D
	add_child(coin)
	coin.global_position = path[0].global_position   # start on the first marker
	_coins_flying += 1

	var tween := coin.create_tween()   # belongs to the coin: freed together
	tween.tween_interval(wait)        # wait its turn
	for marker in path.slice(1):      # then fly to each marker after the first, in order
		tween.tween_property(coin, "global_position", marker.global_position, time_per_marker)
	tween.tween_callback(_coin_arrived.bind(coin))

func _coin_arrived(coin: Node3D) -> void:
	coin.queue_free()
	_coins_flying -= 1
	if _coins_flying == 0:
		SignalBus.cash_collected.emit()   # "all coins done", like your note says
