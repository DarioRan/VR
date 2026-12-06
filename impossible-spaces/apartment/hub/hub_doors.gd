extends Connector
## The central hub's doors (HUB technique). Owner: B (Narmeen).
##
## The hub is the lobby: the real south half of the floor. Every room lies in
## the real north half behind one of the hub's doors, so all rooms overlap each
## other but none overlaps the hub. Only one door is open at a time: walking up
## to a door loads its room behind it (while the door is still closed) and the
## door opens; the hub and that one room are then real, connected geometry, no
## rendering tricks. Walk back into the hub and away, or to another door, and
## the door closes; the room is swapped only while it is closed.
## Rooms connect only through the hub (a star), so you always come back to it
## (Rebelo et al. 2025): this changes the floor plan, the technique's known cost.
##
## Doors: children named Door0, Door1... (door_leaf.gd), one per entry of `rooms`.
## Positions are real (play-area) metres.

@export var hub_id: StringName = &"lobby"
@export var rooms: Array[StringName] = []
## Real x of each door's centre.
@export var door_x: PackedFloat32Array = PackedFloat32Array()
## Half the doorway width, real metres.
@export var half_width: float = 0.21
## Closer than this to the door line (real metres, on the hub side): the door opens.
@export var open_distance: float = 0.55
## Further than this from the open door: it closes.
@export var close_distance: float = 0.8

var _leaves: Array[Node3D] = []


func _init() -> void:
	technique = Technique.HUB


func _ready() -> void:
	# No super(): the hub swaps rooms itself instead of through `crossed`.
	for i in rooms.size():
		var leaf := get_node_or_null(NodePath("Door%d" % i)) as Node3D
		_leaves.append(leaf)
		if leaf != null:
			leaf.call(&"snap", false)


## The room the head is actually in: a hub room only once you are past its door.
func occupied_room() -> StringName:
	var room := RoomManager.current_room
	if room == null:
		return &""
	if room.room_id != hub_id and _head().z < -0.02:
		return room.room_id
	return hub_id


func _physics_process(_delta: float) -> void:
	var room := RoomManager.current_room
	if room == null:
		return
	var open_i := rooms.find(room.room_id)
	var head := _head()
	var in_room := head.z < -0.02
	var near := -1
	var best := INF
	if not in_room:
		for i in rooms.size():
			var dx := absf(head.x - door_x[i])
			if dx < half_width + 0.05 and head.z < open_distance and dx < best:
				near = i
				best = dx
	var want := -1
	if open_i >= 0 and in_room:
		want = open_i
	elif near >= 0:
		want = near
	elif open_i >= 0 and Vector2(head.x - door_x[open_i], head.z).length() < close_distance:
		want = open_i
	for i in _leaves.size():
		if i != open_i and i != want and _leaves[i] != null:
			_leaves[i].call(&"close")
	if want == open_i:
		if open_i >= 0:
			_leaves[open_i].call(&"open")
		return
	if open_i >= 0:
		_leaves[open_i].call(&"close")
		if not _leaves[open_i].call(&"is_closed"):
			return
		_activate(hub_id)
	if want >= 0:
		_activate(rooms[want])
		_leaves[want].call(&"open")


func _activate(room_id: StringName) -> void:
	RoomManager.activate(room_id, technique)
	if room_id != hub_id:
		# The hub stays visible next to the room behind the open door.
		var hub := RoomManager.get_room(hub_id)
		if hub != null:
			hub.set_active(true)


func _head() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	return cam.position if cam != null else Vector3.ZERO
