@tool
class_name LightSettings
extends Node

# @exports
@export_group("🕓 Time of Day") # color: #cead31
enum TimeOfDay { DAY, MIDDAY, NIGHT }
@export var time_of_day: TimeOfDay = TimeOfDay.DAY:
	set(value):
		time_of_day = value
		if not is_node_ready():
			return # still loading: the @onready lights don't exist yet
		match time_of_day:
			TimeOfDay.DAY: _daytime()
			TimeOfDay.MIDDAY: _midday()
			TimeOfDay.NIGHT: _nighttime()
		time_of_day_changed.emit(time_of_day)
		
@export_group("Weather") # color: #335b62
@export_enum("s☀️", "🌧️", "❄️", "🌫️") var weather_type : int

#on ready get the light scene
@onready var world_light: WorldEnvironment = $WorldEnvironment
@onready var directional_light: DirectionalLight3D = $DirectionalLight3D
# dust and rain and the directional light and all that jazz
var tween := create_tween()

signal time_of_day_changed(new_time: TimeOfDay)
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func _daytime() -> void:
	# USE TWEEN FOR PRETTY TRANSITIONS
	tween.tween_property(world_light, "glow_strength", 2.0, 1.0)  # from 2 -> 1
	# energy multiplier 1
	# signal that it is daytimw
	pass

func _nighttime() -> void:
	# energy multiplier 0.57
	tween.tween_property(world_light, "glow_strength", 1.0, 2.0)  # from 1 -> 2
	# signal that it is nighttime
	pass
	
func _midday() -> void:
	pass

#region --------- WEATHER ---------
func _sunny() -> void:
	pass
	
func _raining() -> void:
	pass
	
func _snow() -> void:
	pass

func _fog() -> void:
	pass
	
func _glow_particles() -> void:
	pass
#endregion ------------------------
