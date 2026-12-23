extends Node3D
## The little "awaiting player response . . ." bar under the dialogue box, shown while the player
## picks an answer on their hand. The dots type themselves in one by one, over and over.
##
## To move or restyle it: open dialogue_awaiting_response.tscn.

@export var message := "awaiting player response"
## How many dots there are, and how long each one takes to appear.
@export var dots := 3
@export var seconds_per_dot := 0.4

@onready var label: Label3D = $Label

var _seconds := 0.0


func _ready() -> void:
	# Center it as if all the dots were there. The label is left-aligned, so the words stay put
	# while the dots come and go.
	var font := label.font if label.font else ThemeDB.fallback_font
	var full_text := message + " .".repeat(dots)
	var width := font.get_string_size(full_text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x
	label.position.x = -width * label.pixel_size * label.scale.x / 2.0
	label.text = message


func _process(delta: float) -> void:
	_seconds += delta
	var dots_showing := int(_seconds / seconds_per_dot) % (dots + 1) # 0, 1, 2, 3, 0, 1, ...
	label.text = message + " .".repeat(dots_showing)
