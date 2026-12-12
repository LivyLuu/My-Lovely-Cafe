@tool
class_name GrassPatch
extends Node3D
## Grows swaying grass (grass_quest.gdshader).
##
## Two ways to use it:
##   ON A MESH  Drag this script straight onto a MeshInstance3D (your ground). Grass grows over the parts
##              of it that face up. Only the grass near the viewer exists (View Distance), so a huge park
##              costs the same as a small lawn. In the editor you see it around where you're looking.
##   ON A NODE  Add a GrassPatch node and set Size for a rectangle of grass.
##
## Change length, colours and wind on Material (Shader Parameters). The blades are real geometry drawn
## with MultiMesh, one draw call per chunk, and chunks outside your view are skipped. Nothing generated
## here is saved into your scene; it is rebuilt when the scene loads.

const GRASS_SHADER := preload("grass_quest.gdshader")
## Longest Grass Length the shader allows; used so blades are never culled while still on screen.
const MAX_LENGTH := 1.5
const MAX_TUFTS := 30000
## While you move, at most this many new chunks of grass are built per frame (avoids hitches).
const CHUNKS_PER_FRAME := 2

@export_tool_button("Rebuild Grass", "Reload") var rebuild_button: Callable = rebuild

## The look: Grass Length, colours and wind. Made for you if left empty. Patches can share one material.
@export var material: ShaderMaterial:
	set(value):
		material = value
		_queue_rebuild()

@export_group("Area")
## Size of the rectangle in metres, centred on this node. Not used when growing on a mesh.
@export var size: Vector2 = Vector2(4.0, 4.0):
	set(value):
		size = value.max(Vector2(0.1, 0.1))
		_queue_rebuild()
## Only for a separate GrassPatch node: grow on this MeshInstance3D instead of the rectangle. Not needed
## when the script is on the mesh itself. Press Rebuild Grass after changing the mesh.
@export_node_path("MeshInstance3D") var ground_mesh: NodePath:
	set(value):
		ground_mesh = value
		_queue_rebuild()

@export_group("Blades")
## Clumps per square metre. This, Blades Per Tuft and View Distance are what cost performance.
@export_range(1.0, 80.0, 1.0) var tufts_per_square_meter: float = 28.0:
	set(value):
		tufts_per_square_meter = value
		_queue_rebuild()
@export_range(1, 8, 1) var blades_per_tuft: int = 5:
	set(value):
		blades_per_tuft = value
		_queue_rebuild()
## How wide each clump is at the root, in metres.
@export_range(0.0, 0.2, 0.005) var tuft_spread: float = 0.1:
	set(value):
		tuft_spread = value
		_queue_rebuild()
## Some clumps taller, some shorter. 0.3 = up to 30% either way.
@export_range(0.0, 0.7, 0.01) var length_variation: float = 0.3:
	set(value):
		length_variation = value
		_queue_rebuild()
@export var random_seed: int = 1:
	set(value):
		random_seed = value
		_queue_rebuild()

@export_group("Quest Performance")
## Grass is grouped into squares this big (metres); a square out of view costs nothing.
@export_range(1.0, 16.0, 0.5) var chunk_size: float = 4.0:
	set(value):
		chunk_size = value
		_queue_rebuild()
## Grass shrinks away toward this distance (metres) from the viewer and isn't drawn past it.
## 0 = everything, everywhere (only sensible for small areas).
@export_range(0.0, 80.0, 1.0) var view_distance: float = 12.0:
	set(value):
		view_distance = value
		_queue_rebuild()

## Filled in while running, for reference: clumps and triangles that currently exist.
var tuft_count := 0
var triangle_count := 0

var _pending := false
var _tuft: ArrayMesh
# Growing on a mesh:
var _cells := {}              # chunk square -> the upward triangles over it (relative to _anchor)
var _live := {}               # chunk square -> its MultiMeshInstance3D (null if nothing grows there)
var _anchor := Vector3.ZERO
var _built_ground := Transform3D()
var _built_self := Transform3D()
var _streaming := false
var _filled := false


func _ready() -> void:
	rebuild()


func _process(_delta: float) -> void:
	if not _streaming:
		return
	var ground := _ground()
	if ground == null or ground.global_transform != _built_ground or global_transform != _built_self:
		rebuild() # the ground or this node was moved
		return
	_stream()


func _queue_rebuild() -> void:
	if _pending or not is_node_ready():
		return
	_pending = true
	rebuild.call_deferred()


# The mesh to grow on: Ground Mesh if set, otherwise this node itself if the script is on a mesh.
func _ground() -> MeshInstance3D:
	if not ground_mesh.is_empty():
		return get_node_or_null(ground_mesh) as MeshInstance3D
	var me: Node = self
	return me as MeshInstance3D


func rebuild() -> void:
	_pending = false
	if not is_inside_tree():
		return
	for child in get_children(true):
		if child.has_meta("grass_chunk"):
			remove_child(child)
			child.queue_free()
	_cells.clear()
	_live.clear()
	_streaming = false
	_filled = false
	tuft_count = 0
	triangle_count = 0
	set_process(false)
	if material == null:
		_pending = true # stops the setter from queueing a second rebuild
		var fresh := ShaderMaterial.new()
		fresh.shader = GRASS_SHADER
		material = fresh
		_pending = false

	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	_tuft = _tuft_mesh(rng)

	var ground := _ground()
	if ground == null:
		if not ground_mesh.is_empty():
			push_warning("GrassPatch '%s': Ground Mesh is not a MeshInstance3D." % name)
			return
		_build_rectangle(rng)
		return

	_collect_ground(ground)
	if _cells.is_empty():
		push_warning("GrassPatch '%s': the ground mesh has no upward-facing surface to grow on." % name)
		return
	if view_distance <= 0.0:
		for key in _cells:
			if tuft_count >= MAX_TUFTS:
				push_warning("GrassPatch '%s': stopped at %d clumps. Set a View Distance for an area this big." % [name, tuft_count])
				break
			_build_cell(key)
		return
	_streaming = true
	set_process(true)
	_stream()


func _build_rectangle(rng: RandomNumberGenerator) -> void:
	var points := _rectangle_points(rng)
	if points.size() > MAX_TUFTS:
		push_warning("GrassPatch '%s': %d clumps is too many, keeping %d. Lower the density or Size." % [name, points.size(), MAX_TUFTS])
		var kept := PackedVector3Array()
		var step := float(points.size()) / MAX_TUFTS
		for i in MAX_TUFTS:
			kept.append(points[int(i * step)])
		points = kept
	var chunks := {}
	for point in points:
		var key := Vector2i(floori(point.x / chunk_size), floori(point.z / chunk_size))
		var list: PackedVector3Array = chunks.get(key, PackedVector3Array())
		list.append(point)
		chunks[key] = list
	for key in chunks:
		var chunk := _make_chunk(chunks[key], rng)
		chunk.position = chunk.get_meta("centre")
		add_child(chunk, false, Node.INTERNAL_MODE_BACK)


# Remembers, for every chunk-sized square, which upward-facing triangles of the mesh lie over it.
# Everything is measured in world metres, so a scaled or rotated mesh still gets normal upright grass.
func _collect_ground(ground: MeshInstance3D) -> void:
	_built_ground = ground.global_transform
	_built_self = global_transform
	_anchor = ground.global_position
	if ground.mesh == null:
		return
	for surface in ground.mesh.get_surface_count():
		var arrays := ground.mesh.surface_get_arrays(surface)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices = arrays[Mesh.ARRAY_INDEX]
		var indexed: bool = indices != null and indices.size() > 0
		var count: int = indices.size() if indexed else verts.size()
		for i in range(0, count - 2, 3):
			var a := _built_ground * verts[indices[i] if indexed else i] - _anchor
			var b := _built_ground * verts[indices[i + 1] if indexed else i + 1] - _anchor
			var c := _built_ground * verts[indices[i + 2] if indexed else i + 2] - _anchor
			var cross := (c - a).cross(b - a) # Godot's front faces wind clockwise
			var twice_area := cross.length()
			if twice_area <= 0.000001 or cross.y / twice_area < 0.7:
				continue # too steep, or facing down
			var triangle := PackedVector3Array([a, b, c])
			var low_x := floori(minf(a.x, minf(b.x, c.x)) / chunk_size)
			var high_x := floori(maxf(a.x, maxf(b.x, c.x)) / chunk_size)
			var low_z := floori(minf(a.z, minf(b.z, c.z)) / chunk_size)
			var high_z := floori(maxf(a.z, maxf(b.z, c.z)) / chunk_size)
			for x in range(low_x, high_x + 1):
				for z in range(low_z, high_z + 1):
					var key := Vector2i(x, z)
					if not _cells.has(key):
						_cells[key] = []
					_cells[key].append(triangle)


# Evenly spread clumps over one square, keeping those that land on the mesh. Always the same for the
# same square, so grass you walk back to hasn't moved.
func _build_cell(key: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([random_seed, key.x, key.y])
	var per_side := maxi(roundi(chunk_size * sqrt(tufts_per_square_meter)), 1)
	var step := chunk_size / per_side
	var triangles: Array = _cells[key]
	var points := PackedVector3Array()
	for row in per_side:
		for column in per_side:
			var x := key.x * chunk_size + (column + rng.randf()) * step
			var z := key.y * chunk_size + (row + rng.randf()) * step
			var height := -INF
			for t: PackedVector3Array in triangles:
				var a := t[0]
				var b := t[1]
				var c := t[2]
				var denominator := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
				if absf(denominator) < 0.000001:
					continue
				var u := ((b.z - c.z) * (x - c.x) + (c.x - b.x) * (z - c.z)) / denominator
				var v := ((c.z - a.z) * (x - c.x) + (a.x - c.x) * (z - c.z)) / denominator
				if u >= -0.00001 and v >= -0.00001 and u + v <= 1.00001:
					height = maxf(height, u * a.y + v * b.y + (1.0 - u - v) * c.y)
			if height > -INF:
				points.append(Vector3(x, height, z))
	if points.is_empty():
		_live[key] = null
		return
	var chunk := _make_chunk(points, rng)
	# Placed in world space, cancelling out any rotation or scale on this node.
	chunk.transform = global_transform.affine_inverse() * Transform3D(Basis.IDENTITY, _anchor + chunk.get_meta("centre"))
	add_child(chunk, false, Node.INTERNAL_MODE_BACK)
	_live[key] = chunk


# Where to grow around: the player's head in game; in the editor, the ground you are looking at.
func _viewer_position() -> Variant:
	if Engine.is_editor_hint():
		var editor = Engine.get_singleton("EditorInterface")
		var editor_camera: Camera3D = editor.get_editor_viewport_3d(0).get_camera_3d()
		if editor_camera == null:
			return null
		var forward := -editor_camera.global_basis.z
		var distance := view_distance * 0.5
		if forward.y < -0.05:
			distance = clampf((editor_camera.global_position.y - _anchor.y) / -forward.y, 0.0, view_distance * 4.0)
		return editor_camera.global_position + forward * distance
	var camera := get_viewport().get_camera_3d()
	return camera.global_position if camera != null else null


# Builds the squares that came into range and drops the ones left far behind.
func _stream() -> void:
	var viewer: Variant = _viewer_position()
	if viewer == null:
		return
	var here := Vector2(viewer.x - _anchor.x, viewer.z - _anchor.z)
	var radius := view_distance + chunk_size * 0.71
	var wanted: Array[Vector2i] = []
	for x in range(floori((here.x - radius) / chunk_size), floori((here.x + radius) / chunk_size) + 1):
		for z in range(floori((here.y - radius) / chunk_size), floori((here.y + radius) / chunk_size) + 1):
			var key := Vector2i(x, z)
			if _cells.has(key) and not _live.has(key) and _cell_distance(key, here) <= radius:
				wanted.append(key)
	var changed := false
	if not wanted.is_empty():
		wanted.sort_custom(func(p: Vector2i, q: Vector2i) -> bool: return _cell_distance(p, here) < _cell_distance(q, here))
		# The first time, fill everything at once; after that a little per frame.
		for i in (wanted.size() if not _filled else mini(wanted.size(), CHUNKS_PER_FRAME)):
			_build_cell(wanted[i])
		changed = true
	for key: Vector2i in _live.keys():
		if _cell_distance(key, here) > radius + chunk_size * 0.5: # margin, so stepping back and forth doesn't rebuild
			var chunk: Node = _live[key]
			if chunk != null:
				remove_child(chunk)
				chunk.queue_free()
			_live.erase(key)
			changed = true
	if changed:
		tuft_count = 0
		for chunk in _live.values():
			if chunk != null:
				tuft_count += chunk.multimesh.instance_count
		triangle_count = tuft_count * blades_per_tuft * 3
		if not _filled and tuft_count > 0:
			_filled = true
			if Engine.is_editor_hint():
				print("GrassPatch '%s': about %d clumps (%dk triangles) within view distance. Lower Tufts Per Square Meter or View Distance to make it cheaper." % [name, tuft_count, triangle_count / 1000])


func _cell_distance(key: Vector2i, here: Vector2) -> float:
	return ((Vector2(key) + Vector2(0.5, 0.5)) * chunk_size).distance_to(here)


# One MultiMesh holding the clumps at `points`, centred on them. The caller positions it using the
# "centre" it remembers.
func _make_chunk(points: PackedVector3Array, rng: RandomNumberGenerator) -> MultiMeshInstance3D:
	var bounds := AABB(points[0], Vector3.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	var centre := bounds.get_center()
	var in_game := not Engine.is_editor_hint()
	var fade := view_distance if in_game else 0.0 # never fade in the editor, so you can zoom out

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = _tuft
	multimesh.instance_count = points.size()
	for i in points.size():
		var turn := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.85, 1.15))
		multimesh.set_instance_transform(i, Transform3D(turn, points[i] - centre))
		multimesh.set_instance_custom_data(i, Color(rng.randf_range(-length_variation, length_variation), fade, 0.0, 0.0))
	var reach := MAX_LENGTH * (1.0 + length_variation) * 1.15
	multimesh.custom_aabb = AABB(bounds.position - centre, bounds.size).grow(reach)

	var chunk := MultiMeshInstance3D.new()
	chunk.set_meta("grass_chunk", true)
	chunk.set_meta("centre", centre)
	chunk.multimesh = multimesh
	chunk.material_override = material
	chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if in_game and view_distance > 0.0:
		# measured to the chunk's middle, so allow for its half width
		chunk.visibility_range_end = view_distance + Vector2(bounds.size.x, bounds.size.z).length() * 0.5
	if not _streaming: # (while streaming, _stream() keeps the count)
		tuft_count += points.size()
		triangle_count = tuft_count * blades_per_tuft * 3
	return chunk


# One clump: a few tapered, bendable blades (5 points and 3 triangles each). See the shader for how
# each vertex attribute is used.
func _tuft_mesh(rng: RandomNumberGenerator) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var sides := PackedVector2Array()
	var indices := PackedInt32Array()
	for blade in blades_per_tuft:
		var angle := TAU * blade / blades_per_tuft + rng.randf_range(-0.5, 0.5)
		var outward := Vector3(cos(angle), 0.0, sin(angle))
		var root := outward * tuft_spread * sqrt(rng.randf())
		var droop := outward.rotated(Vector3.UP, rng.randf_range(-0.6, 0.6))
		var side := droop.cross(Vector3.UP).rotated(Vector3.UP, rng.randf_range(-0.5, 0.5))
		var height := rng.randf_range(0.6, 1.0)
		var random := rng.randf()
		var first := verts.size()
		# (height along the blade, sideways position as a fraction of the width)
		for shape in [Vector2(0.0, -0.5), Vector2(0.0, 0.5), Vector2(0.55, -0.4), Vector2(0.55, 0.4), Vector2(1.0, 0.0)]:
			verts.append(Vector3(root.x, height, root.z))
			normals.append(droop)
			uvs.append(Vector2(random, shape.x))
			sides.append(Vector2(side.x, side.z) * shape.y)
		for i in [0, 1, 2, 2, 1, 3, 2, 3, 4]:
			indices.append(first + i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = sides
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# Evenly spread with a random nudge (a jittered grid), so there are no bald spots or pile-ups.
func _rectangle_points(rng: RandomNumberGenerator) -> PackedVector3Array:
	var columns := maxi(roundi(size.x * sqrt(tufts_per_square_meter)), 1)
	var rows := maxi(roundi(size.y * sqrt(tufts_per_square_meter)), 1)
	var cell := Vector2(size.x / columns, size.y / rows)
	var points := PackedVector3Array()
	for row in rows:
		for column in columns:
			points.append(Vector3((column + rng.randf()) * cell.x - size.x * 0.5, 0.0,
					(row + rng.randf()) * cell.y - size.y * 0.5))
	return points
