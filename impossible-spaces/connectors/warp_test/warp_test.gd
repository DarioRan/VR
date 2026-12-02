extends Node3D
## Prototype: doors fixed in the walls, with stride curves (WarpRoom).
## Owner: B (Narmeen). Run warp_test.tscn with F6.
##
## Real floor 2.5 x 2.5 m, +z is south. The door line is the real centre, z = 0.
##
##   LOBBY   real z 0 .. 1.25 (south half). Gain 1 at the south wall, rising to 2
##           at the door: 1.25 m of real floor feels 1.9 m deep. 3.6 m wide.
##   KITCHEN real z -1.25 .. 0 (north half): main room at gain 2, 2.5 m deep.
##           real z 0 .. 1.25 (south half, beside the door): a small alcove at
##           gain 0.5, 0.8 m deep. You enter facing north with 1.25 m of real
##           floor ahead; the key is in the alcove behind you, and once you
##           fetch it you stand at the real south edge with all 2.5 m ahead.
##
## Each room has its own door Portal at the same real spot (z = 0, x = 0),
## built into its wall. Both curves map z = 0 to z = 0, so the doors line up.
##
## Keys: W A S D walk (real steps), arrows turn, H debug HUD (gain), F floor lines.

const WALL_H := 2.4
const WALL_T := 0.06
const DOOR := Vector2(0.8, 2.1)
const PORTAL := preload("res://connectors/portal.gd")

var _lines: Array[Node3D] = []


func _ready() -> void:
	var lobby := _make_room(&"lobby", "Lobby", 1.44, [Vector2(0.0, 2.0), Vector2(1.25, 1.0)])
	_build_lobby(lobby)
	var kitchen := _make_room(&"kitchen", "Kitchen", 1.2, [Vector2(0.0, 2.0), Vector2(0.2, 0.5)])
	_build_kitchen(kitchen)
	RoomManager.activate(&"lobby")
	# Start at the south end of the lobby, facing the doors.
	var cam := $XROrigin3D/XRCamera3D as XRCamera3D
	cam.position = Vector3(0.0, maxf(cam.position.y, 1.65), 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F:
		for l in _lines:
			l.visible = not l.visible


func _make_room(id: StringName, display: String, gx: float, knots: Array) -> WarpRoom:
	var room := WarpRoom.new()
	room.name = display
	room.room_id = id
	room.display_name = display
	room.gain_x = gx
	room.z_gains = PackedVector2Array(knots)
	return room


## Virtual extents of a room: x half width, z from the north end to the south end.
func _extent(room: WarpRoom, z_from: float, z_to: float) -> Rect2:
	var half := room.gain_x * PlayArea.SIZE.x * 0.5
	var z0 := room.warp_z(z_from)
	var z1 := room.warp_z(z_to)
	return Rect2(-half, z0, 2.0 * half, z1 - z0)


func _build_lobby(room: WarpRoom) -> void:
	var e := _extent(room, 0.0, 1.25)  # the lobby is the real south half
	var wall := Color(0.32, 0.5, 0.46)
	_shell(room, e, Color(0.42, 0.36, 0.3), wall, false, true)
	_door_wall(room, e, wall)
	# Two more doors drawn on the wall (not part of this prototype).
	for x in [-1.2, 1.2]:
		_box(room, Vector3(0.8, 2.0, 0.02), Vector3(x, 1.0, 0.011), Color(0.4, 0.27, 0.16))
		_label(room, "BEDROOM" if x < 0.0 else "LIVING ROOM", Vector3(x, 2.25, 0.04), 0.0, 0.0024)
		_label(room, "(not in this test)", Vector3(x, 1.2, 0.04), 0.0, 0.0018)
	_label(room, "KITCHEN", Vector3(0.0, 2.25, 0.04), 0.0, 0.0024)
	# Portrait frame on the south wall, a bench.
	_box(room, Vector3(1.1, 0.5, 0.04), Vector3(0.0, 1.45, e.end.y - 0.02), Color(0.55, 0.42, 0.2))
	_box(room, Vector3(1.2, 0.45, 0.4), Vector3(-1.1, 0.225, e.end.y - 0.35), Color(0.3, 0.22, 0.16))
	_label(room, "Walk to the KITCHEN door.\nYour stride grows on the way (H shows the gain).\nLines on the floor: every 25 cm of REAL floor (F hides them).",
			Vector3(-e.end.x + 0.04, 1.6, 0.9), 90.0, 0.0022)
	_floor_lines(room, 0.0, 1.25, Color(0.3, 0.95, 1.0))
	_door(room, &"lobby", &"kitchen", 0.0)
	add_child(room)


func _build_kitchen(room: WarpRoom) -> void:
	var e := _extent(room, -1.25, 1.25)
	var wall := Color(0.78, 0.74, 0.64)
	_shell(room, e, Color(0.55, 0.5, 0.44), wall, true, true)
	# The door sits in a short wall at the door line; behind it, a booth closes
	# off the space behind the door. Left and right of the booth: the alcove.
	var alcove := e.end.y
	_box(room, Vector3(DOOR.x + 2.0 * WALL_T, WALL_H - DOOR.y, WALL_T),
			Vector3(0.0, (WALL_H + DOOR.y) * 0.5, WALL_T * 0.5), wall)
	for side in [-1.0, 1.0]:
		var x: float = side * (DOOR.x * 0.5 + WALL_T * 0.5)
		_box(room, Vector3(WALL_T, WALL_H, alcove), Vector3(x, WALL_H * 0.5, alcove * 0.5), wall)
	_door_frame(room, -1.0)
	_label(room, "LOBBY", Vector3(0.0, 2.25, -0.01), 180.0, 0.004)
	# Main room (north): counter, fridge, table with a locked box.
	var wood := Color(0.45, 0.32, 0.2)
	_box(room, Vector3(2.0, 0.9, 0.6), Vector3(-0.4, 0.45, e.position.y + 0.3), Color(0.9, 0.9, 0.88))
	_box(room, Vector3(2.04, 0.04, 0.64), Vector3(-0.4, 0.92, e.position.y + 0.32), Color(0.25, 0.25, 0.27))
	_box(room, Vector3(0.7, 1.8, 0.65), Vector3(1.05, 0.9, e.position.y + 0.33), Color(0.85, 0.88, 0.9))
	_box(room, Vector3(1.1, 0.75, 0.75), Vector3(0.0, 0.375, -1.3), wood)
	_box(room, Vector3(0.3, 0.2, 0.2), Vector3(0.0, 0.85, -1.3), Color(0.8, 0.6, 0.1))
	_label(room, "Locked.\nThe key is in the alcove behind you.", Vector3(0.0, 1.25, -1.3), 0.0, 0.0022)
	_label(room, "KITCHEN (main part, long strides)", Vector3(0.0, 2.0, e.position.y + 0.04), 0.0, 0.003)
	# Alcove (south, beside the door): chairs on the west, coat rack and key on the east.
	for x in [-1.2, -0.8]:
		_box(room, Vector3(0.36, 0.9, 0.36), Vector3(x, 0.45, alcove * 0.5), Color(0.35, 0.4, 0.6))
	_box(room, Vector3(0.06, 1.7, 0.06), Vector3(1.2, 0.85, alcove * 0.5), wood)
	_box(room, Vector3(0.5, 0.04, 0.25), Vector3(0.85, 1.0, alcove - 0.13), wood)
	_box(room, Vector3(0.12, 0.04, 0.05), Vector3(0.85, 1.04, alcove - 0.13), Color(1.0, 0.8, 0.1))
	for x in [-1.0, 1.0]:
		_label(room, "ALCOVE (short strides)", Vector3(x, 1.9, alcove - 0.01), 180.0, 0.0022)
	_floor_lines(room, -1.25, 1.25, Color(1.0, 0.6, 0.2))
	_door(room, &"kitchen", &"lobby", PI)
	add_child(room)


## Floor and outer walls. north/south: build that wall.
func _shell(room: Room, e: Rect2, floor_c: Color, wall_c: Color, north: bool, south: bool) -> void:
	var c := e.get_center()
	_box(room, Vector3(e.size.x, 0.05, e.size.y), Vector3(c.x, -0.025, c.y), floor_c)
	for side in [-1.0, 1.0]:
		_box(room, Vector3(WALL_T, WALL_H, e.size.y),
				Vector3(side * (e.end.x + WALL_T * 0.5), WALL_H * 0.5, c.y), wall_c)
	if north:
		_box(room, Vector3(e.size.x + 2.0 * WALL_T, WALL_H, WALL_T),
				Vector3(c.x, WALL_H * 0.5, e.position.y - WALL_T * 0.5), wall_c)
	if south:
		_box(room, Vector3(e.size.x + 2.0 * WALL_T, WALL_H, WALL_T),
				Vector3(c.x, WALL_H * 0.5, e.end.y + WALL_T * 0.5), wall_c)


## The lobby's north wall at the door line, with an opening for the door.
func _door_wall(room: Room, e: Rect2, c: Color) -> void:
	var side_w := e.end.x - DOOR.x * 0.5
	for side in [-1.0, 1.0]:
		_box(room, Vector3(side_w, WALL_H, WALL_T),
				Vector3(side * (DOOR.x * 0.5 + side_w * 0.5), WALL_H * 0.5, -WALL_T * 0.5), c)
	_box(room, Vector3(DOOR.x, WALL_H - DOOR.y, WALL_T),
			Vector3(0.0, (WALL_H + DOOR.y) * 0.5, -WALL_T * 0.5), c)
	_door_frame(room, 1.0)


## Dark frame around the opening, on the side the room is (+1 south, -1 north).
func _door_frame(room: Room, side: float) -> void:
	var c := Color(0.2, 0.14, 0.1)
	var z := side * 0.02
	for s in [-1.0, 1.0]:
		_box(room, Vector3(0.05, DOOR.y, 0.04), Vector3(s * (DOOR.x * 0.5 + 0.025), DOOR.y * 0.5, z), c)
	_box(room, Vector3(DOOR.x + 0.1, 0.05, 0.04), Vector3(0.0, DOOR.y + 0.025, z), c)


func _door(room: Room, from: StringName, to: StringName, yaw: float) -> void:
	var p := PORTAL.new() as Portal
	p.name = "Door_" + String(to)
	p.from_room = from
	p.to_room = to
	p.opening_size = DOOR
	p.rotation.y = yaw
	room.add_child(p)


## Lines every 25 cm of real floor, drawn where they land in this room.
func _floor_lines(room: WarpRoom, z_from: float, z_to: float, c: Color) -> void:
	var m := ImmediateMesh.new()
	var half := PlayArea.SIZE.x * 0.5
	m.surface_begin(Mesh.PRIMITIVE_LINES)
	var steps := int(round((z_to - z_from) / 0.25))
	for i in steps + 1:
		var z := room.warp_z(z_from + i * 0.25)
		m.surface_add_vertex(Vector3(-half * room.gain_x, 0.005, z))
		m.surface_add_vertex(Vector3(half * room.gain_x, 0.005, z))
	for i in 11:
		var x := (-half + i * 0.25) * room.gain_x
		m.surface_add_vertex(Vector3(x, 0.005, room.warp_z(z_from)))
		m.surface_add_vertex(Vector3(x, 0.005, room.warp_z(z_to)))
	m.surface_end()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = c
	var mi := MeshInstance3D.new()
	mi.name = "RealFloorLines"
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	room.add_child(mi)
	_lines.append(mi)


func _box(parent: Node, size: Vector3, pos: Vector3, c: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


## Label3D faces +z; yaw turns it (180 = readable from the north).
func _label(parent: Node, text: String, pos: Vector3, yaw_deg: float, px: float) -> void:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.rotation_degrees.y = yaw_deg
	l.pixel_size = px
	l.font_size = 64
	l.outline_size = 12
	l.modulate = Color(1, 1, 1)
	parent.add_child(l)
