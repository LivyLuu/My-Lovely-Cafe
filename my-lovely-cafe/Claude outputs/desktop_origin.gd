class_name DesktopOrigin
extends XROrigin3D
## Mouse-look fallback so the cafe can be playtested without a headset.
## Does nothing when the viewport is rendering to a real VR headset.

@export var mouse_sensitivity := 0.003
@export var max_pitch_degrees := 85.0

@onready var camera: XRCamera3D = $XRCamera3D

var desktop_mode := false
var look_enabled := false


func _ready() -> void:
	set_process_unhandled_input(false)
	# Wait one beat so !start.gd has already tried OpenXR and set use_xr.
	_check_for_headset.call_deferred()


func _check_for_headset() -> void:
	if get_viewport().use_xr:
		return # Real VR - leave everything alone.
	desktop_mode = true
	set_process_unhandled_input(true)
	_set_look(true)
	print("Desktop mode: mouse look on (Esc frees the mouse, click to grab it again)")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and look_enabled:
		rotate_y(-event.relative.x * mouse_sensitivity)  # turn the whole body
		var limit := deg_to_rad(max_pitch_degrees)
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * mouse_sensitivity, -limit, limit)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_set_look(false)
	elif event is InputEventMouseButton and event.pressed and not look_enabled:
		_set_look(true)


func _set_look(on: bool) -> void:
	look_enabled = on
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE
