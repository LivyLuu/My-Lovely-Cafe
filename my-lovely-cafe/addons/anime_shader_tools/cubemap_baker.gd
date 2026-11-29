@tool
class_name CubemapBaker
extends Marker3D
## Takes a 360 degree snapshot of the scene from this spot and saves it as a Cubemap, for the anime
## shader's "Use Cubemap" reflections.
##
## Put this where the shiny object is, press Bake Cubemap, then drag the saved file into the material's
## Reflection Cubemap slot. Bake again after changing the room; materials already using the file update.
## Bake in a scene that has the room's lights in it, or the snapshot will be dark. Bake with the editor on
## the Forward+ or Mobile renderer (Compatibility can't save it). Does nothing in game.

@export_tool_button("Bake Cubemap", "Reload") var bake_button: Callable = bake
## Pixels along each side of each of the 6 faces. 128 is plenty for toon reflections; each step up uses 4x
## the memory.
@export_enum("64:64", "128:128", "256:256", "512:512") var face_size: int = 128
## Where to save. Leave empty for res://ASSETS/Cubemaps/<scene name>_<this node's name>.res
@export_file("*.res") var save_path: String = ""
## Objects to leave out of the snapshot, such as the shiny object itself.
@export var hide_while_baking: Array[NodePath] = []

signal baked(path: String)

# For each face (+X, -X, +Y, -Y, +Z, -Z): where the camera looks, and which way is up for it.
const FACES := [
	[Vector3.RIGHT, Vector3.UP], [Vector3.LEFT, Vector3.UP],
	[Vector3.UP, Vector3.FORWARD], [Vector3.DOWN, Vector3.BACK],
	[Vector3.BACK, Vector3.UP], [Vector3.FORWARD, Vector3.UP],
]

var _baking := false


func bake() -> void:
	if _baking or not is_inside_tree():
		return
	# Godot's Compatibility renderer can show a cubemap but can't save one: the file comes out black.
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		push_error("CubemapBaker: switch the editor's renderer (top right) to Forward+ or Mobile to bake. "
				+ "The saved cubemap works on Quest as normal.")
		return
	_baking = true
	var path := save_path if not save_path.is_empty() else _default_path()

	var hidden: Array[Node3D] = []
	for node_path in hide_while_baking:
		var node := get_node_or_null(node_path) as Node3D
		if node != null and node.visible:
			node.visible = false
			hidden.append(node)

	var viewport := SubViewport.new()
	viewport.size = Vector2i(face_size, face_size)
	viewport.world_3d = get_world_3d()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var camera := Camera3D.new()
	camera.fov = 90.0
	camera.near = 0.05
	camera.cull_mask = 0xFFFFF # layers 1-20, which leaves out the editor's grid and gizmos
	var world_environment := get_world_3d().environment
	if world_environment == null:
		world_environment = get_world_3d().fallback_environment
	if world_environment != null:
		# The game applies tonemapping and glow to the final picture, so don't bake them in here too.
		var plain := world_environment.duplicate() as Environment
		plain.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		plain.glow_enabled = false
		camera.environment = plain
	viewport.add_child(camera)
	add_child(viewport, false, Node.INTERNAL_MODE_BACK)
	camera.make_current()

	var images: Array[Image] = []
	for face in FACES:
		camera.global_transform = Transform3D(Basis.looking_at(face[0], face[1]), global_position)
		for i in 2:
			await get_tree().process_frame
			RenderingServer.force_draw()
		var image := viewport.get_texture().get_image()
		if image == null or image.is_empty():
			break
		image.flip_x() # cubemap faces are stored mirrored compared with a camera picture
		image.convert(Image.FORMAT_RGB8)
		image.generate_mipmaps() # used by the material's Cubemap Blur
		images.append(image)

	viewport.queue_free()
	for node in hidden:
		node.visible = true
	_baking = false
	if images.size() != 6:
		push_error("CubemapBaker: couldn't capture the scene.")
		return

	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	# Reuse the already loaded file if there is one, so materials using it update straight away.
	var cubemap: Cubemap = load(path) as Cubemap if ResourceLoader.exists(path) else null
	if cubemap == null:
		cubemap = Cubemap.new()
	var error := cubemap.create_from_images(images)
	if error == OK:
		error = ResourceSaver.save(cubemap, path)
	if error != OK:
		push_error("CubemapBaker: couldn't save %s (%s)" % [path, error_string(error)])
		return
	cubemap.take_over_path(path)
	cubemap.emit_changed()
	if Engine.is_editor_hint():
		var editor = Engine.get_singleton("EditorInterface")
		editor.get_resource_filesystem().update_file(path)
	print("CubemapBaker: saved ", path, " (drag it into a material's Reflection Cubemap slot)")
	baked.emit(path)


func _default_path() -> String:
	var scene_root: Node = owner if owner != null else self
	var scene_name := scene_root.scene_file_path.get_file().get_basename()
	if scene_name.is_empty():
		scene_name = String(scene_root.name)
	return "res://ASSETS/Cubemaps/%s_%s.res" % [scene_name.validate_filename(), String(name).validate_filename()]
