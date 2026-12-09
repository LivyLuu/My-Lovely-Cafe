@tool
@icon("res://addons/candy_bones/icons/candy_bone_collider.svg")
class_name CandyBoneCollider
extends Node3D
## A collision shape that [CandyBoneChain] nodes bounce off: sphere, capsule or plane.
##
## Put it anywhere in your scene (under an XRController3D, a hand model, a
## BoneAttachment3D, the player body...). It follows its parent like any Node3D.
## A chain reacts to it when this node's [member collision_layer] shares a bit
## with the chain's [member CandyBoneChain.collision_mask], the same idea as
## Godot's physics layers.
##
## This node does no physics work. It only reports where it is, and the chain
## hands that to Godot's built-in SpringBoneCollision3D nodes (which run in C++).
##
## Set [member bone_name] to make it follow one bone of a Skeleton3D (a fingertip, the
## head...), and use [member position_offset] / [member rotation_offset] to nudge the shape
## without moving any bone.
##
## Keep the scale of this node and its parents uniform (same value on x, y, z).

## The kinds of shape a collider can be.
enum Shape {
	SPHERE, ## A ball. Good for palms, fingertips and heads.
	CAPSULE, ## A pill. Good for fingers and arms. Its long axis is this node's local Y axis.
	PLANE, ## An endless flat wall. Its front faces this node's local +Y axis.
	BOX, ## A box. Good for tables, counters and shelves. With Inside on it is an exact cage.
}

# Godot's spring bones only know spheres, capsules and planes, so a Box is built out of those
# (still native C++ collisions): a solid box is a row of overlapping capsules (its edges come
# out slightly rounded), and a box with Inside on is six walls facing inward (exact).
const MAX_BOX_PIECES := 16

## Colliders join this group while they are in a running game.
const GROUP := &"candy_bone_colliders"
## Chains join this group. Colliders tell it when something changed.
const CHAIN_GROUP := &"candy_bone_chains"

## Turn this off to stop every chain from reacting to this collider.
## It also stops reacting while this node (or a parent) is hidden.
@export var enabled := true:
	set(value):
		enabled = value
		_structure_changed()

## Which kind of shape this is.
@export var shape: Shape = Shape.SPHERE:
	set(value):
		if value == shape:
			return
		shape = value
		notify_property_list_changed() # shows or hides Radius / Height / Inside
		_structure_changed()

## Size of the sphere, or thickness of the capsule, in meters.
@export_range(0.001, 1.0, 0.001, "or_greater", "suffix:m") var radius := 0.05:
	set(value):
		radius = maxf(value, 0.001)
		_geometry_changed()

## Total height of the capsule including both round ends, in meters.
@export_range(0.002, 2.0, 0.001, "or_greater", "suffix:m") var height := 0.15:
	set(value):
		height = maxf(value, 0.002)
		_geometry_changed()

## Width, height and depth of the box, in meters (along this node's x, y and z).
@export_custom(PROPERTY_HINT_RANGE, "0.002,10,0.001,or_greater,hide_slider,suffix:m") \
		var size := Vector3(0.2, 0.2, 0.2):
	set(value):
		size = value.max(Vector3(0.002, 0.002, 0.002))
		_geometry_changed()

## Moves the shape away from this node, in this node's own axes (meters). Only the
## collision shape moves: no bone and no other node is touched. Use it to push a
## fingertip sphere out to the very tip of the finger.
@export_custom(PROPERTY_HINT_RANGE, "-10,10,0.001,or_less,or_greater,hide_slider,suffix:m") \
		var position_offset := Vector3.ZERO:
	set(value):
		position_offset = value
		_offset_xf.origin = value
		_geometry_changed()

## Turns the shape (capsules, planes and boxes) relative to this node. Like Position Offset
## it never moves a bone.
@export_custom(PROPERTY_HINT_RANGE, "-360,360,0.1,or_less,or_greater,radians_as_degrees") \
		var rotation_offset := Vector3.ZERO:
	set(value):
		rotation_offset = value
		_offset_xf.basis = Basis.from_euler(value)
		_geometry_changed()

## Turn on to trap bones INSIDE the shape instead of pushing them out
## (useful for a bounding "cage"). An inside Box is an exact cage of six walls.
@export var inside := false:
	set(value):
		inside = value
		_geometry_changed()

@export_group("Attach to Bone")
## The Skeleton3D whose bone this collider follows. Assign it first: the Bone Name list
## appears once a skeleton is set, filled with that skeleton's bones.
@export var skeleton: Skeleton3D:
	set(value):
		skeleton = value
		_connect_bone()
		notify_property_list_changed() # shows / refreshes the Bone Name list
		if Engine.is_editor_hint():
			update_configuration_warnings()

## The bone to follow, picked from the skeleton's bones. While a bone is set, this node's own
## Transform is driven by the bone (like a BoneAttachment3D), so move the shape with
## Position / Rotation Offset instead.
@export var bone_name := "":
	set(value):
		bone_name = value
		_connect_bone()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export_group("Layers")
## The physics layers this collider is on. A chain reacts to it when this shares a bit
## with the chain's Collision Mask.
@export_flags_3d_physics var collision_layer := 1:
	set(value):
		collision_layer = value
		_structure_changed()

@export_group("Debug")
## Draw the shape in the running game too (it is always drawn in the editor).
## Leave this off on Quest builds.
@export var debug_draw_in_game := false:
	set(value):
		debug_draw_in_game = value
		_update_debug()

## Goes up every time this collider moved. Chains compare it to skip needless work.
var motion_id := 0
## Goes up every time the size of the shape changed.
var revision := 0
## The pose of this collider in the world, without scale (filled in by [method sample]).
var world_xf := Transform3D.IDENTITY
## The sphere / capsule radius in world meters (filled in by [method sample]).
var world_radius := 0.05
## The capsule height in world meters (filled in by [method sample]).
var world_height := 0.15
## The box size in world meters (filled in by [method sample]).
var world_size := Vector3(0.2, 0.2, 0.2)
## The native shapes this collider is made of, in world meters (filled in by [method sample]):
## one entry per piece, [Shape kind, pose inside the shape, radius, height, inside].
## A sphere, capsule or plane is one piece; a box is several.
var pieces: Array = []

var _last_xf := Transform3D.IDENTITY
var _dirty := true
var _geometry_dirty := true
var _debug_mi: MeshInstance3D
var _offset_xf := Transform3D.IDENTITY # Position Offset + Rotation Offset, kept ready for sample()
var _skel: Skeleton3D # the skeleton we follow a bone of (null = not following a bone)
var _bone := -1


func _enter_tree() -> void:
	_connect_bone() # also in the editor, so you can see the collider sit on its bone
	if Engine.is_editor_hint():
		return
	add_to_group(GROUP)
	_notify_chains()


func _ready() -> void:
	_update_debug()
	if Engine.is_editor_hint():
		update_configuration_warnings()


func _exit_tree() -> void:
	_disconnect_bone()
	_notify_chains()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_notify_chains()


## True when chains should react to this collider right now.
func is_active() -> bool:
	return enabled and is_visible_in_tree()


## Reads this node's current world pose and size. Chains call this once per frame.
## It is cheap: when nothing moved it does one comparison and returns.
func sample() -> void:
	var gt := global_transform
	if not _dirty and gt == _last_xf:
		return
	_dirty = false
	_last_xf = gt
	var shape_xf := gt * _offset_xf # where the shape really is, offsets included
	var b := shape_xf.basis
	var scale_y := b.y.length()
	var scale_max := maxf(b.x.length(), maxf(scale_y, b.z.length()))
	if scale_max < 0.0001:
		return # squashed flat (for example a parent scaled to 0): keep the last good pose
	var new_radius := radius * scale_max
	var new_height := maxf(height * scale_y, new_radius * 2.0)
	var new_size := size * Vector3(b.x.length(), scale_y, b.z.length())
	if _geometry_dirty \
			or not is_equal_approx(new_radius, world_radius) \
			or not is_equal_approx(new_height, world_height) \
			or not new_size.is_equal_approx(world_size):
		_geometry_dirty = false
		world_radius = new_radius
		world_height = new_height
		world_size = new_size
		pieces = _build_pieces() # only when the size changes, never per frame
		revision += 1
	world_xf = Transform3D(b.orthonormalized(), shape_xf.origin)
	motion_id += 1


# Something that decides WHICH chains react (layer, shape, enabled, visibility).
func _structure_changed() -> void:
	_dirty = true
	_geometry_dirty = true
	_update_debug()
	_notify_chains()


# Something that only changes the size.
func _geometry_changed() -> void:
	_dirty = true
	_geometry_dirty = true
	_update_debug()


func _notify_chains() -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	get_tree().call_group(CHAIN_GROUP, &"collider_changed", self)


func _validate_property(property: Dictionary) -> void:
	var hide_it := false
	match String(property.name):
		"radius":
			hide_it = shape == Shape.PLANE or shape == Shape.BOX
		"inside":
			hide_it = shape == Shape.PLANE
		"height":
			hide_it = shape != Shape.CAPSULE
		"size":
			hide_it = shape != Shape.BOX
		"rotation_offset":
			hide_it = shape == Shape.SPHERE # turning a ball changes nothing
		"bone_name":
			# Only shown once a skeleton is assigned, as a list of exactly that skeleton's bones.
			if skeleton == null:
				hide_it = true
			else:
				property.hint = PROPERTY_HINT_ENUM
				property.hint_string = String(skeleton.get_concatenated_bone_names())
	if hide_it:
		property.usage &= ~PROPERTY_USAGE_EDITOR


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if is_inside_tree():
		var sc := global_transform.basis.get_scale()
		var biggest := maxf(sc.x, maxf(sc.y, sc.z))
		var smallest := minf(sc.x, minf(sc.y, sc.z))
		if biggest > 0.0 and (biggest - smallest) / biggest > 0.02:
			out.append("This node or one of its parents has a non-uniform scale. "
					+ "Collider sizes are only exact with the same scale on x, y and z.")
	if skeleton != null and not bone_name.is_empty() and skeleton.find_bone(bone_name) < 0:
		out.append("The skeleton \"%s\" has no bone called \"%s\". Pick one from the Bone Name list."
				% [skeleton.name, bone_name])
	return out


# --- building a box out of native shapes -----------------------------------------------

func _build_pieces() -> Array:
	match shape:
		Shape.CAPSULE:
			return [[Shape.CAPSULE, Transform3D.IDENTITY, world_radius, world_height, inside]]
		Shape.PLANE:
			return [[Shape.PLANE, Transform3D.IDENTITY, 0.0, 0.0, false]]
		Shape.BOX:
			return _box_cage_pieces(world_size * 0.5) if inside else _box_solid_pieces(world_size)
	return [[Shape.SPHERE, Transform3D.IDENTITY, world_radius, 0.0, inside]]


# Inside box: six planes, each facing the middle. A bone has to stay in front of all six,
# which is exactly the inside of the box.
static func _box_cage_pieces(half: Vector3) -> Array:
	var walls := [
		[Vector3(0.0, 0.0, 0.0), Vector3(0.0, -half.y, 0.0)],     # floor, faces +Y
		[Vector3(PI, 0.0, 0.0), Vector3(0.0, half.y, 0.0)],       # ceiling, faces -Y
		[Vector3(0.0, 0.0, PI * 0.5), Vector3(half.x, 0.0, 0.0)], # right wall, faces -X
		[Vector3(0.0, 0.0, -PI * 0.5), Vector3(-half.x, 0.0, 0.0)], # left wall, faces +X
		[Vector3(-PI * 0.5, 0.0, 0.0), Vector3(0.0, 0.0, half.z)], # front wall, faces -Z
		[Vector3(PI * 0.5, 0.0, 0.0), Vector3(0.0, 0.0, -half.z)], # back wall, faces +Z
	]
	var out := []
	for w in walls:
		out.append([Shape.PLANE, Transform3D(Basis.from_euler(w[0]), w[1]), 0.0, 0.0, false])
	return out


# Solid box: capsules lying side by side along the box's longest side, at most one radius apart,
# so the top is almost flat (dips under 15% of the radius) and nothing slips between them.
# Chunky boxes get two layers so their corners stay closer to square.
static func _box_solid_pieces(sz: Vector3) -> Array:
	var axes := [0, 1, 2]
	axes.sort_custom(func(a: int, b: int) -> bool: return sz[a] > sz[b])
	var long_axis: int = axes[0]
	var row_axis: int = axes[1]
	var thin_axis: int = axes[2]
	var row_len: float = sz[row_axis]
	var thickness: float = sz[thin_axis]
	var layers := 1 if thickness <= row_len * 0.5 else 2
	var r := thickness / (2.0 * layers)
	var rows := 1 + ceili(maxf(row_len - 2.0 * r, 0.0) / r - 0.001)
	if rows * layers > MAX_BOX_PIECES:
		# Very wide, very thin box: fewer, fatter capsules (it gets a little thicker) so the
		# piece count stays small and there are still no gaps.
		rows = maxi(MAX_BOX_PIECES / layers, 1)
		r = maxf(r, row_len / (1.8 * (rows - 1) + 2.0))
	var span := maxf(row_len - 2.0 * r, 0.0)
	var thin_off := maxf(thickness * 0.5 - r, 0.0)
	var length := maxf(sz[long_axis], 2.0 * r)
	# turn the capsule's long axis (its local Y) onto the box's longest side
	var turn := Basis.IDENTITY
	if long_axis == 0:
		turn = Basis.from_euler(Vector3(0.0, 0.0, -PI * 0.5))
	elif long_axis == 2:
		turn = Basis.from_euler(Vector3(PI * 0.5, 0.0, 0.0))
	var out := []
	for layer in layers:
		for row in rows:
			var pos := Vector3.ZERO
			pos[row_axis] = 0.0 if rows == 1 else lerpf(-span * 0.5, span * 0.5, float(row) / (rows - 1))
			pos[thin_axis] = 0.0 if layers == 1 else (-thin_off if layer == 0 else thin_off)
			out.append([Shape.CAPSULE, Transform3D(turn, pos), r, length, false])
	return out


# --- following a bone ------------------------------------------------------------------

func _target_skeleton() -> Skeleton3D:
	return skeleton


# (Re)connects to the skeleton. Only runs while a bone is set, so a plain collider costs nothing.
# Following happens on the skeleton's skeleton_updated signal, which fires once per skeleton
# update with the FINAL pose (animations, XR hand tracking and other modifiers included).
func _connect_bone() -> void:
	_disconnect_bone()
	if bone_name.is_empty() or not is_inside_tree():
		return
	var sk := _target_skeleton()
	if sk == null:
		return
	_skel = sk
	_bone = sk.find_bone(bone_name)
	sk.skeleton_updated.connect(_follow_bone)
	sk.bone_list_changed.connect(_on_bone_list_changed)
	_follow_bone()


func _disconnect_bone() -> void:
	if _skel != null and is_instance_valid(_skel):
		if _skel.skeleton_updated.is_connected(_follow_bone):
			_skel.skeleton_updated.disconnect(_follow_bone)
		if _skel.bone_list_changed.is_connected(_on_bone_list_changed):
			_skel.bone_list_changed.disconnect(_on_bone_list_changed)
	_skel = null
	_bone = -1


func _on_bone_list_changed() -> void:
	_bone = _skel.find_bone(bone_name) if _skel != null else -1
	notify_property_list_changed()
	_follow_bone()


# Puts this node exactly on the bone. The bone pose is never written, only read.
func _follow_bone() -> void:
	if _bone < 0 or _skel == null or not is_inside_tree() or not _skel.is_inside_tree():
		return
	var pose := _skel.get_bone_global_pose(_bone) # in the skeleton's own space
	if get_parent() == _skel:
		if transform != pose:
			transform = pose # direct child: no world maths needed
	else:
		var xf := _skel.global_transform * pose
		if global_transform != xf:
			global_transform = xf


# --- debug drawing ---------------------------------------------------------------------

func _update_debug() -> void:
	var wanted := is_inside_tree() and (Engine.is_editor_hint() or debug_draw_in_game)
	if not wanted:
		if _debug_mi != null:
			_debug_mi.queue_free()
			_debug_mi = null
		return
	if _debug_mi == null:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.no_depth_test = true
		_debug_mi = MeshInstance3D.new()
		_debug_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_debug_mi.material_override = mat
		add_child(_debug_mi, false, Node.INTERNAL_MODE_BACK)
	var shown_mat := _debug_mi.material_override as StandardMaterial3D
	shown_mat.albedo_color = _debug_color()
	_debug_mi.mesh = _build_debug_mesh()
	_debug_mi.transform = _offset_xf # the outline is drawn where the shape really is


func _debug_color() -> Color:
	if shape == Shape.PLANE:
		return Color(0.5, 1.0, 0.4)
	if inside:
		return Color(1.0, 0.6, 0.2)
	return Color(0.3, 0.85, 1.0)


func _build_debug_mesh() -> ArrayMesh:
	var pts := PackedVector3Array()
	match shape:
		Shape.SPHERE:
			for axis in 3:
				_add_arc(pts, Vector3.ZERO, radius, axis, 0.0, TAU)
		Shape.BOX:
			# the 12 edges of the box
			var h := size * 0.5
			for a in 3:
				var b := (a + 1) % 3
				var c := (a + 2) % 3
				for sb in [-1.0, 1.0]:
					for sc in [-1.0, 1.0]:
						var p := Vector3.ZERO
						p[b] = h[b] * sb
						p[c] = h[c] * sc
						p[a] = -h[a]
						pts.append(p)
						p[a] = h[a]
						pts.append(p)
		Shape.CAPSULE:
			var half := maxf(height * 0.5 - radius, 0.0)
			var top := Vector3(0.0, half, 0.0)
			var bottom := Vector3(0.0, -half, 0.0)
			_add_arc(pts, top, radius, 1, 0.0, TAU)
			_add_arc(pts, bottom, radius, 1, 0.0, TAU)
			_add_arc(pts, top, radius, 2, 0.0, PI)
			_add_arc(pts, top, radius, 0, 0.0, PI)
			_add_arc(pts, bottom, radius, 2, PI, TAU)
			_add_arc(pts, bottom, radius, 0, PI, TAU)
			var sides: Array[Vector3] = [
				Vector3(radius, 0.0, 0.0), Vector3(-radius, 0.0, 0.0),
				Vector3(0.0, 0.0, radius), Vector3(0.0, 0.0, -radius),
			]
			for side in sides:
				pts.append(bottom + side)
				pts.append(top + side)
		Shape.PLANE:
			var e := 0.2
			var corners: Array[Vector3] = [
				Vector3(-e, 0.0, -e), Vector3(e, 0.0, -e),
				Vector3(e, 0.0, e), Vector3(-e, 0.0, e),
			]
			for i in 4:
				pts.append(corners[i])
				pts.append(corners[(i + 1) % 4])
			pts.append(Vector3(-e, 0.0, 0.0))
			pts.append(Vector3(e, 0.0, 0.0))
			pts.append(Vector3(0.0, 0.0, -e))
			pts.append(Vector3(0.0, 0.0, e))
			# an arrow showing the side that pushes bones away (local +Y)
			var tip := Vector3(0.0, 0.15, 0.0)
			pts.append(Vector3.ZERO)
			pts.append(tip)
			for barb in [Vector3(0.03, 0.11, 0.0), Vector3(-0.03, 0.11, 0.0),
					Vector3(0.0, 0.11, 0.03), Vector3(0.0, 0.11, -0.03)]:
				pts.append(tip)
				pts.append(barb)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	return mesh


# Adds line segments along an arc. axis 0/1/2 = the ring lies in the plane facing X/Y/Z.
static func _add_arc(pts: PackedVector3Array, center: Vector3, r: float, axis: int,
		from_angle: float, to_angle: float) -> void:
	var steps := maxi(int(32.0 * absf(to_angle - from_angle) / TAU), 4)
	var prev := _arc_point(center, r, axis, from_angle)
	for i in range(1, steps + 1):
		var a := lerpf(from_angle, to_angle, float(i) / float(steps))
		var p := _arc_point(center, r, axis, a)
		pts.append(prev)
		pts.append(p)
		prev = p


static func _arc_point(center: Vector3, r: float, axis: int, a: float) -> Vector3:
	var c := cos(a) * r
	var s := sin(a) * r
	if axis == 0:
		return center + Vector3(0.0, s, c)
	if axis == 1:
		return center + Vector3(c, 0.0, s)
	return center + Vector3(c, s, 0.0)
