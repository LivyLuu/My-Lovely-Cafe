extends MeshInstance3D
## The liquid inside a glass. The glass's Contents node calls fill_with() whenever its drink
## changes, so this shows that drink's colors (set on the MenuItem: Fill Color / Surface Color).

func _ready() -> void:
	hide() # empty until something fills it
	# Every copy of the glass scene shares ONE liquid material. Give this glass its own copy,
	# or turning one cup blue would turn every cup blue.
	if material_override:
		material_override = material_override.duplicate()

func fill_with(item: MenuItem) -> void:
	var mat := material_override as ShaderMaterial
	if mat:
		mat.set_shader_parameter("_FillColor", item.fill_color)
		mat.set_shader_parameter("_SurfaceColor", item.surface_color)
	show()
