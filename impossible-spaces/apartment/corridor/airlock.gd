extends Connector
## One end of a corridor (CORRIDOR technique). Owner: B (Narmeen).
##
## Corridors and rooms overlap on the 2.5 x 2.5 m floor, so a room and its
## corridor can never be shown together. Each end of a corridor is a small
## vestibule with two doors: the room's doorway (outer leaf) and a side door
## into the corridor (inner leaf). The vestibule belongs to both the room and
## the corridor scene. The swap happens while both doors are closed, so it is
## never seen (change blindness, Suma et al. 2011):
##   walk into the vestibule -> the door behind you closes -> room swapped for
##   the corridor -> the door ahead opens. The same backwards.
## Corridors keep the original door positions (Rebelo et al. 2025): the room's
## door is where it is in the portal layout; what lies behind it changes.
##
## Positions are real (play-area) metres, read from the head's tracking
## position. from_room = the room, to_room = the corridor.

## The vestibule on the real floor: x, z (+z is south), metres.
@export var zone: Rect2 = Rect2()
## Real z of the room's doorway (the door line, 0 in the apartment).
@export var door_z: float = 0.0
## +1: the vestibule lies south of the doorway (a north room's booth),
## -1: north of it (a south room's stub).
@export var depth_sign: float = -1.0
## Closer to the doorway than this (metres): you want the room.
@export var room_depth: float = 0.18
## Deeper than this: you want the corridor.
@export var corridor_depth: float = 0.3
@export var outer_path: NodePath = ^"Outer"
@export var inner_path: NodePath = ^"Inner"

var _outer: Node3D
var _inner: Node3D


func _init() -> void:
	technique = Technique.CORRIDOR


func _ready() -> void:
	super()
	_outer = get_node_or_null(outer_path) as Node3D
	_inner = get_node_or_null(inner_path) as Node3D
	if _outer != null:
		_outer.call(&"snap", true)
	if _inner != null:
		_inner.call(&"snap", false)


func _physics_process(_delta: float) -> void:
	if _outer == null or _inner == null:
		return
	var room := RoomManager.current_room
	var current: StringName = room.room_id if room != null else &""
	var mine := current == from_room or current == to_room
	_outer.visible = mine
	_inner.visible = mine
	if not mine:
		_outer.call(&"snap", true)
		_inner.call(&"snap", false)
		return
	var want := current
	var head := _head()
	var q := Vector2(head.x, head.z)
	if zone.grow(0.05).has_point(q):
		var depth := depth_sign * (head.z - door_z)
		if depth < room_depth:
			want = from_room
		elif depth > corridor_depth:
			want = to_room
	var in_room := current == from_room
	if want == current:
		if in_room:
			_outer.call(&"open")
			_inner.call(&"close")
		else:
			_inner.call(&"open")
			_outer.call(&"close")
		return
	# Close the open door first; swap only when both doors are shut.
	(_outer if in_room else _inner).call(&"close")
	if _outer.call(&"is_closed") and _inner.call(&"is_closed"):
		notify_crossed(want == to_room)


## Head position on the real floor (XROrigin3D space).
func _head() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	return cam.position if cam != null else Vector3.ZERO
