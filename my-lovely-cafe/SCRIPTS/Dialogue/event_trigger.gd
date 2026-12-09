@tool
extends DialogueEvent
class_name EventTrigger

@export var delayed_trigger: bool = false:
	set(value):
		delayed_trigger = value
		notify_property_list_changed()

@export var delay_time: float = 2.0
@export var trigger_object_name: String
@export_enum("reveal", "hide", "destroy", "lighting") var event_type : int


enum TriggeredEventType { REVEAL, HIDE, DESTROY, LIGHTING }
@export var triggered_event_type: TriggeredEventType = TriggeredEventType.REVEAL:
	set(value):
		triggered_event_type = value
		if Engine.is_editor_hint():
			return # still loading: the @onready lights don't exist yet
		match triggered_event_type:
			TriggeredEventType.REVEAL: _reveal_event()
			TriggeredEventType.HIDE: _hide_event()
			TriggeredEventType.DESTROY: _destroy_event()
			TriggeredEventType.LIGHTING: _lighting_event()
		triggered_event_type.emit(event_type_changed)
		
signal event_type_changed(new_type: TriggeredEventType)

#THING THAT SHOWS THE SETTING ON TOGGLE TRUE
func _validate_property(property: Dictionary) -> void:
	if property.name == "delay_time" and not delayed_trigger:
		property.usage &= ~PROPERTY_USAGE_EDITOR
		
func _reveal_event() -> void:
	pass

func _destroy_event() -> void:
	pass

func _lighting_event() -> void:
	pass

func _hide_event() -> void:
	pass
