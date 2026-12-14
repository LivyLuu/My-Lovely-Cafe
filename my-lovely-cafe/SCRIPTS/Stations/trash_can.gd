extends Node3D

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass

func _on_trash_collider_body_entered(body: Node3D) -> void:
	print("trash sees object")
	body.queue_free()
