extends XRToolsPickable
@export var freeze_on_startup := false

func _ready() -> void:
	super()
	if freeze_on_startup:
		freeze = true
