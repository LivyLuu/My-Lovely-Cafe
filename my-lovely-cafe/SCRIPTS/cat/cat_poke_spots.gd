extends BoneAttachment3D

var cat: CatControl

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	$"../LookAtModifier3D".active = true
	$"../LookAtModifier3D2".active = true
	$"../HeadPatLookWiggle".active = false
	cat = _find_cat_control()

func _find_cat_control() -> CatControl:
	var node := get_parent()
	while node and not node is CatControl:   # keep climbing until we find the cat
		node = node.get_parent()
	return node

func _on_r_eye_collide_body_entered(body: Node3D) -> void:
	print("poking R eye!")
	cat.set("blend_shapes/Reye.closed/override_animation", true)  # animation can't touch it now
	cat.set("blend_shapes/Reye.closed/value", 1.0)                # fully shut

func _on_head_collide_body_entered(body: Node3D) -> void:
	print("petting head")
	var wiggle := $"../HeadPatLookWiggle" as LookAtModifier3D
	$"../LookAtModifier3D".active = false
	$"../LookAtModifier3D2".active = false
	wiggle.target_node = wiggle.get_path_to(body)   # a path, not the node
	wiggle.active = true
	
	
func _on_leye_collide_body_entered(body: Node3D) -> void:
	print("poking L eye!")
	cat.set("blend_shapes/Leye.closed/override_animation", true)  # animation can't touch it now
	cat.set("blend_shapes/Leye.closed/value", 1.0)   


func _on_r_eye_collide_area_shape_exited(area_rid: RID, area: Area3D, area_shape_index: int, local_shape_index: int) -> void:
	print("no longer poking R eye")
	cat.set("blend_shapes/Reye.closed/value", 0.0)
	cat.set("blend_shapes/Reye.closed/override_animation", false) # blinking takes over again
	


func _on_leye_collide_area_shape_exited(area_rid: RID, area: Area3D, area_shape_index: int, local_shape_index: int) -> void:
	print("no longer poking L eye")
	cat.set("blend_shapes/Leye.closed/value", 0.0)
	cat.set("blend_shapes/Leye.closed/override_animation", false) # blinking takes over again
	


func _on_head_collide_area_shape_exited(area_rid: RID, area: Area3D, area_shape_index: int, local_shape_index: int) -> void:
	print("no longer petting head")
	$"../HeadPatLookWiggle".active = false
	$"../LookAtModifier3D".active = true
	$"../LookAtModifier3D2".active = true
