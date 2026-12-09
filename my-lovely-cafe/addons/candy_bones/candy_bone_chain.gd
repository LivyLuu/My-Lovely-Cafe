@tool
@icon("res://addons/candy_bones/icons/candy_bone_chain.svg")
class_name CandyBoneChain
extends SpringBoneSimulator3D
## Godot's SpringBoneSimulator3D plus VRChat-PhysBones-style colliders.
##
## Use it exactly like a SpringBoneSimulator3D: it must be a child of a Skeleton3D,
## and you add one "setting" per bone chain (ears, tail, hair, whiskers...).
## On top of that it automatically collides with every [CandyBoneCollider] in the
## scene whose layer matches [member collision_mask].
##
## How it works (and why it is fast): the springy physics still runs inside Godot's
## own C++ SpringBoneSimulator3D. For each matching collider this node keeps native
## SpringBoneCollision3D "proxy" children (one for a sphere, capsule or plane, a few
## for a box), and in [method _process] it only moves them when their collider
## actually moved. Layers are matched once when things change, never per frame.
##
## Already have a SpringBoneSimulator3D? Select it, choose Attach Script and pick
## candy_bone_chain.gd. Your settings stay as they are.

## Which collider layers this chain reacts to. A [CandyBoneCollider] counts when its
## Collision Layer shares at least one bit with this mask.
@export_flags_3d_physics var collision_mask := 1:
	set(value):
		collision_mask = value
		_request_rebuild()

@export_group("Sleep when far away")
## When the camera is farther than this many meters from the skeleton, the chain goes to
## sleep (no simulation at all). 0 means it never sleeps.
@export_range(0.0, 100.0, 0.1, "or_greater", "suffix:m") var sleep_distance := 0.0:
	set(value):
		sleep_distance = maxf(value, 0.0)
		_refresh_sleep_timer()

## The camera has to come this much closer than Sleep Distance before the chain wakes up
## again. It stops the chain flickering on and off at the edge.
@export_range(0.0, 10.0, 0.1, "or_greater", "suffix:m") var wake_margin := 0.5

## How often (in seconds) the distance is checked. 0.5 is plenty.
@export_range(0.05, 5.0, 0.05, "or_greater", "suffix:s") var check_interval := 0.5:
	set(value):
		check_interval = maxf(value, 0.05)
		_refresh_sleep_timer()

@export_group("Scaled skeletons")
## Godot's spring bones misbehave when the skeleton is scaled (the engine docs warn about
## this). With this on, a uniformly scaled skeleton is simulated in its own local space
## while the game is running, and the collider sizes are converted to match.
## Nothing is changed in the editor or in your saved scene.
## The cleaner fix is to apply the scale when you export or import the model.
@export var fix_scaled_skeleton := true:
	set(value):
		fix_scaled_skeleton = value
		_request_rebuild()
		if Engine.is_editor_hint():
			update_configuration_warnings()

# One collider and the native proxy nodes that stand in for it.
class _Link:
	var collider: CandyBoneCollider
	var proxies: Array[SpringBoneCollision3D] = []
	var locals: Array[Transform3D] = [] # where each proxy sits inside the collider's shape (meters)
	var shape := 0
	var motion_id := -1
	var revision := -1


var _links: Array[_Link] = []
var _unit := 1.0 # skeleton scale when simulating in skeleton space, otherwise 1
var _rebuild_pending := false
var _was_active := false
var _asleep := false
var _timer: Timer


func _enter_tree() -> void:
	if Engine.is_editor_hint():
		return
	add_to_group(CandyBoneCollider.CHAIN_GROUP)
	_request_rebuild()


func _ready() -> void:
	set_process(false) # switched on in _rebuild_links() once there is something to move
	if Engine.is_editor_hint():
		update_configuration_warnings()
		return
	_refresh_sleep_timer()


func _process(_delta: float) -> void:
	if not active:
		_was_active = false # asleep or switched off: do nothing, and re-sync when it wakes
		return
	_sync_links(not _was_active)
	_was_active = true


## Call this after changing the skeleton scale, the bone settings or a collider list while the
## game is running. Colliders being added, removed or edited are noticed automatically.
func refresh() -> void:
	_request_rebuild()


## Called by [CandyBoneCollider] nodes when one of them changed (you never call this).
func collider_changed(collider: CandyBoneCollider) -> void:
	if _has_link(collider) or (collider.collision_layer & collision_mask) != 0:
		_request_rebuild()


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if setting_count == 0:
		out.append("There are no bone chains yet. Under Settings, set a Setting Count and "
				+ "pick a root bone and an end bone for each chain.")
	var skel := get_skeleton()
	if skel != null and skel.is_inside_tree():
		var sc := skel.global_transform.basis.get_scale()
		var avg := (sc.x + sc.y + sc.z) / 3.0
		if _is_uneven(sc):
			out.append("The skeleton has a non-uniform scale. Spring bones can't handle that. "
					+ "Apply the scale in your 3D app or in the glTF import settings.")
		elif absf(avg - 1.0) > 0.0005 and not fix_scaled_skeleton:
			out.append("The skeleton is scaled and Fix Scaled Skeleton is off. Godot's docs warn "
					+ "that scaled spring bones will likely not behave as expected.")
	for i in setting_count:
		if not are_all_child_collisions_enabled(i):
			out.append(("Setting %d uses its own collision list, so CandyBones colliders don't "
					+ "affect it. Turn on Enable All Child Collisions for that setting.") % i)
	return out


# --- keeping the list of colliders up to date ---------------------------------------------

func _request_rebuild() -> void:
	if _rebuild_pending or Engine.is_editor_hint() or not is_inside_tree():
		return
	_rebuild_pending = true
	_rebuild_links.call_deferred() # many changes in one frame become one rebuild


func _has_link(collider: CandyBoneCollider) -> bool:
	for link in _links:
		if link.collider == collider:
			return true
	return false


func _rebuild_links() -> void:
	_rebuild_pending = false
	if not is_inside_tree():
		return
	_prepare_space()
	# 1. Which colliders should this chain react to right now?
	var wanted: Array[CandyBoneCollider] = []
	for node in get_tree().get_nodes_in_group(CandyBoneCollider.GROUP):
		var c := node as CandyBoneCollider
		if c != null and c.is_active() and (c.collision_layer & collision_mask) != 0:
			wanted.append(c)
	# 2. Keep the links that are still wanted, drop the rest.
	var kept: Array[_Link] = []
	for link in _links:
		var idx := -1
		if is_instance_valid(link.collider):
			idx = wanted.find(link.collider)
		if idx >= 0 and _proxies_ok(link) and link.shape == link.collider.shape:
			wanted.remove_at(idx)
			kept.append(link)
		else:
			_free_link(link)
	# 3. Add links for the new ones.
	for c in wanted:
		kept.append(_make_link(c))
	_links = kept
	_sync_links(true) # put every proxy in the right place before the next simulation step
	set_process(not _links.is_empty())


func _make_link(c: CandyBoneCollider) -> _Link:
	var link := _Link.new()
	link.collider = c
	link.shape = c.shape
	return link # its proxies are made by _apply_geometry() on the first sync


func _proxies_ok(link: _Link) -> bool:
	for proxy in link.proxies:
		if not is_instance_valid(proxy):
			return false
	return true


func _new_proxy(kind: int, proxy_name: String) -> SpringBoneCollision3D:
	var proxy: SpringBoneCollision3D
	if kind == CandyBoneCollider.Shape.CAPSULE:
		proxy = SpringBoneCollisionCapsule3D.new()
	elif kind == CandyBoneCollider.Shape.PLANE:
		proxy = SpringBoneCollisionPlane3D.new()
	else:
		proxy = SpringBoneCollisionSphere3D.new()
	proxy.top_level = true # its transform is a world transform, we don't want parent math
	proxy.name = proxy_name
	add_child(proxy) # the simulator notices new SpringBoneCollision3D children by itself
	return proxy


static func _kind_of(proxy: SpringBoneCollision3D) -> int:
	if proxy is SpringBoneCollisionCapsule3D:
		return CandyBoneCollider.Shape.CAPSULE
	if proxy is SpringBoneCollisionPlane3D:
		return CandyBoneCollider.Shape.PLANE
	return CandyBoneCollider.Shape.SPHERE


func _free_link(link: _Link) -> void:
	for proxy in link.proxies:
		if not is_instance_valid(proxy):
			continue
		if proxy.get_parent() == self:
			remove_child(proxy) # leaves the collision list right now, not at the end of the frame
		proxy.queue_free()
	link.proxies.clear()


# --- per-frame work ---------------------------------------------------------------------

func _sync_links(force: bool) -> void:
	for link in _links:
		if not is_instance_valid(link.collider):
			continue # its removal is already queued
		var c: CandyBoneCollider = link.collider
		c.sample()
		if force or link.revision != c.revision:
			link.revision = c.revision
			_apply_geometry(link, c)
		if force or link.motion_id != c.motion_id:
			link.motion_id = c.motion_id
			for i in link.proxies.size():
				var xf := c.world_xf * link.locals[i] # this piece in the world, in meters
				link.proxies[i].global_transform = Transform3D(xf.basis * _unit, xf.origin)


# Copies the pieces of a collider (see CandyBoneCollider.pieces) onto its proxies. Proxies are
# only made again when the number or kind of pieces changed; resizing just sets numbers.
# All lengths are divided by _unit because the simulator measures lengths in the units of its
# own space (see _prepare_space()).
func _apply_geometry(link: _Link, c: CandyBoneCollider) -> void:
	var pieces: Array = c.pieces
	var same := pieces.size() == link.proxies.size()
	if same:
		for i in pieces.size():
			if not is_instance_valid(link.proxies[i]) or _kind_of(link.proxies[i]) != pieces[i][0]:
				same = false
				break
	if not same:
		_free_link(link)
		for i in pieces.size():
			var proxy_name := "CandyProxy_%s" % c.name if pieces.size() == 1 else "CandyProxy_%s_%d" % [c.name, i]
			link.proxies.append(_new_proxy(pieces[i][0], proxy_name))
	link.locals.resize(pieces.size())
	for i in pieces.size():
		var piece: Array = pieces[i]
		link.locals[i] = piece[1]
		var proxy := link.proxies[i]
		if proxy is SpringBoneCollisionCapsule3D:
			var cap := proxy as SpringBoneCollisionCapsule3D
			cap.height = piece[3] / _unit # height first, because its setter can shrink the radius
			cap.radius = piece[2] / _unit
			cap.inside = piece[4]
		elif proxy is SpringBoneCollisionSphere3D:
			var ball := proxy as SpringBoneCollisionSphere3D
			ball.radius = piece[2] / _unit
			ball.inside = piece[4]
		# A plane has no size, only a position and a facing direction.
	link.motion_id = -1 # the pieces may sit differently inside the shape now: place them again


# --- scaled skeletons -------------------------------------------------------------------

# Decides in which space the simulator works and sets _unit to match.
#   * skeleton not scaled -> nothing to do, the simulator works in world space (_unit = 1)
#   * skeleton scaled     -> (when Fix Scaled Skeleton is on) every bone chain is switched
#                            to use the skeleton itself as its center, which puts the whole
#                            simulation in the skeleton's local space (_unit = the scale)
# _unit is always chosen from how the chains are set up RIGHT NOW, so it stays correct even if
# somebody switches Fix Scaled Skeleton off later.
func _prepare_space() -> void:
	_unit = 1.0
	var skel := get_skeleton()
	if skel == null or not skel.is_inside_tree():
		return
	var sc := skel.global_transform.basis.get_scale()
	var avg := (sc.x + sc.y + sc.z) / 3.0
	if absf(avg - 1.0) < 0.0005 or avg <= 0.0 or _is_uneven(sc):
		return
	# Only touch chains that use the default (world origin) or already use the skeleton.
	# If one of them has its own custom center, leave all of them exactly as the user set them.
	var world_count := 0
	for i in setting_count:
		var mode := get_center_from(i)
		if mode == SpringBoneSimulator3D.CENTER_FROM_WORLD_ORIGIN:
			world_count += 1
		elif mode != SpringBoneSimulator3D.CENTER_FROM_NODE:
			return # centered on a bone
		else:
			# Centered on a node. Godot treats an empty path (or a path that finds nothing)
			# as "the skeleton itself". Any other node is the user's own choice.
			var target := get_node_or_null(get_center_node(i))
			if target != null and target != skel:
				return
	if world_count > 0 and fix_scaled_skeleton:
		for i in setting_count:
			if get_center_from(i) == SpringBoneSimulator3D.CENTER_FROM_WORLD_ORIGIN:
				if not get_center_node(i).is_empty():
					set_center_node(i, NodePath()) # an empty path means "use the skeleton"
				set_center_from(i, SpringBoneSimulator3D.CENTER_FROM_NODE)
		world_count = 0
		print("[CandyBones] %s: the skeleton is scaled x%.3f, so this chain simulates in the "
				% [get_path(), avg] + "skeleton's local space (Fix Scaled Skeleton).")
	if world_count == 0:
		_unit = avg # every chain now works in the skeleton's local space


static func _is_uneven(sc: Vector3) -> bool:
	var avg := (sc.x + sc.y + sc.z) / 3.0
	return (maxf(sc.x, maxf(sc.y, sc.z)) - minf(sc.x, minf(sc.y, sc.z))) > 0.01 * avg


# --- sleeping when far away -------------------------------------------------------------

func _refresh_sleep_timer() -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	if sleep_distance <= 0.0:
		if _timer != null:
			_timer.queue_free()
			_timer = null
		if _asleep:
			_wake()
		return
	if _timer == null:
		_timer = Timer.new()
		_timer.timeout.connect(_check_distance)
		add_child(_timer, false, Node.INTERNAL_MODE_BACK)
	_timer.start(check_interval)


func _check_distance() -> void:
	var cam := get_viewport().get_camera_3d()
	var skel := get_skeleton()
	if cam == null or skel == null:
		return
	var dist_sq := cam.global_position.distance_squared_to(skel.global_position)
	if _asleep:
		var wake_at := maxf(sleep_distance - wake_margin, 0.0)
		if dist_sq < wake_at * wake_at:
			_wake()
	elif active and dist_sq > sleep_distance * sleep_distance:
		_sleep()


func _sleep() -> void:
	_asleep = true
	active = false # the native simulator stops completely


func _wake() -> void:
	_asleep = false
	_sync_links(true) # the proxies were not following while asleep
	active = true # the native simulator restarts from the current pose, so there is no pop
