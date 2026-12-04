@tool
class_name CatPose
extends Node3D

const SPEED = 4.0

@export var animation_player: AnimationPlayer
@export_enum("Starting Animation") var animation_to_play: String = ""


func _get_property_list() -> Array[Dictionary]:
	var options := ["Starting Animation"]

	if is_instance_valid(animation_player):
		options.append_array(animation_player.get_animation_list())

	return [{
		"name": "animation_to_play",
		"type": TYPE_STRING,
		"hint": PROPERTY_HINT_ENUM,
		"hint_string": ",".join(options)
	}]

func _ready() -> void:
	if not Engine.is_editor_hint() and is_instance_valid(animation_player):
		if animation_to_play != "" and animation_to_play != "Select an Animation":
			animation_player.play(animation_to_play)

func _validate_property(property: Dictionary) -> void:
	if property.name == "animation_to_play":
		property.usage |= PROPERTY_USAGE_EDITOR
