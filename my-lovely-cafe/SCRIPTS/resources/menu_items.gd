class_name MenuItem extends Resource

@export_group("Appearance") #color: #6d97a7
@export var icon: Texture2D
@export var fill_color: Color = Color.WHITE     # the liquid, when a cup holds this
@export var surface_color: Color = Color.WHITE  # the top of the liquid

@export_group("Details") #color: #6d97a7
@export var name_in_code: StringName        # e.g. &"latte" — used for comparisons
@export var display_name: String
@export var price: int
@export var prep_time: float = 2.0
@export var fill: int = 100
