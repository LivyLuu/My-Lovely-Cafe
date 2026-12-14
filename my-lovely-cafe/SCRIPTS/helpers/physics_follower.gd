extends RigidBody3D
class_name PhysicsFollower
## Makes a held XR Tools object bump into things instead of passing through them.
##
## XR Tools moves whatever you hold straight to your hand and switches its collision off, so held
## objects go through walls. Put this on a VISIBLE copy of the object: a RigidBody3D that's a
## child of the XR Tools pickable. The pickable becomes an invisible "handle" your hand holds,
## and this body chases it with physics every frame, so walls (like the coffee jar's glass)
## stop it and it slides along them.
##
## Only a HAND makes it use physics. In a snap zone (or not held at all) it sits exactly where
## the handle is, with no physics, so it never fights the snap zone or the things around it.

## The XR Tools pickable your hand holds. Left empty, this node's parent is used.
@export var handle: XRToolsPickable
## If it gets stuck this far behind your hand (meters), it slips out of your hand.
@export var drop_distance: float = 0.3
## Top speed while chasing your hand (m/s). Hands move fast, so keep this high.
@export var max_speed: float = 40.0

const GRAB_GRACE_TIME := 0.5 # seconds after a grab (e.g. a ranged grab flying in) before it can slip

var _held_time := 0.0 # how long a hand has been holding it (0 = not held by a hand)
var _real_mask := 1 # what it normally collides with (from the Inspector's Collision Mask)
var _passing_through := false # grabbed while stuck inside something: no collisions until it's clear

func _ready() -> void:
	if handle == null:
		handle = get_parent() as XRToolsPickable
	if handle == null:
		push_warning("%s: needs an XR Tools pickable as its handle" % name)
		set_physics_process(false)
		return
	_real_mask = collision_mask
	top_level = true # moves on its own instead of being carried along by the handle
	add_collision_exception_with(handle) # never bump into its own handle
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	gravity_scale = 0.0
	continuous_cd = true # thin things (like a scoop) could otherwise skip through thin walls
	can_sleep = false
	contact_monitor = true # so _integrate_forces() knows what it's touching
	max_contacts_reported = 8
	handle.dropped.connect(_on_handle_dropped)
	_rest_on_handle()

func _physics_process(delta: float) -> void:
	if not _held_by_hand():
		if _held_time > 0.0 or _passing_through:
			_end_hand_hold()
		_rest_on_handle() # not held, or held by a snap zone: just sit where the handle is
		return
	if _held_time == 0.0:
		_start_hand_hold()
	_held_time += delta
	freeze = false
	if _passing_through and not _overlapping_something():
		_passing_through = false
		collision_mask = _real_mask # out in the open now: solid again
	var to_hand := handle.global_position - global_position
	if to_hand.length() > drop_distance and _held_time > GRAB_GRACE_TIME:
		_slip_out_of_hand()
	# the actual chasing happens in _integrate_forces(), where we can see what it's touching

# Runs inside the physics step. Sets the speed that gets it to your hand this frame, minus any part
# of that speed that would push into something it's touching: it slides along walls instead of
# drilling into them (thin glass could otherwise let it pop out the other side).
func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if freeze or handle == null or not _held_by_hand():
		return
	var step := state.step
	var velocity := ((handle.global_position - state.transform.origin) / step).limit_length(max_speed)
	for i in state.get_contact_count():
		var normal := state.get_contact_local_normal(i) # points out of the surface we're touching
		var into := velocity.dot(normal)
		if into < 0.0:
			velocity -= normal * into # drop the part that goes into the surface
	state.linear_velocity = velocity
	var turn := (handle.global_basis.orthonormalized() * state.transform.basis.orthonormalized().inverse()).get_rotation_quaternion()
	if turn.w < 0.0:
		turn = -turn # turn the short way round
	var angle := turn.get_angle()
	state.angular_velocity = turn.get_axis() * (angle / step) if angle > 0.0001 else Vector3.ZERO

# Only a hand makes it use physics. A snap zone places things exactly, so there it just follows.
func _held_by_hand() -> bool:
	return handle.is_picked_up() and handle.get_picked_up_by() is XRToolsFunctionPickup

func _start_hand_hold() -> void:
	# Grabbed while overlapping something (say it was resting against the glass): if it were solid
	# right away it could never get out, so let it pass through until it's clear of everything.
	if _overlapping_something():
		_passing_through = true
		collision_mask = 0

func _end_hand_hold() -> void:
	_held_time = 0.0
	_passing_through = false
	collision_mask = _real_mask

# Is any of its collision shapes inside something it normally collides with?
func _overlapping_something() -> bool:
	var space := get_world_3d().direct_space_state
	for child in get_children():
		var shape_node := child as CollisionShape3D
		if shape_node == null or shape_node.disabled or shape_node.shape == null:
			continue
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape_node.shape
		query.transform = shape_node.global_transform
		query.collision_mask = _real_mask
		query.exclude = [get_rid(), handle.get_rid()]
		if not space.intersect_shape(query, 1).is_empty():
			return true
	return false

# Not held by a hand: sit exactly where the handle is (and move with it).
func _rest_on_handle() -> void:
	freeze = true
	global_transform = handle.global_transform
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO

# Let go: leave it where it physically is, not wherever your hand went (maybe through a wall).
func _on_handle_dropped(_pickable) -> void:
	handle.global_transform = global_transform

# Stuck too far behind: the hand lets go, like it got pulled out of your grip.
func _slip_out_of_hand() -> void:
	var by := handle.get_picked_up_by()
	if by and by.has_method("drop_object"):
		by.drop_object()
