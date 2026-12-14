extends BoneAttachment3D


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	$"../LookAtModifier3D".active = true
	$"../LookAtModifier3D2".active = true

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass


func _on_r_eye_collide_body_entered(body: Node3D) -> void:
	print("poking R eye!")
	$"../LookAtModifier3D".active = false
	$"../LookAtModifier3D2".active = false

func _on_head_collide_body_entered(body: Node3D) -> void:
	print("petting head")
	



func _on_leye_collide_body_entered(body: Node3D) -> void:
	print("poking L eye!")
