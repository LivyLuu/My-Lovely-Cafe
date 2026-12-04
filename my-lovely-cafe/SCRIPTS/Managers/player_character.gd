class_name PlayerCharacter
extends XROrigin3D


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	add_to_group("player") # so npcs can notice when "player" walks into collision
