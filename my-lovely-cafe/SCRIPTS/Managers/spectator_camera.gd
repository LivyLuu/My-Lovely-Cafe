extends Node
## A second window on the PC monitor with a smooth spectator camera while someone plays in VR
## (Link / Air Link / SteamVR), so people watching get a steady view. The headset view is untouched.
## It does nothing on Quest standalone (no monitor) or in desktop mode (that has its own camera).
##
## To turn it off: Project Settings > Globals > Autoload, remove SpectatorCamera.

## SMOOTH_FIRST_PERSON: right in the player's eyes.
## OVER_THE_SHOULDER: well behind and above, looking at the player.
## BEHIND_THE_HEAD: in between, first person pulled back a little (see pull_back / raise below).
enum Mode { SMOOTH_FIRST_PERSON, OVER_THE_SHOULDER, BEHIND_THE_HEAD }

## This is an autoload, so there's no Inspector for these while editing: change the numbers here.
## To try values live: run the game, Scene dock > Remote > root > SpectatorCamera, edit in the Inspector.
@export var mode := Mode.BEHIND_THE_HEAD
## How fast the camera catches up with the head. Lower = smoother and floatier.
@export var smoothing := 4.0
@export var window_size := Vector2i(1280, 720)
## Draws the spectator view at this fraction of the window size. Lower = cheaper on the GPU.
@export_range(0.25, 1.0, 0.05) var render_scale := 0.75
## Testing aid: show the window even when no headset is running.
@export var show_without_xr := false

@export_group("Behind The Head")
## How far behind the eyes the camera sits. 0 = first person, Over The Shoulder is about 1.1.
@export_range(0.0, 1.5, 0.05) var pull_back := 0.5
## How far above the eyes the camera sits, so it peeks over the player's head.
@export_range(0.0, 0.5, 0.01) var raise := 0.12

var _window: Window
var _cam: Camera3D
var _closed := false # someone closed the window: leave it closed


func _ready() -> void:
	if OS.has_feature("android"):
		set_process(false) # Quest standalone has no monitor


func _process(delta: float) -> void:
	var root := get_tree().root
	var head := root.get_camera_3d() # the XRCamera3D while in VR
	if not (root.use_xr or show_without_xr) or head == null or _closed:
		if _window != null and _window.visible:
			_window.hide()
		return
	if _window == null:
		_make_window(head)
	elif not _window.visible:
		_window.show()
	# frame-rate independent smoothing: hides the head jitter that makes a raw VR mirror hard to watch
	var t := 1.0 - exp(-smoothing * delta)
	_cam.global_transform = _cam.global_transform.interpolate_with(_target_for(head), t)


func _target_for(head: Camera3D) -> Transform3D:
	var h := head.global_transform
	if mode == Mode.SMOOTH_FIRST_PERSON:
		return h
	if mode == Mode.BEHIND_THE_HEAD:
		# looks where the player looks, just from a little behind and above their eyes
		var forward := -h.basis.z
		var pos := h.origin - forward * pull_back + Vector3.UP * raise
		if absf(forward.y) > 0.98:
			return Transform3D(h.basis, pos) # looking straight up or down: there's no "level" to keep
		# looking_at keeps the camera level (no head tilt/roll), which is easier to watch
		return Transform3D(Basis.looking_at(forward), pos)
	var back := h.basis.z # a camera looks down -Z, so +Z is behind the head
	back.y = 0.0
	back = back.normalized() if back.length_squared() > 0.0001 else Vector3.BACK
	var pos := h.origin + back * 1.1 + Vector3.UP * 0.35
	return Transform3D(Basis.looking_at(h.origin - pos), pos)


func _make_window(head: Camera3D) -> void:
	_window = Window.new()
	_window.title = "%s - Spectator" % ProjectSettings.get_setting("application/config/name")
	_window.size = window_size
	_window.scaling_3d_scale = render_scale
	_window.close_requested.connect(_on_close_requested)
	_cam = Camera3D.new()
	_cam.fov = 70.0
	_window.add_child(_cam)
	# a real OS window instead of one drawn inside the game window
	get_tree().root.gui_embed_subwindows = false
	add_child(_window) # shares the game's 3D world, so it shows whatever scene is loaded
	_cam.current = true
	_cam.global_transform = _target_for(head)


func _on_close_requested() -> void:
	_closed = true
	_window.hide()
