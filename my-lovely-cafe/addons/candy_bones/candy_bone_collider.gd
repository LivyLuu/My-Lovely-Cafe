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
## Keep the scale of this node and its parents uniform (same value on x, y, z).

## The kinds of shape a collider can be.
enum Shape {
	SPHERE, ## A ball. Good for palms, fingertips and heads.
	CAPSULE, ## A pill. Good for fingers and arms. Its long axis is this node's local Y axis.
	PLANE, ## An endless flat wall. Its front faces this node's local +Y axis.
}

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

## Turn on to trap bones INSIDE the shape instead of pushing them out
## (useful for a bounding "cage").
@export var inside := false:
	set(value):
		inside = value
		_geometry_changed()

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

var _last_xf := Transform3D.IDENTITY
var _dirty := true
var _geometry_dirty := true
var _debug_mi: MeshInstance3D


func _enter_tree() -> void:
	if Engine.is_editor_hint():
		return
	add_to_group(GROUP)
	_notify_chains()


func _ready() -> void:
	_update_debug()
	if Engine.is_editor_hint():
		update_configuration_warnings()


func _exit_tree() -> void:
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
	var b := gt.basis
	var scale_y := b.y.length()
	var scale_max := maxf(b.x.length(), maxf(scale_y, b.z.length()))
	if scale_max < 0.0001:
		return # squashed flat (for example a parent scaled to 0): keep the last good pose
	var new_radius := radius * scale_max
	var new_height := maxf(height * scale_y, new_radius * 2.0)
	if _geometry_dirty \
			or not is_equal_approx(new_radius, world_radius) \
			or not is_equal_approx(new_height, world_height):
		_geometry_dirty = false
		world_radius = new_radius
		world_height = new_height
		revision += 1
	world_xf = Transform3D(b.orthonormalized(), gt.origin)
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
		"radius", "inside":
			hide_it = shape == Shape.PLANE
		"height":
			hide_it = shape != Shape.CAPSULE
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
	return out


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
