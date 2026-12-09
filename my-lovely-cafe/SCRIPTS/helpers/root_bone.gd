extends Skeleton3D

func add_root_bone(skeleton: Skeleton3D, old_root_name: String, new_root_name: String = "Root") -> void:
	var old_root_idx := skeleton.find_bone(old_root_name)
	if old_root_idx == -1:
		return

	var new_root_idx := skeleton.add_bone(new_root_name)
	skeleton.set_bone_rest(new_root_idx, Transform3D.IDENTITY)
	skeleton.set_bone_parent(new_root_idx, -1)
	skeleton.set_bone_parent(old_root_idx, new_root_idx)
