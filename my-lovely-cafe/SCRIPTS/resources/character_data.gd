extends Resource
class_name CharacterData

@export var unlocked: bool = false
@export var id_name: StringName      # e.g. &"talula" — the lookup key
@export var display_name: String
@export var portrait: Texture2D
@export var voice: AudioStreamMP3
enum PersonalityType { CUTE, GRUMPY, SHY }

@export var personality: PersonalityType = PersonalityType.CUTE
