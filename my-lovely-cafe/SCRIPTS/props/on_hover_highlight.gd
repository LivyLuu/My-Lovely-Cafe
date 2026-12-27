extends Node
class_name OnHoverHighlight
## Puts a material on top of the mesh while a hand is close enough to pick the object up.

@export var hover_material: Material
@export var highlight_mesh: MeshInstance3D
@export var pickable: XRToolsPickable

# The end of each material's Next Pass chain, which is where the hover material goes.
var _last_passes: Array[Material] = []


func _ready() -> void:
	if highlight_mesh.material_override: # this one covers the whole mesh, so the others don't show
		highlight_mesh.material_override = _own_copy(highlight_mesh.material_override)
	else:
		for i in highlight_mesh.get_surface_override_material_count():
			var material := highlight_mesh.get_active_material(i)
			if material:
				highlight_mesh.set_surface_override_material(i, _own_copy(material))
	pickable.highlight_updated.connect(_on_highlight_updated)


# XR Tools sends this when a hand gets close enough to grab, and again when it leaves or grabs it.
func _on_highlight_updated(_pickable: XRToolsPickable, enable: bool) -> void:
	for material in _last_passes:
		material.next_pass = hover_material if enable else null


# A copy just for this object, so others using the same material don't light up too.
func _own_copy(material: Material) -> Material:
	var copy: Material = material.duplicate()
	var last := copy
	while last.next_pass: # walk past the outline to the end
		last.next_pass = last.next_pass.duplicate()
		last = last.next_pass
	_last_passes.append(last)
	return copy
