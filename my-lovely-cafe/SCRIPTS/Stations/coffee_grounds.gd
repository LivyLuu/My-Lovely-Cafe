extends Node3D

@export var collision_area: CollisionShape3D

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass

func _on_coffee_collision_body_entered(body: RigidBody3D) -> void:
	if body.is_in_group("coffee_scoop"):
		SignalBus.scoop_entered_coffee_zone.emit()
		print("coffee scoop in coffee grounds collider")
