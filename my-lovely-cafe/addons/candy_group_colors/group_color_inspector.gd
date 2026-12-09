@tool
extends EditorInspectorPlugin
## Finds the "# color: ..." comments on @export_group / @export_subgroup lines of the edited
## object's script, and drops an invisible marker into each matching Inspector section.
## The marker does the painting (see group_color_marker.gd).

const Marker := preload("res://addons/candy_group_colors/group_color_marker.gd")

# Any @export_group(...) / @export_subgroup(...) line: (1) "sub" or nothing, (2) the name.
static var _group_re := RegEx.create_from_string(r"""@export_(sub)?group\s*\(\s*["']([^"']*)["']""")
# The color comment after it on the same line:  # color: pink   (colour, = and no colon work too)
static var _color_re := RegEx.create_from_string(r"""\)[^#]*#\s*colou?r\s*[:=]?\s*(.+)$""")
static var _cache := {} # script path -> [source hash, {group path: Color}]


func _can_handle(object: Object) -> bool:
	return not _colors_for(object).is_empty()


func _parse_group(object: Object, group: String) -> void:
	var colors := _colors_for(object)
	if colors.has(group):
		var marker := Marker.new()
		marker.color = colors[group]
		add_custom_control(marker)


# {"Fur": Color, "Fur/Fluff": Color, ...} for the object's script and the scripts it extends.
static func _colors_for(object: Object) -> Dictionary:
	var out := {}
	var script := object.get_script() as Script
	while script != null:
		var found := _parse_script(script)
		for key in found:
			if not out.has(key): # the most derived script wins
				out[key] = found[key]
		script = script.get_base_script()
	return out


static func _parse_script(script: Script) -> Dictionary:
	if not script.has_source_code():
		return {}
	var source := script.source_code
	var key := script.resource_path
	var h := source.hash()
	if _cache.has(key) and _cache[key][0] == h:
		return _cache[key][1] # unchanged since last time: no re-reading
	var colors := {}
	var current_group := ""
	for line in source.split("\n"):
		var g := _group_re.search(line)
		if g == null:
			continue
		var name := g.get_string(2)
		var path := name
		if g.get_string(1) == "sub":
			# Godot names a subgroup "Group/Subgroup", so remember which group we are in
			path = current_group + "/" + name if not current_group.is_empty() else name
		else:
			current_group = name
		var c := _color_re.search(line, g.get_end())
		if c != null and not name.is_empty():
			var color := Color.from_string(c.get_string(1).strip_edges(), Color(0, 0, 0, 0))
			if color.a > 0.0:
				colors[path] = color
	_cache[key] = [h, colors]
	return colors
