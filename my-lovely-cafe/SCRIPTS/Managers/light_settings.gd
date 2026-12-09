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
@export_enum("s☀️", "🌧️", "❄️", "🌫️") var weather_type : int

#on ready get the light scene
@onready var world_light: WorldEnvironment = $WorldEnvironment
@onready var directional_light: DirectionalLight3D = $DirectionalLight3D

var tween: Tween  # empty on purpose, filled each time we fade
enum TimeOfDay { DAY, MIDDAY, NIGHT }

signal time_of_day_changed(new_time: TimeOfDay)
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

func _daytime() -> void:
	if tween:
		tween.kill()  # stop a fade that's still running
	tween = create_tween().set_parallel(true)  # everything will tween together
	   # edit world light
	tween.tween_property(world_light, "glow_strength", 2.0, 1.0)  # from 2 -> 1
	tween.tween_property(world_light, "light_energy", 0.57, 1.0)  
		# edit directional light
	tween.tween_property(directional_light, "light_color", Color("#ff9a56"), 2.0)
	tween.tween_property(directional_light, "light_energy", 0.788, 1.0)  	
		# signal that it is daytimw
	pass

func _nighttime() -> void:
	if tween:
		tween.kill()  # stop a fade that's still running
	tween = create_tween().set_parallel(true)  # everything will tween together
		# edit world light
	tween.tween_property(world_light, "glow_strength", 1.0, 2.0)  # from 1 -> 2
	tween.tween_property(world_light, "light_energy", 0.1, 0.57)  	
		# edit directional light
	tween.tween_property(directional_light, "light_color", Color("#2b2359"), 2.0) 
	tween.tween_property(directional_light, "light_energy", 1.0, 0.788)  	 	
		# signal that it is nighttime
	pass
	
func _midday() -> void:
	if tween:
		tween.kill()  # stop a fade that's still running
	tween = create_tween().set_parallel(true)  # everything will tween together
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
