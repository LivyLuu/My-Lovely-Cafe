@tool
extends EditorPlugin

var _inspector_plugin: EditorInspectorPlugin
var _region_colorizer: Node


func _enter_tree() -> void:
	_inspector_plugin = preload("res://addons/candy_group_colors/group_color_inspector.gd").new()
	add_inspector_plugin(_inspector_plugin)
	_region_colorizer = preload("res://addons/candy_group_colors/region_colorizer.gd").new()
	add_child(_region_colorizer)


func _exit_tree() -> void:
	remove_inspector_plugin(_inspector_plugin)
	_inspector_plugin = null
	if _region_colorizer:
		_region_colorizer.queue_free()
		_region_colorizer = null
