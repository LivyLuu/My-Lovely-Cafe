@tool
class_name LightSettings
extends Node

# @exports
@export_group("🕓 Time of Day") # color: #cead31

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

@export var current_weather: WeatherStyle = WeatherStyle.SUNNY:
	set(value):
		current_weather = value
		if not is_node_ready():
			return # still loading: the @onready lights don't exist yet
		match current_weather:
			WeatherStyle.SUNNY: _sunny()
			WeatherStyle.RAINY: _raining()
			WeatherStyle.SNOW: _snow()
			WeatherStyle.FOG: _fog()
		time_of_day_changed.emit(current_weather)
		
#on ready get the light scene
@onready var world_light: WorldEnvironment = $WorldEnvironment
@onready var directional_light: DirectionalLight3D = $DirectionalLight3D

var tween: Tween  # empty on purpose, filled each time we fade
var _fade_seconds := -1.0  # set while change_time_of_day() runs. -1 = use the usual times
enum TimeOfDay { DAY, MIDDAY, NIGHT }
enum WeatherStyle { SUNNY, RAINY, SNOW, FOG }

signal time_of_day_changed(new_time: TimeOfDay)
signal weather_changed(new_weather: WeatherStyle)

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if not Engine.is_editor_hint():  # editor: only the dropdown touches the lights
		_apply_time()
	pass # Replace with function body.

func _apply_time() -> void:
	match time_of_day:
		TimeOfDay.DAY: _daytime()
		TimeOfDay.MIDDAY: _midday()
		TimeOfDay.NIGHT: _nighttime()
	time_of_day_changed.emit(time_of_day)

## Fades to another time of day over `seconds` (0 = right away). Used by the dialogue's
## "Change Time Of Day" event. Setting time_of_day yourself still uses the usual fade times below.
func change_time_of_day(new_time: TimeOfDay, seconds: float) -> void:
	_fade_seconds = maxf(seconds, 0.0)
	time_of_day = new_time   # runs the matching fade below, and tells everyone with the signal
	_fade_seconds = -1.0     # back to the usual fade times

# How long a fade takes: the usual time, unless change_time_of_day() asked for its own.
func _seconds(usual: float) -> float:
	return usual if _fade_seconds < 0.0 else _fade_seconds

func _daytime() -> void:
	if tween:
		tween.kill()  # stop a fade that's still running
	tween = create_tween().set_parallel(true)  # everything will tween together
	   # edit world light
	tween.tween_property(world_light.environment, "glow_strength", 1.0, _seconds(2.0)) # TWEEN FROM 2 TO 1
	tween.tween_property(world_light.environment, "background_energy_multiplier", 1.0, _seconds(0.57))  
		# edit directional light
	tween.tween_property(directional_light, "light_color", Color("#ffe7a1"), _seconds(2.0))
	tween.tween_property(directional_light, "light_energy", 1.0, _seconds(0.788))  	
		# signal that it is daytimw
	pass

func _nighttime() -> void:
	if tween:
		tween.kill()  # stop a fade that's still running
	tween = create_tween().set_parallel(true)  # everything will tween together
		# edit world light
	tween.tween_property(world_light.environment, "glow_strength", 2.0, _seconds(1.0))  # from 1 -> 2
	tween.tween_property(world_light.environment, "background_energy_multiplier", 0.57, _seconds(0.1))
		# edit directional light
	tween.tween_property(directional_light, "light_color", Color("#2b2359"), _seconds(2.0)) 
	tween.tween_property(directional_light, "light_energy", 0.788, _seconds(1.0))  	 	
		# signal that it is nighttime
	pass
	
func _midday() -> void:
	if tween:
		tween.kill()  # stop a fade that's still running
	tween = create_tween().set_parallel(true)  # everything will tween together
	   # edit world light
	tween.tween_property(world_light.environment, "glow_strength", 2.0, _seconds(1.0))
	tween.tween_property(world_light.environment, "background_energy_multiplier", 0.57, _seconds(1.0))  
		# edit directional light
	tween.tween_property(directional_light, "light_color", Color("#ff9a56"), _seconds(2.0))
	tween.tween_property(directional_light, "light_energy", 0.788, _seconds(1.0))  	
		# signal that it is daytimw
	pass

#region --------- WEATHER ---------
func _sunny() -> void:
	$"Weather/Glowy Dust".show()
	$"Weather/Rain".hide()
	pass
	
func _raining() -> void:
	$"Weather/Rain".show()
	$"Weather/Glowy Dust".hide()
	pass
	
func _snow() -> void:
	$"Weather/Rain".hide()
	$"Weather/Glowy Dust".hide()
	pass

func _fog() -> void:
	$"Weather/Rain".hide()
	$"Weather/Glowy Dust".hide()
	pass
	
#endregion ------------------------
