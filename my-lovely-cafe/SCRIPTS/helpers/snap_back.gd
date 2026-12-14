@tool
extends XRToolsPickable
class_name SnapBackPickable
## A pickable that goes back to where it started when you let go of it.

@export var snap_back_on_release: bool = false
var _home: Transform3D   # where it sits, relative to its parent (so it follows the jar)

func _ready() -> void:
	super()              # run XR Tools' own setup first (grab points etc.)
	_home = transform
	dropped.connect(_on_dropped)

func _on_dropped(_pickable) -> void:
	if not snap_back_on_release:
		return
	linear_velocity = Vector3.ZERO    # forget the throw
	angular_velocity = Vector3.ZERO
	transform = _home                 # back on the jar
