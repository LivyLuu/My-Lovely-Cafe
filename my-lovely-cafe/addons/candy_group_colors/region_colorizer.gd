@tool
extends Node
## Colors #region blocks in the script editor. Put a color comment on the #endregion line
## (or on the #region line):
##     #region Lighting
##     ...
##     #endregion # color: #cead31
## The #region / #endregion lines get the color (background and text), every line inside a faded
## background. Code inside keeps Godot's normal syntax colors.

const HEADER_ALPHA := 0.35
const CONTENT_ALPHA := 0.08
const TEXT_LIGHTEN := 0.25 # region line text is a bit lighter than the color, so it reads on the tint

static var _color_re := RegEx.create_from_string(r"""#\s*colou?r\s*[:=]?\s*(.+)$""")


# Sits in front of Godot's own GDScript highlighter: region lines get our text color, every other
# line is passed straight through, so normal code coloring is untouched.
class RegionHighlighter extends EditorSyntaxHighlighter:
	var inner: SyntaxHighlighter
	var line_colors := {} # line -> Color for that line's text

	func _get_name() -> String:
		return "Candy Regions"

	func _get_line_syntax_highlighting(line: int) -> Dictionary:
		if line_colors.has(line):
			return {0: {"color": line_colors[line]}}
		return inner.get_line_syntax_highlighting(line) if inner else {}

	func _update_cache() -> void:
		if inner:
			inner.update_cache() # e.g. the editor theme changed: let Godot's highlighter reload its colors

	# Forget every cached line, ours and Godot's, so the next draw asks again.
	# (Not done by overriding _clear_highlighting_cache: that replaces Godot's own clearing.)
	func refresh() -> void:
		if inner:
			inner.clear_highlighting_cache()
		clear_highlighting_cache()


var _hooked := {} # CodeEdit id -> true, once its text_changed is connected
var _painted := {} # CodeEdit id -> lines we colored last time
var _pending := {} # CodeEdit id -> true while a repaint is queued
var _sample := {} # CodeEdit id -> [line, Color]: one painted line, to notice when Godot wipes them
var _wrappers := {} # CodeEdit id -> RegionHighlighter
var _folds := {} # CodeEdit id -> the folded lines last time we looked
var _current: CodeEdit # the script editor currently on screen


func _ready() -> void:
	EditorInterface.get_script_editor().editor_script_changed.connect(_on_script_changed)
	_on_script_changed(null)


# When this file is updated while the editor runs, Godot swaps the new code into the running node
# (hot reload): _ready() doesn't run again, and variables the older copy didn't have can come back
# empty (null) instead of {}. This puts them back so nothing errors.
func _ensure_state() -> void:
	if typeof(_hooked) != TYPE_DICTIONARY: _hooked = {}
	if typeof(_painted) != TYPE_DICTIONARY: _painted = {}
	if typeof(_pending) != TYPE_DICTIONARY: _pending = {}
	if typeof(_sample) != TYPE_DICTIONARY: _sample = {}
	if typeof(_wrappers) != TYPE_DICTIONARY: _wrappers = {}
	if typeof(_folds) != TYPE_DICTIONARY: _folds = {}


# Once per frame, cheaply:
#  - hook up the script on screen if this copy of the code hasn't yet (covers hot reloads too)
#  - put our highlighter back if Godot swapped it out
#  - repaint if Godot cleared the line backgrounds (it does when it re-checks a script for errors,
#    shortly after it opens and after you stop typing)
#  - repaint when a region is folded or unfolded (Godot paints its own color on a folded line)
func _process(_delta: float) -> void:
	_ensure_state()
	var editor := EditorInterface.get_script_editor().get_current_editor()
	var on_screen := editor.get_base_editor() as CodeEdit if editor else null
	if on_screen == null:
		return
	if on_screen != _current or not _hooked.has(on_screen.get_instance_id()):
		_hook_current()
		return
	var id := _current.get_instance_id()
	if _wrappers.has(id) and _current.syntax_highlighter != _wrappers[id]:
		_wrap(_current) # Godot replaced the highlighter: wrap the new one
		_queue_paint(_current)
		return
	var folds := _current.get_folded_lines()
	if folds != _folds.get(id):
		_folds[id] = folds
		_queue_paint(_current)
		return
	var s = _sample.get(id)
	if s != null and s[0] < _current.get_line_count() \
			and not _current.get_line_background_color(s[0]).is_equal_approx(s[1]):
		_queue_paint(_current)


func _exit_tree() -> void:
	_ensure_state()
	# leave the editor exactly as it was: plain backgrounds, Godot's own highlighter back in place
	for id in _painted:
		var ce := instance_from_id(id) as CodeEdit
		if is_instance_valid(ce):
			# Clear every line that carries one of OUR tints (checked by strength, so lines that
			# moved since the last paint are caught too, and Godot's own marked lines are left alone).
			for line in ce.get_line_count():
				if _is_ours(ce.get_line_background_color(line)):
					# a folded region line goes back to Godot's own folded color, anything else to plain
					var folded_region := ce.is_line_folded(line) and ce.is_line_code_region_start(line)
					ce.set_line_background_color(line,
							ce.get_theme_color("folded_code_region_color") if folded_region else Color(0, 0, 0, 0))
	for id in _wrappers:
		var ce := instance_from_id(id) as CodeEdit
		var w: RegionHighlighter = _wrappers[id]
		if is_instance_valid(ce) and ce.syntax_highlighter == w and w.inner:
			ce.syntax_highlighter = w.inner
	_painted.clear()
	_wrappers.clear()


func _on_script_changed(_script: Script) -> void:
	# The signal fires before the editor has switched over and filled in the text, so wait a frame.
	_hook_current.call_deferred()


func _hook_current() -> void:
	_ensure_state()
	var editor := EditorInterface.get_script_editor().get_current_editor()
	var ce := editor.get_base_editor() as CodeEdit if editor else null
	if ce == null:
		return
	_current = ce
	var id := ce.get_instance_id()
	if not _hooked.has(id):
		_hooked[id] = true
		ce.text_changed.connect(_on_text_changed.bind(ce)) # repaint while you type
	_wrap(ce)
	_queue_paint(ce)


func _wrap(ce: CodeEdit) -> void:
	var current := ce.syntax_highlighter
	if current == null or current is RegionHighlighter:
		return
	var w := RegionHighlighter.new()
	w.inner = current
	_wrappers[ce.get_instance_id()] = w
	ce.syntax_highlighter = w


func _on_text_changed(ce: CodeEdit) -> void:
	_ensure_state()
	# Lines may have moved, so Godot's own highlighter must recolor them (only visible lines are redone).
	var w = _wrappers.get(ce.get_instance_id())
	if w and ce.syntax_highlighter == w:
		w.refresh()
	_queue_paint(ce)


# Typing fires text_changed on every key, so all changes in one frame become one repaint.
func _queue_paint(ce: CodeEdit) -> void:
	_ensure_state()
	var id := ce.get_instance_id()
	if _pending.has(id):
		return
	_pending[id] = true
	_paint.call_deferred(ce)


func _paint(ce: CodeEdit) -> void:
	_ensure_state()
	if not is_instance_valid(ce):
		return
	var id := ce.get_instance_id()
	_pending.erase(id)
	var regions := _find_regions(ce)
	var backgrounds := {} # line -> Color
	var texts := {} # line -> Color
	# outer regions first, so a region inside another one paints over it
	for r in regions:
		var c: Color = r.color
		for line in range(r.start + 1, r.end):
			backgrounds[line] = Color(c, CONTENT_ALPHA)
		for line in [r.start, r.end]:
			backgrounds[line] = Color(c, HEADER_ALPHA)
			texts[line] = c.lightened(TEXT_LIGHTEN)
	# clear lines we colored last time that aren't colored now (e.g. a region was deleted)
	for line in _painted.get(id, PackedInt32Array()):
		if not backgrounds.has(line) and line < ce.get_line_count() \
				and _is_ours(ce.get_line_background_color(line)):
			ce.set_line_background_color(line, Color(0, 0, 0, 0))
	var painted := PackedInt32Array()
	var godot_fold := ce.get_theme_color("folded_code_region_color")
	for line in backgrounds:
		var existing := ce.get_line_background_color(line)
		if existing.a > 0.0 and not _is_ours(existing) and not existing.is_equal_approx(godot_fold):
			continue # Godot marked this line itself (an error or warning): its mark wins
		# (Godot's plain "folded region" color is replaced, so a folded region keeps its own color)
		ce.set_line_background_color(line, backgrounds[line])
		painted.append(line)
	_painted[id] = painted
	if painted.is_empty():
		_sample.erase(id)
	else:
		_sample[id] = [painted[0], backgrounds[painted[0]]]
	var w = _wrappers.get(id)
	if w and w.line_colors != texts:
		w.line_colors = texts
		w.refresh()
		# The editor keeps its own copy of each line's colors and only refreshes it when lines are
		# edited or the highlighter is set, so set ours again to make it redraw with the new colors.
		if ce.syntax_highlighter == w:
			ce.syntax_highlighter = null
			ce.syntax_highlighter = w


# Every colored region as {start, end, color}, outer ones before the ones inside them.
# The color comment can be on the #endregion line or the #region line (#endregion wins).
static func _find_regions(ce: CodeEdit) -> Array:
	var found := []
	var open := [] # stack of [start line, color from the #region line or null]
	var count := ce.get_line_count()
	for i in count:
		var text := ce.get_line(i).strip_edges(true, false)
		if text.begins_with("#region"):
			open.push_back([i, _color_in(text, 7)])
		elif text.begins_with("#endregion") and not open.is_empty():
			var top: Array = open.pop_back()
			var c = _color_in(text, 10)
			if c == null:
				c = top[1]
			if c != null:
				found.append({"start": top[0], "end": i, "color": c})
	for top in open: # a #region that is never closed runs to the end of the file
		if top[1] != null:
			found.append({"start": top[0], "end": count - 1, "color": top[1]})
	found.sort_custom(func(a, b): return a.start < b.start)
	return found


# Our tints are recognised by their strength; Godot's own line marks use other strengths.
static func _is_ours(c: Color) -> bool:
	return absf(c.a - HEADER_ALPHA) < 0.01 or absf(c.a - CONTENT_ALPHA) < 0.01


static func _color_in(text: String, from: int):
	var m := _color_re.search(text, from)
	if m == null:
		return null
	var c := Color.from_string(m.get_string(1).strip_edges(), Color(0, 0, 0, 0))
	return c if c.a > 0.0 else null
