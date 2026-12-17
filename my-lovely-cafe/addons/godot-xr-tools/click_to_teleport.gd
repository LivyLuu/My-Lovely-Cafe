extends StaticBody3D

signal pointer_event(event)   # XR Tools looks for exactly this name

@onready var teleport_area: XRToolsTeleportArea = $"../TeleportArea"
@onready var glow: ShaderMaterial = $"../MeshInstance3D".get_surface_override_material(0)
var fade: Tween


func _ready() -> void:
	pointer_event.connect(_on_pointer_event)
	glow.set_shader_parameter("calm", 1.0)   # start as the calm circle


func _on_pointer_event(event: XRToolsPointerEvent) -> void:
	match event.event_type:
		XRToolsPointerEvent.Type.ENTERED:
			_fade_calm(0.0)   # pointing at it: the burst
		XRToolsPointerEvent.Type.EXITED:
			_fade_calm(1.0)   # looked away: back to the calm circle
		XRToolsPointerEvent.Type.PRESSED:
			print("Teleporter received a click!")
			teleport_area.player_body_imported.teleport(teleport_area.target.global_transform)


func _fade_calm(to: float) -> void:
	if fade:
		fade.kill()   # stop the last fade, so two never pull against each other
	fade = create_tween()
	fade.tween_property(glow, "shader_parameter/calm", to, 0.3)
