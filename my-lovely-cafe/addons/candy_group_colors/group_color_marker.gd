@tool
extends Control
## Invisible helper placed at the top of a colored Inspector section. It paints on the
## section's parent, which is drawn BEFORE the section, so Godot's own header text and the
## property editors stay on top: the header gets the color, everything inside a faded copy.

const HEADER_ALPHA := 0.55
const CONTENT_ALPHA := 0.13
const STRIPE_WIDTH := 3.0

var color := Color.WHITE

var _section: Control
var _vbox: Control
var _host: Control


func _ready() -> void:
	hide() # takes no room in the section
	_hook.call_deferred()


func _hook() -> void:
	_vbox = get_parent() as Control
	_section = _vbox.get_parent() as Control if _vbox != null else null
	if _section == null or _section.get_class() != "EditorInspectorSection":
		return
	_host = _section.get_parent() as Control
	if _host == null:
		return
	_host.draw.connect(_paint)
	if not _section.item_rect_changed.is_connected(_host.queue_redraw):
		_section.item_rect_changed.connect(_host.queue_redraw) # resized, folded, moved
	if not _vbox.visibility_changed.is_connected(_host.queue_redraw):
		_vbox.visibility_changed.connect(_host.queue_redraw)
	_host.queue_redraw()


func _paint() -> void:
	if not is_instance_valid(_section) or not _section.is_visible_in_tree():
		return
	var r := _section.get_rect() # in the host's space
	var open := is_instance_valid(_vbox) and _vbox.visible
	var header_h := _vbox.position.y if open else r.size.y
	_host.draw_rect(Rect2(r.position, Vector2(r.size.x, header_h)), Color(color, HEADER_ALPHA))
	if open:
		# Godot sizes the inner box as tall as the whole section, so clip it at the section bottom
		var content := Rect2(r.position + _vbox.position, Vector2(_vbox.size.x, r.size.y - _vbox.position.y))
		_host.draw_rect(content, Color(color, CONTENT_ALPHA))
		_host.draw_rect(Rect2(content.position, Vector2(STRIPE_WIDTH, content.size.y)), Color(color, 0.9))
