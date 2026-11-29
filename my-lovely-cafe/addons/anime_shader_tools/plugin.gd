@tool
extends EditorPlugin
## Adds "Transparency" and "Backface Culling" controls to the top of any material using the anime
## atmospheric shader. Editor only: nothing here runs in the game. Changing them swaps the material to
## the matching version of the shader (same code and settings), so a material only pays for what it uses.

var _inspector: EditorInspectorPlugin


func _enter_tree() -> void:
	_inspector = MaterialOptions.new()
	_inspector.undo_redo = get_undo_redo()
	add_inspector_plugin(_inspector)


func _exit_tree() -> void:
	remove_inspector_plugin(_inspector)
	_inspector = null


class MaterialOptions extends EditorInspectorPlugin:
	# File names only, looked up beside whichever one the material uses, so the folder can be moved.
	# Order matches the dropdown; "_double_sided" is added when Backface Culling is off.
	const NAMES := ["anime_atmospheric", "anime_atmospheric_cutout", "anime_atmospheric_transparent"]
	const LABELS := ["Opaque", "Cutout (holes)", "Transparent (see-through)"]
	const DOUBLE_SIDED := "_double_sided"

	var undo_redo: EditorUndoRedoManager

	static func _file_name(mode: int, culled: bool) -> String:
		return NAMES[mode] + ("" if culled else DOUBLE_SIDED) + ".gdshader"

	# {"mode": int, "culled": bool} for a material using one of the anime shaders, otherwise empty.
	static func _choice_of(material: ShaderMaterial) -> Dictionary:
		if material == null or material.shader == null:
			return {}
		var file := material.shader.resource_path.get_file()
		for mode in NAMES.size():
			for culled in [true, false]:
				if file == _file_name(mode, culled):
					return {"mode": mode, "culled": culled}
		return {}

	func _can_handle(object: Object) -> bool:
		return not _choice_of(object as ShaderMaterial).is_empty()

	func _parse_begin(object: Object) -> void:
		var material := object as ShaderMaterial
		var choice := _choice_of(material)

		var row := HBoxContainer.new()
		var label := Label.new()
		label.text = "Transparency"
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var dropdown := OptionButton.new()
		dropdown.name = "Transparency"
		dropdown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dropdown.clip_text = true
		for text in LABELS:
			dropdown.add_item(text)
		dropdown.select(choice.mode)
		dropdown.tooltip_text = "Opaque: solid. The cheapest.\nCutout: holes where the texture is transparent (gates, leaves). Cheap.\nTransparent: smooth see-through (glass). The most expensive; casts no shadow."
		row.add_child(label)
		row.add_child(dropdown)
		add_custom_control(row)

		var box := CheckBox.new()
		box.text = "Backface Culling"
		box.tooltip_text = "On: only the front of each face is drawn.\nOff: both sides are drawn (for thin things like leaves, paper or curtains)."
		box.set_pressed_no_signal(choice.culled)
		add_custom_control(box)

		dropdown.item_selected.connect(func(mode: int) -> void:
			_use_shader(material, mode, _choice_of(material).culled))
		box.toggled.connect(func(culled: bool) -> void:
			_use_shader(material, _choice_of(material).mode, culled))

	func _use_shader(material: ShaderMaterial, mode: int, culled: bool) -> void:
		var old_shader := material.shader
		var path := old_shader.resource_path.get_base_dir().path_join(_file_name(mode, culled))
		if not ResourceLoader.exists(path):
			push_error("Anime Shader Tools: missing shader " + path)
			return
		var new_shader: Shader = load(path)
		if new_shader == old_shader:
			return
		# The material keeps its parameter values, because all versions share the same parameters.
		undo_redo.create_action("Change Anime Shader Version")
		undo_redo.add_do_property(material, "shader", new_shader)
		undo_redo.add_do_method(material, "notify_property_list_changed")
		undo_redo.add_undo_property(material, "shader", old_shader)
		undo_redo.add_undo_method(material, "notify_property_list_changed")
		undo_redo.commit_action()
