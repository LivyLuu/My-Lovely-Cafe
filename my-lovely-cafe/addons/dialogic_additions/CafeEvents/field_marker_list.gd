@tool
extends "field_node_list.gd"
## Move To Mark's list of markers: the drag-in list, plus an animation dropdown on every marker.
## A marker's dropdown is the animation for the way TO that marker. Empty = the event's normal
## Walk animation.
##
## It fills in two lists on the event that go together, in the same order: "markers" (this
## field's own property) and "marker_animations".
## Editor only: Dialogic shows this field in its timeline editor. The game never loads it.

const DROPDOWN := preload("res://addons/dialogic/Editor/Events/Fields/field_options_dynamic.tscn")


func _ready() -> void:
	super() # the list's own setup, and drag and drop
	# Boxes get made in a few places (loading, the + button, a drop), so catch them all here.
	child_entered_tree.connect(_add_dropdown)


# Gives a new box its dropdown, between the marker's name and the trash can.
func _add_dropdown(box: Node) -> void:
	if box == %Add or box.has_meta(&"dropdown"):
		return
	var dropdown := DROPDOWN.instantiate()
	dropdown._load_display_info({"placeholder": "(walk animation)", "mode": 3,
			"tooltip_text": "The animation on the way to this marker.\nEmpty = the Walk animation below.",
			"suggestions_func": func(filter: String) -> Dictionary:
				return Helpers.animation_suggestions(filter, event_resource.character)})
	box.set_meta(&"dropdown", dropdown)
	box.set_meta(&"animation", "")
	var row := box.get_node("Value")
	row.add_child(dropdown)
	row.move_child(dropdown, 1)
	dropdown.value_changed.connect(func(_property: String, animation: String) -> void:
		if animation == box.get_meta(&"animation"):
			return # clicked away without changing it: Dialogic's dropdown says "changed" then too
		box.set_meta(&"animation", animation)
		recalculate_values())


# The boxes, without the + button and the ones that were just deleted.
func _boxes() -> Array[Node]:
	return get_children().filter(func(child: Node) -> bool: return child != %Add and not child.is_queued_for_deletion())


# Dialogic loads the event into the list: the markers, then each one's animation.
func _set_value(value: Variant) -> void:
	super(value)
	var animations: Array = event_resource.marker_animations
	var boxes := _boxes()
	for i in mini(boxes.size(), animations.size()):
		boxes[i].set_meta(&"animation", animations[i])
		boxes[i].get_meta(&"dropdown").set_value(animations[i])


# Something in the list changed (a name, an animation, a box added or deleted): save both lists.
func recalculate_values() -> void:
	var animations := _boxes().map(func(box: Node) -> String: return box.get_meta(&"animation"))
	if animations.all(func(animation: String) -> bool: return animation.is_empty()):
		animations = [] # none picked: nothing extra to write in the timeline
	value_changed.emit("marker_animations", animations)
	super() # the markers
