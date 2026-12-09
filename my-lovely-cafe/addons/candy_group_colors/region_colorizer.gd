@tool
extends Node
## Colors #region blocks in the script editor. Put a color comment on the region line:
##     #region Lighting # color: #cead31
## The #region / #endregion lines get the color, every line inside a faded copy.
## Only line backgrounds change, so Godot's normal code colors stay as they are.

const HEADER_ALPHA := 0.35
const CONTENT_ALPHA := 0.08

static var _color_re := RegEx.create_from_string(r"""#\s*colou?r\s*[:=]?\s*(.+)$""")

var _hooked := {} # CodeEdit id -> true, once its text_changed is connected
var _painted := {} # CodeEdit id -> lines we colored last time
var _pending := {} # CodeEdit id -> true while a repaint is queued
var _sample := {} # CodeEdit id -> [line, Color]: one painted line, to notice when Godot wipes them
var _current: CodeEdit # the script editor currently on screen


func _ready() -> void:
	EditorInterface.get_script_editor().editor_script_changed.connect(_on_script_changed)
	_on_script_changed(null)


# Godot re-checks a script for errors shortly after it opens and after you stop typing, and that
# clears every line background. One cheap look per frame at one line we painted tells us to repaint.
func _process(_delta: float) -> void:
	if not is_instance_valid(_current):
		return
	var s = _sample.get(_current.get_instance_id())
	if s != null and s[0] < _current.get_line_count() \
			and not _current.get_line_background_color(s[0]).is_equal_approx(s[1]):
		_queue_paint(_current)


func _exit_tree() -> void:
	# leave the editor exactly as it was
	for id in _painted:
		var ce := instance_from_id(id) as CodeEdit
		if is_instance_valid(ce):
			for line in _painted[id]:
				if line < ce.get_line_count():
					ce.set_line_background_color(line, Color(0, 0, 0, 0))
	_painted.clear()


func _on_script_changed(_script: Script) -> void:
	# The signal fires before the editor has switched over and filled in the text, so wait a frame.
	_hook_current.call_deferred()


func _hook_current() -> void:
	var editor := EditorInterface.get_script_editor().get_current_editor()
	var ce := editor.get_base_editor() as CodeEdit if editor else null
	if ce == null:
		return
	_current = ce
	var id := ce.get_instance_id()
	if not _hooked.has(id):
		_hooked[id] = true
		ce.text_changed.connect(_queue_paint.bind(ce)) # repaint while you type
	_queue_paint(ce)


# Typing fires text_changed on every key, so all changes in one frame become one repaint.
func _queue_paint(ce: CodeEdit) -> void:
	var id := ce.get_instance_id()
	if _pending.has(id):
		return
	_pending[id] = true
	_paint.call_deferred(ce)


func _paint(ce: CodeEdit) -> void:
	if not is_instance_valid(ce):
		return
	var id := ce.get_instance_id()
	_pending.erase(id)
	var colors := {} # line -> Color
	var stack: Array = [] # one entry per open region: its Color, or null if it has none
	for i in ce.get_line_count():
		var text := ce.get_line(i).strip_edges(true, false)
		if text.begins_with("#region"):
			var own = null
			var m := _color_re.search(text, 7)
			if m:
				var c := Color.from_string(m.get_string(1).strip_edges(), Color(0, 0, 0, 0))
				if c.a > 0.0:
					own = c
			if own != null:
				colors[i] = Color(own, HEADER_ALPHA)
			elif _innermost(stack) != null:
				colors[i] = Color(_innermost(stack), CONTENT_ALPHA) # plain region inside a colored one
			stack.push_back(own)
		elif text.begins_with("#endregion"):
			var c = _innermost(stack)
			if c != null:
				colors[i] = Color(c, HEADER_ALPHA * 0.6)
			if not stack.is_empty():
				stack.pop_back()
		else:
			var c = _innermost(stack)
			if c != null:
				colors[i] = Color(c, CONTENT_ALPHA)
	# clear lines we colored last time that aren't colored now (e.g. a region was deleted)
	for line in _painted.get(id, PackedInt32Array()):
		if not colors.has(line) and line < ce.get_line_count():
			ce.set_line_background_color(line, Color(0, 0, 0, 0))
	for line in colors:
		ce.set_line_background_color(line, colors[line])
	_painted[id] = PackedInt32Array(colors.keys())
	if colors.is_empty():
		_sample.erase(id)
	else:
		var first: int = colors.keys()[0]
		_sample[id] = [first, colors[first]]


# The color of the innermost colored region we are inside, or null.
static func _innermost(stack: Array):
	for k in range(stack.size() - 1, -1, -1):
		if stack[k] != null:
			return stack[k]
	return null
