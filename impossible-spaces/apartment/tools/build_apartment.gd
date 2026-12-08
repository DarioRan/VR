extends SceneTree
## Generates the apartment room scenes (apartment/rooms/*.tscn). Owner: B (Narmeen).
## Run from the project folder:
##   godot --headless -s apartment/tools/build_apartment.gd
## The scenes are normal scenes: open and edit them in the editor afterwards
## (move furniture, swap in real models). Running this again overwrites them,
## so after hand edits, change the tables here too or stop using the builder.
##
## LAYOUT (real floor 2.5 x 2.5 m, +z is south, north = -z):
##   One door line on the real centre, z = 0, with three door slots at real
##   x = -0.83 (L), 0 (C), +0.83 (R). Every room uses gain 1.44 across (3.6 m
##   wide), so a slot is at the same virtual x (-1.2, 0, +1.2) in every room
##   and doors line up.
##   SOUTH rooms (lobby, both bathrooms): the real south half. Gain 2 at the door line,
##     down to 1 at the south wall: 1.25 m of real floor feels 1.9 m deep.
##   NORTH rooms (bedroom, kitchen, living room): the real north
##     half at gain 2 (2.5 m deep), plus an alcove in the real south half
##     beside the doors at gain 0.5 (0.8 m deep). A booth closes off the space
##     behind each door. You enter facing north with 1.25 m of real floor
##     ahead; things to fetch in the alcove make you turn round, and from the
##     alcove you have all 2.5 m of real floor ahead of you.
##   Going through a door always moves you between the halves, so there is
##   always real floor in front of you.
##   Bathrooms open off the bedroom and the living room (their second door).
##
## Boxes you could walk into (walls, furniture reaching below 0.5 m) get the meta
## "solid": WallFade darkens the view when your head goes into one.
##
## THREE LAYOUTS (Rebelo et al. 2025, same rooms, different connections), each
## with its own room scenes and a layout scene in apartment/layouts/:
##   PORTAL   apartment/rooms/           doors show the next room (portal preview).
##   CORRIDOR apartment/rooms_corridor/  same doors, but each leads into a short
##     vestibule; a U-shaped corridor joins the two vestibules. Doors close
##     behind you and rooms swap while both are shut (apartment/corridor/airlock.gd).
##   HUB      apartment/rooms_hub/       the lobby is a hub with 5 doors on its
##     north wall; every room lies in the real north half behind its own door and
##     is loaded while the door is closed (apartment/hub/hub_doors.gd).

const OUT_DIR := "res://apartment/rooms/"
const CORRIDOR_DIR := "res://apartment/rooms_corridor/"
const HUB_DIR := "res://apartment/rooms_hub/"
const LAYOUT_DIR := "res://apartment/layouts/"
enum Mode { PORTAL, CORRIDOR, HUB }
# Loaded at runtime: with -s this script compiles before the autoloads exist.
var WARP_ROOM: Script
var DOOR_SCRIPT: Script
var LINES_SCRIPT: Script
var FRAME_SCRIPT: Script
var SAFE_SCENE: PackedScene
var CLUE_SCRIPT: Script
var BUTTON_SCRIPT: Script
var APARTMENT_SCRIPT: Script
var LEAF_SCRIPT: Script
var AIRLOCK_SCRIPT: Script
var HUB_SCRIPT: Script
var _north_map: Node  # a WarpRoom with the north curve, for real -> virtual z

const GAIN_X := 1.44
const NORTH_Z := [Vector2(0.0, 2.0), Vector2(0.2, 0.5)]
const SOUTH_Z := [Vector2(0.0, 2.0), Vector2(1.25, 1.0)]
## CORRIDOR layout, north rooms and corridors: no squeeze in the real south half
## (gain 1, not 0.5). The booth then looks as deep as it is (1.35 m, not 0.78)
## with its side door in view, and the lane is longer. Same gain 2 north of the
## door line, so the south rooms' stubs still line up.
const CORRIDOR_NORTH_Z := [Vector2(0.0, 2.0), Vector2(0.2, 1.0)]
const SLOT_X := {&"L": -1.2, &"C": 0.0, &"R": 1.2}
const HALF_W := 1.8      # 1.44 * 1.25
const WALL_H := 2.7      # a bit taller: rooms feel less boxed in
const WALL_T := 0.06
const DOOR := Vector2(0.8, 2.1)

const NAMES := {
	&"lobby": "Lobby", &"bedroom": "Bedroom", &"kitchen": "Kitchen",
	&"living_room": "Living Room", &"main_bathroom": "Main Bathroom",
	&"bathroom": "Bathroom",
}

## CORRIDOR layout: one corridor per door pair, [id, south room, north room,
## door slot, side of the lane (+1 east of the door, -1 west)]. The south room's
## vestibule (stub) is in the real north half behind its door; the north room's
## vestibule is its booth (real south half). The lane runs beside both.
const CORRIDORS := [
	[&"corridor_bedroom", &"lobby", &"bedroom", &"L", 1.0],
	[&"corridor_kitchen", &"lobby", &"kitchen", &"C", 1.0],
	[&"corridor_living_room", &"lobby", &"living_room", &"R", -1.0],
	[&"corridor_main_bathroom", &"main_bathroom", &"bedroom", &"R", -1.0],
	[&"corridor_bathroom", &"bathroom", &"living_room", &"L", 1.0],
]
# Corridor geometry, real metres (+z south). Stub z -0.85..0, its side door
# z -0.75..-0.3; booth z 0..1.25, its side door z 0.05..0.95; lane z -0.85..1.0,
# 0.65 m wide. Virtual sizes follow from the stride curves.
const STUB_Z := -0.85
const STUB_DOOR := Vector2(-0.75, -0.3)
const BOOTH_DOOR := Vector2(0.05, 0.95)
const LANE_END_Z := 1.0
const LANE_W := 0.94     # virtual (0.65 m real)
const CORRIDOR_WALL := Color(0.62, 0.6, 0.56)
const CORRIDOR_FLOOR := Color(0.3, 0.28, 0.27)

## HUB layout: door x (virtual) of each room on the hub's north wall, 0.6 m wide.
const HUB_SLOTS := {&"bedroom": -1.4, &"main_bathroom": -0.7, &"kitchen": 0.0,
		&"bathroom": 0.7, &"living_room": 1.4}
const HUB_DOOR := Vector2(0.6, 2.1)
## HUB rooms have no alcove: the code note goes on the door wall, beside the
## door, with the red button's table in front. [note x, note y, button x].
const HUB_NOTES := {&"bedroom": [1.3, 1.3, 1.3], &"kitchen": [-1.0, 1.3, -1.0],
		&"living_room": [-0.4, 1.3, -0.4], &"main_bathroom": [0.3, 1.35, 0.3],
		&"bathroom": [-0.3, 1.35, -0.3]}

var _mats: Dictionary = {}
var _mode: Mode = Mode.PORTAL


func _initialize() -> void:
	WARP_ROOM = load("res://connectors/warp/warp_room.gd")
	DOOR_SCRIPT = load("res://apartment/apartment_door.gd")
	LINES_SCRIPT = load("res://connectors/warp/real_floor_lines.gd")
	FRAME_SCRIPT = load("res://lobby_prototype/portrait_frame.gd")
	SAFE_SCENE = load("res://extension/puzzles/office_safe/office_safe.tscn")
	CLUE_SCRIPT = load("res://extension/puzzles/office_safe/code_clue.gd")
	BUTTON_SCRIPT = load("res://apartment/reveal_button.gd")
	APARTMENT_SCRIPT = load("res://apartment/apartment.gd")
	LEAF_SCRIPT = load("res://apartment/door_leaf.gd")
	AIRLOCK_SCRIPT = load("res://apartment/corridor/airlock.gd")
	HUB_SCRIPT = load("res://apartment/hub/hub_doors.gd")
	_north_map = WARP_ROOM.new()
	_north_map.set(&"z_gains", PackedVector2Array(NORTH_Z))
	for dir in [OUT_DIR, CORRIDOR_DIR, HUB_DIR, LAYOUT_DIR]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))

	_mode = Mode.PORTAL
	var portal_rooms: Array[String] = []
	for spec in _rooms():
		var path: String = OUT_DIR + String(spec.id) + ".tscn"
		_save(_build(spec), path)
		portal_rooms.append(path)
	_save_layout(LAYOUT_DIR + "portal.tscn", 0, portal_rooms, [])

	_mode = Mode.CORRIDOR
	_north_map.set(&"z_gains", PackedVector2Array(CORRIDOR_NORTH_Z))
	var corridor_rooms: Array[String] = []
	for spec in _rooms():
		var path: String = CORRIDOR_DIR + String(spec.id) + ".tscn"
		_save(_build(spec), path)
		corridor_rooms.append(path)
	var airlocks: Array[Node] = []
	for c in CORRIDORS:
		var path: String = CORRIDOR_DIR + String(c[0]) + ".tscn"
		_save(_build_corridor(c), path)
		corridor_rooms.append(path)
		airlocks.append_array(_airlocks(c))
	_save_layout(LAYOUT_DIR + "corridor.tscn", 1, corridor_rooms, airlocks)

	_north_map.set(&"z_gains", PackedVector2Array(NORTH_Z))
	_mode = Mode.HUB
	var hub_rooms: Array[String] = []
	for spec in _rooms():
		var path: String = HUB_DIR + String(spec.id) + ".tscn"
		_save(_build_hub_room(spec), path)
		hub_rooms.append(path)
	_save_layout(LAYOUT_DIR + "hub.tscn", 2, hub_rooms, [_hub_doors()])

	_north_map.free()
	print("apartment rooms and layouts written")
	quit()


## Room table. Doors: slot -> room behind it. Furniture: [name, size, position, colour].
## Positions are virtual (metres in the room). North rooms: main part z -2.5..0,
## alcove z 0..0.775. South rooms: z 0..1.875. x -1.8..1.8. Keep 0.5 m clear in
## front of each door.
func _rooms() -> Array:
	var wood := Color(0.45, 0.32, 0.2)
	var dark := Color(0.22, 0.2, 0.2)
	var white := Color(0.92, 0.92, 0.9)
	var fabric := Color(0.35, 0.42, 0.6)
	return [
		{
			id = &"lobby", north = false, floor = Color(0.42, 0.36, 0.3), wall = Color(0.32, 0.5, 0.46),
			doors = {&"L": &"bedroom", &"C": &"kitchen", &"R": &"living_room"},
			furniture = [
				["Rug", Vector3(2.0, 0.01, 0.9), Vector3(0, 0.005, 0.95), Color(0.5, 0.2, 0.2)],
				["Bench", Vector3(1.2, 0.45, 0.4), Vector3(-1.1, 0.225, 1.6), wood],
				["CoatRack", Vector3(0.06, 1.7, 0.06), Vector3(1.5, 0.85, 1.6), wood],
				["Plant", Vector3(0.3, 1.0, 0.3), Vector3(-1.6, 0.5, 1.0), Color(0.2, 0.5, 0.25)],
				["FrameBacking", Vector3(1.12, 0.52, 0.06), Vector3(0, 1.35, 1.845), Color(0.55, 0.42, 0.2)],
				["Canvas", Vector3(1.02, 0.42, 0.02), Vector3(0, 1.35, 1.805), Color(0.9, 0.88, 0.82)],
			],
			labels = [
				["Bring one portrait piece from each room\nand put it in the frame.", Vector3(0, 1.85, 1.81), 180.0, 0.0016],
			],
			frame = Vector3(0, 1.35, 1.79),
		},
		{
			id = &"bedroom", north = true, floor = Color(0.5, 0.42, 0.36), wall = Color(0.7, 0.66, 0.78),
			doors = {&"L": &"lobby", &"R": &"main_bathroom"},
			safe = [Vector3(1.1, 0, -2.25), PI, "2718"],
			note = [Vector3(0, 1.3, 0.77), 180.0],
			button = Vector2(0, 0.575),
			furniture = [
				["Headboard", Vector3(1.7, 1.0, 0.08), Vector3(0, 0.5, -2.46), wood],
				["Bed", Vector3(1.6, 0.45, 2.0), Vector3(0, 0.225, -1.45), wood],
				["Blanket", Vector3(1.62, 0.06, 1.4), Vector3(0, 0.48, -1.15), fabric],
				["Pillow", Vector3(1.3, 0.12, 0.35), Vector3(0, 0.51, -2.2), white],
				["Wardrobe", Vector3(0.85, 2.0, 0.6), Vector3(-1.35, 1.0, -2.18), Color(0.38, 0.27, 0.17)],
				["Rug", Vector3(1.2, 0.01, 0.6), Vector3(0, 0.005, -0.25), Color(0.6, 0.55, 0.7)],
			],
			labels = [["BEDROOM", Vector3(0, 2.3, -2.45), 0.0, 0.002]],
		},
		{
			id = &"kitchen", north = true, floor = Color(0.55, 0.5, 0.44), wall = Color(0.78, 0.74, 0.64),
			doors = {&"C": &"lobby"},
			safe = [Vector3(1.45, 0, -2.25), PI, "4719"],
			note = [Vector3(-0.95, 1.3, 0.77), 180.0],
			button = Vector2(-0.95, 0.575),
			furniture = [
				["Counter", Vector3(2.9, 0.9, 0.6), Vector3(-0.35, 0.45, -2.2), white],
				["Worktop", Vector3(2.94, 0.04, 0.64), Vector3(-0.35, 0.92, -2.18), Color(0.25, 0.25, 0.27)],
				["Sink", Vector3(0.5, 0.02, 0.4), Vector3(-0.8, 0.95, -2.2), Color(0.7, 0.72, 0.75)],
				["Hob", Vector3(0.5, 0.02, 0.45), Vector3(0.4, 0.95, -2.2), Color(0.1, 0.1, 0.1)],
				["Fridge", Vector3(0.65, 1.85, 0.7), Vector3(1.47, 0.925, -0.85), Color(0.85, 0.88, 0.9)],
				["Table", Vector3(1.2, 0.75, 0.8), Vector3(-0.8, 0.375, -1.1), wood],
				["ChairW", Vector3(0.4, 0.9, 0.4), Vector3(-1.6, 0.45, -1.1), dark],
				["ChairN", Vector3(0.4, 0.9, 0.4), Vector3(-0.8, 0.45, -1.75), dark],
				["AlcoveChair", Vector3(0.4, 0.9, 0.4), Vector3(-1.55, 0.45, 0.5), fabric],
				["Shelf", Vector3(0.8, 0.04, 0.25), Vector3(1.1, 1.0, 0.64), wood],
				["CoatRack", Vector3(0.06, 1.7, 0.06), Vector3(1.55, 0.85, 0.4), wood],
			],
			labels = [["KITCHEN", Vector3(0, 2.3, -2.45), 0.0, 0.002]],
		},
		{
			id = &"living_room", north = true, floor = Color(0.46, 0.38, 0.3), wall = Color(0.62, 0.7, 0.62),
			doors = {&"R": &"lobby", &"L": &"bathroom"},
			safe = [Vector3(1.35, 0, -2.25), PI, "3141"],
			note = [Vector3(0, 1.3, 0.77), 180.0],
			button = Vector2(0, 0.575),
			furniture = [
				["TVStand", Vector3(1.6, 0.5, 0.45), Vector3(0, 0.25, -2.25), dark],
				["TV", Vector3(1.2, 0.7, 0.06), Vector3(0, 0.95, -2.36), Color(0.05, 0.05, 0.07)],
				["CoffeeTable", Vector3(1.0, 0.4, 0.5), Vector3(0, 0.2, -1.75), wood],
				["Sofa", Vector3(1.6, 0.8, 0.8), Vector3(0, 0.4, -1.05), Color(0.55, 0.3, 0.25)],
				["Bookshelf", Vector3(0.4, 1.8, 1.2), Vector3(-1.6, 0.9, -1.8), wood],
			],
			labels = [["LIVING ROOM", Vector3(0, 2.3, -2.45), 0.0, 0.002]],
		},
		{
			# South room, entered from the bedroom's R door. Door at R: keep x 0.7..1.7, z 0..0.5 clear.
			id = &"main_bathroom", north = false, floor = Color(0.75, 0.75, 0.72), wall = Color(0.6, 0.75, 0.8),
			doors = {&"R": &"bedroom"},
			safe = [Vector3(0.55, 0, 1.65), 0.0, "1618"],
			note = [Vector3(0.3, 1.35, 0.0), 0.0],
			button = Vector2(0.3, 0.22),
			furniture = [
				["Bathtub", Vector3(1.7, 0.55, 0.8), Vector3(-0.8, 0.275, 1.45), white],
				["Toilet", Vector3(0.65, 0.45, 0.4), Vector3(-1.45, 0.225, 0.5), white],
				["Cistern", Vector3(0.2, 0.4, 0.4), Vector3(-1.7, 0.6, 0.5), white],
				["SinkCabinet", Vector3(0.5, 0.85, 0.9), Vector3(1.55, 0.425, 1.4), wood],
				["Mirror", Vector3(0.04, 0.7, 0.6), Vector3(1.77, 1.5, 1.4), Color(0.75, 0.85, 0.9)],
				["BathMat", Vector3(0.8, 0.01, 0.5), Vector3(-0.8, 0.005, 0.8), Color(0.9, 0.5, 0.5)],
			],
			labels = [["MAIN BATHROOM", Vector3(0, 2.3, 1.84), 180.0, 0.002]],
		},
		{
			# South room, entered from the living room's L door. Door at L: keep x -1.7..-0.7, z 0..0.5 clear.
			id = &"bathroom", north = false, floor = Color(0.72, 0.74, 0.76), wall = Color(0.75, 0.82, 0.78),
			doors = {&"L": &"living_room"},
			safe = [Vector3(-0.7, 0, 1.65), 0.0, "5772"],
			note = [Vector3(-0.3, 1.35, 0.0), 0.0],
			button = Vector2(-0.3, 0.22),
			furniture = [
				["Shower", Vector3(0.9, 2.0, 0.9), Vector3(1.3, 1.0, 1.4), Color(0.6, 0.75, 0.85)],
				["Toilet", Vector3(0.4, 0.45, 0.65), Vector3(0.3, 0.225, 1.5), white],
				["Cistern", Vector3(0.4, 0.4, 0.2), Vector3(0.3, 0.6, 1.78), white],
				["SinkCabinet", Vector3(0.5, 0.85, 0.9), Vector3(-1.55, 0.425, 1.4), white],
				["Mirror", Vector3(0.04, 0.7, 0.6), Vector3(-1.77, 1.5, 1.4), Color(0.75, 0.85, 0.9)],
				["Washer", Vector3(0.6, 0.85, 0.6), Vector3(1.45, 0.425, 0.45), white],
			],
			labels = [["BATHROOM", Vector3(0, 2.3, 1.84), 180.0, 0.002]],
		},
	]


func _build(spec: Dictionary) -> Node3D:
	var room: Node3D = WARP_ROOM.new()
	room.name = String(spec.id)
	room.set(&"room_id", spec.id)
	room.set(&"display_name", NAMES[spec.id])
	room.set(&"gain_x", GAIN_X)
	var north: bool = spec.north
	var north_z := CORRIDOR_NORTH_Z if _mode == Mode.CORRIDOR else NORTH_Z
	room.set(&"z_gains", PackedVector2Array(north_z if north else SOUTH_Z))
	# Real floor used: north rooms all of it (main + alcove), south rooms the south half.
	var z_real := Vector2(-1.25, 1.25) if north else Vector2(0.0, 1.25)
	var z0: float = room.call(&"warp_z", z_real.x)
	var z1: float = room.call(&"warp_z", z_real.y)
	room.set(&"floor_size", Vector2(2.0 * HALF_W, z1 - z0))

	var spawn := Marker3D.new()
	spawn.name = "Spawn"
	_add(room, spawn)
	_box(room, "Floor", Vector3(2.0 * HALF_W, 0.05, z1 - z0), Vector3(0, -0.025, (z0 + z1) * 0.5), spec.floor, false)
	for s: float in [-1.0, 1.0]:
		_box(room, "WallE" if s > 0 else "WallW", Vector3(WALL_T, WALL_H, z1 - z0),
				Vector3(s * (HALF_W + WALL_T * 0.5), WALL_H * 0.5, (z0 + z1) * 0.5), spec.wall)
	if north:
		_box(room, "WallN", Vector3(2.0 * HALF_W + 2.0 * WALL_T, WALL_H, WALL_T),
				Vector3(0, WALL_H * 0.5, z0 - WALL_T * 0.5), spec.wall)
	_box(room, "WallS", Vector3(2.0 * HALF_W + 2.0 * WALL_T, WALL_H, WALL_T),
			Vector3(0, WALL_H * 0.5, z1 + WALL_T * 0.5), spec.wall)

	var doors: Dictionary = spec.doors
	var corridor := _mode == Mode.CORRIDOR
	if north:
		for slot in doors:
			var side := _lane_side(spec.id, slot) if corridor else 0.0
			_booth(room, SLOT_X[slot], z1, spec.wall, side)
	else:
		var xs: Array[float] = []
		for slot in doors:
			xs.append(SLOT_X[slot])
		_door_wall(room, xs, DOOR.x, spec.wall)
		if corridor:
			for slot in doors:
				_stub(room, SLOT_X[slot], _lane_side(spec.id, slot), spec.wall, spec.floor)
	for slot in doors:
		_door(room, spec.id, doors[slot], SLOT_X[slot], north, not corridor)

	for f in spec.furniture:
		_box(room, f[0], f[1], f[2], f[3])
	for l in spec.get("labels", []):
		_label(room, l[0], l[1], l[2], l[3])
	if spec.has("piece"):
		var slot := Marker3D.new()
		slot.name = "PieceSlot"
		slot.position = spec.piece
		_add(room, slot)
	if spec.has("safe"):
		_safe(room, spec.id, spec.safe, spec.note)
	if spec.has("button"):
		_button(room, spec.button)
	if spec.has("frame"):
		var frame := Node3D.new()
		frame.name = "PortraitFrame"
		frame.set_script(FRAME_SCRIPT)
		frame.position = spec.frame
		frame.rotation.y = PI
		frame.add_to_group(&"portrait_frame", true)
		_add(room, frame)

	var lines := MeshInstance3D.new()
	lines.name = "RealFloorLines"
	lines.set_script(LINES_SCRIPT)
	lines.set(&"z_from", z_real.x)
	lines.set(&"z_to", z_real.y)
	lines.set(&"color", Color(1.0, 0.6, 0.2) if north else Color(0.3, 0.95, 1.0))
	_add(room, lines)
	_set_owner(room, room)
	return room


## North rooms: a booth closes off the space behind a door (the real south half
## at that slot), so the door sits in a short wall with the alcove beside it.
## CORRIDOR layout (side != 0): the booth is the corridor's vestibule and gets a
## side door on that side (the corridor's lane lies beyond it).
func _booth(room: Node3D, x: float, depth: float, c: Color, side: float = 0.0) -> void:
	var tag := _slot_name(x)
	for s: float in [-1.0, 1.0]:
		var wx := x + s * (DOOR.x * 0.5 + WALL_T * 0.5)
		var wname := "Booth%s%s" % [tag, "E" if s > 0 else "W"]
		if side != 0.0 and s == side:
			var d := Vector2(_vz(BOOTH_DOOR.x), _vz(BOOTH_DOOR.y))
			_wall_z_open(room, wname, wx, 0.0, depth, d, c)
			# Readable from inside the booth: the way on is through this side.
			_label(room, "CORRIDOR", Vector3(wx - s * 0.04, 2.35, (d.x + d.y) * 0.5), -90.0 * s, 0.0012)
		else:
			_box(room, wname, Vector3(WALL_T, WALL_H, depth),
					Vector3(wx, WALL_H * 0.5, depth * 0.5), c)
	_box(room, "Booth%sTop" % tag, Vector3(DOOR.x + 2.0 * WALL_T, WALL_H - DOOR.y, WALL_T),
			Vector3(x, (WALL_H + DOOR.y) * 0.5, WALL_T * 0.5), c)
	# A booth next to a side wall: fill the thin gap to the wall.
	var outer := absf(x) + DOOR.x * 0.5 + WALL_T
	if outer < HALF_W and HALF_W - outer < 0.3:
		var w := HALF_W - outer
		_box(room, "Booth%sFill" % tag, Vector3(w, WALL_H, depth),
				Vector3(signf(x) * (outer + w * 0.5), WALL_H * 0.5, depth * 0.5), c)


## South rooms: a wall along the door line with an opening per door.
## xs = door centres (virtual x), width = doorway width. z_center: the wall's
## centre line (default: just north of the door line).
func _door_wall(room: Node3D, xs: Array[float], width: float, c: Color,
		z_center: float = -WALL_T * 0.5, prefix: String = "DoorWall") -> void:
	var cuts := xs.duplicate()
	cuts.sort()
	var x := -HALF_W
	var i := 0
	for d: float in cuts:
		var left: float = d - width * 0.5
		if left - x > 0.001:
			_box(room, "%s%d" % [prefix, i], Vector3(left - x, WALL_H, WALL_T),
					Vector3((x + left) * 0.5, WALL_H * 0.5, z_center), c)
			i += 1
		_box(room, "%s%sTop" % [prefix, _slot_name(d) if width >= DOOR.x else str(i)],
				Vector3(width, WALL_H - DOOR.y, WALL_T),
				Vector3(d, (WALL_H + DOOR.y) * 0.5, z_center), c)
		x = d + width * 0.5
	_box(room, "%s%d" % [prefix, i], Vector3(HALF_W - x, WALL_H, WALL_T),
			Vector3((x + HALF_W) * 0.5, WALL_H * 0.5, z_center), c)


## Door portal (portal = true) + frame + sign on the room's side. North rooms face north.
## Without the portal it is a plain doorway (CORRIDOR layout: its door leaf
## belongs to the corridor's airlock in the layout scene).
func _door(room: Node3D, from: StringName, to: StringName, x: float, north: bool, portal: bool = true) -> void:
	var tag := _slot_name(x)
	if portal:
		var door := Node3D.new()
		door.name = "Door%s_%s" % [tag, to]
		door.set_script(DOOR_SCRIPT)
		door.set(&"from_room", from)
		door.set(&"to_room", to)
		door.set(&"opening_size", DOOR)
		door.position = Vector3(x, 0, 0)
		door.rotation.y = PI if north else 0.0
		_add(room, door)
	var side := -1.0 if north else 1.0  # the room's side of the door line
	var frame_c := Color(0.2, 0.14, 0.1)
	for s: float in [-1.0, 1.0]:
		_box(room, "Door%sPost%s" % [tag, "E" if s > 0 else "W"], Vector3(0.05, DOOR.y, 0.04),
				Vector3(x + s * (DOOR.x * 0.5 + 0.025), DOOR.y * 0.5, side * 0.02), frame_c, false)
	_box(room, "Door%sHead" % tag, Vector3(DOOR.x + 0.1, 0.05, 0.04),
			Vector3(x, DOOR.y + 0.025, side * 0.02), frame_c)
	_label(room, NAMES[to].to_upper(), Vector3(x, 2.3, side * 0.04), 180.0 if north else 0.0, 0.0016)


func _slot_name(x: float) -> String:
	return "L" if x < -0.1 else ("R" if x > 0.1 else "C")


func _box(parent: Node, name: String, size: Vector3, pos: Vector3, c: Color, solid: Variant = null) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _mat(c)
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.position = pos
	# Solid unless told otherwise: anything tall enough that reaches below 0.5 m.
	if solid == null:
		solid = size.y >= 0.3 and pos.y - size.y * 0.5 < 0.5
	if solid:
		mi.set_meta(&"solid", true)
	_add(parent, mi)
	return mi


func _mat(c: Color) -> StandardMaterial3D:
	var key := c.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		_mats[key] = m
	return _mats[key]


## Label3D faces +z; yaw 180 makes it readable from the north.
func _label(parent: Node, text: String, pos: Vector3, yaw_deg: float, px: float) -> void:
	var l := Label3D.new()
	l.name = "Sign_" + text.get_slice("\n", 0).replace(" ", "_").left(20)
	l.text = text
	l.position = pos
	l.rotation_degrees.y = yaw_deg
	l.pixel_size = px
	l.font_size = 64
	l.outline_size = 12
	_add(parent, l)


func _add(parent: Node, child: Node) -> void:
	parent.add_child(child, true)


func _set_owner(node: Node, owner_node: Node) -> void:
	for c in node.get_children():
		c.owner = owner_node
		if c.scene_file_path.is_empty():  # an instanced scene keeps its own children
			_set_owner(c, owner_node)


func _save(room: Node, path: String) -> void:
	var packed := PackedScene.new()
	var err := packed.pack(room)
	if err != OK:
		push_error("pack failed for %s: %d" % [path, err])
		return
	err = ResourceSaver.save(packed, path)
	print("  ", path, " -> ", "ok" if err == OK else "error %d" % err)
	room.free()


## Dario's safe (extension/puzzles/office_safe) with this room's portrait piece
## inside (its PieceSlot), and a paper note with the code on a wall the visitor
## has their back to on entering: the alcove in north rooms, the door wall in
## south rooms. safe = [position, yaw, code], note = [position, yaw].
func _safe(room: Node3D, id: StringName, safe_spec: Array, note_spec: Array) -> void:
	var safe: Node3D = SAFE_SCENE.instantiate()
	safe.name = "Safe"
	# On a stand, so the keypad (1.1 m) and display (1.3 m) suit a standing
	# person of about 150 cm. The piece inside is at about 0.6 m.
	var stand_h := 0.4
	var base: Vector3 = safe_spec[0]
	_box(room, "SafeStand", Vector3(0.46, stand_h, 0.46), base + Vector3(0, stand_h * 0.5, 0), Color(0.3, 0.28, 0.26))
	safe.position = base + Vector3(0, stand_h, 0)
	safe.rotation.y = safe_spec[1]
	safe.set(&"code", safe_spec[2])
	safe.set(&"puzzle_id", "safe_" + String(id))
	safe.set(&"flag", StringName("safe_open_" + String(id)))
	_add(room, safe)
	var pos: Vector3 = note_spec[0]
	var yaw: float = note_spec[1]
	var facing := Basis.from_euler(Vector3(0, deg_to_rad(yaw), 0)) * Vector3(0, 0, 1)
	var paper := _box(room, "CodeNotePaper", Vector3(0.3, 0.22, 0.01),
			pos + facing * 0.006, Color(0.96, 0.94, 0.86), false)
	paper.rotation_degrees.y = yaw
	paper.visible = false  # shown by the red button
	var clue := Label3D.new()
	clue.name = "CodeNote"
	clue.set_script(CLUE_SCRIPT)
	clue.set(&"safe", safe)
	clue.position = pos + facing * 0.013
	clue.rotation_degrees.y = yaw
	clue.pixel_size = 0.0012
	clue.font_size = 64
	clue.outline_size = 0
	clue.modulate = Color(0.12, 0.1, 0.1)
	clue.text = "SAFE"
	clue.visible = false  # shown by the red button
	_add(room, clue)


## A small table with a red button. Pressing it shows the code note on the wall
## in front (the note starts hidden), so the code is not readable from afar.
## pos = table position (x, z) on the floor.
func _button(room: Node3D, pos: Vector2) -> void:
	const TABLE := Vector3(0.6, 0.75, 0.4)
	_box(room, "ButtonTable", TABLE, Vector3(pos.x, TABLE.y * 0.5, pos.y), Color(0.42, 0.3, 0.2))
	var button := Node3D.new()
	button.name = "RevealButton"
	button.set_script(BUTTON_SCRIPT)
	button.position = Vector3(pos.x, TABLE.y, pos.y)
	var paths: Array[NodePath] = [NodePath("../CodeNote"), NodePath("../CodeNotePaper")]
	button.set(&"reveal", paths)  # must be a typed array, or it is silently dropped
	_add(room, button)


# ---------------------------------------------------------------- CORRIDOR layout

## Real z -> virtual z on the north curve. All corridor geometry uses it: north
## of the door line every room has gain 2, south of it the booths (north rooms)
## and corridors share the north curve, so vestibules line up in every scene.
func _vz(z_real: float) -> float:
	return _north_map.call(&"warp_z", z_real)


## The lane side (+1 / -1) of the corridor behind the door of room_id at slot.
func _lane_side(room_id: StringName, slot: StringName) -> float:
	for c in CORRIDORS:
		if c[3] == slot and (c[1] == room_id or c[2] == room_id):
			return c[4]
	push_error("no corridor for %s %s" % [room_id, slot])
	return 1.0


## A wall along z at x, from z0 to z1 (virtual), with a doorway from d.x to d.y.
func _wall_z_open(parent: Node, wname: String, x: float, z0: float, z1: float, d: Vector2, c: Color) -> void:
	if d.x - z0 > 0.001:
		_box(parent, wname + "A", Vector3(WALL_T, WALL_H, d.x - z0), Vector3(x, WALL_H * 0.5, (z0 + d.x) * 0.5), c)
	if z1 - d.y > 0.001:
		_box(parent, wname + "B", Vector3(WALL_T, WALL_H, z1 - d.y), Vector3(x, WALL_H * 0.5, (d.y + z1) * 0.5), c)
	_box(parent, wname + "Top", Vector3(WALL_T, WALL_H - DOOR.y, d.y - d.x),
			Vector3(x, (WALL_H + DOOR.y) * 0.5, (d.x + d.y) * 0.5), c)


## A wall along x at z, from x0 to x1 (virtual).
func _wall_x(parent: Node, wname: String, z: float, x0: float, x1: float, c: Color) -> void:
	var a := minf(x0, x1)
	var b := maxf(x0, x1)
	_box(parent, wname, Vector3(b - a, WALL_H, WALL_T), Vector3((a + b) * 0.5, WALL_H * 0.5, z), c)


## Lines of a corridor at slot x (virtual): a = the vestibule's side wall with
## the side door, b = its other side wall, c = the lane's outer wall.
func _lines(x: float, side: float) -> Dictionary:
	var a := x + side * (DOOR.x * 0.5 + WALL_T * 0.5)
	return {"a": a, "b": x - side * (DOOR.x * 0.5 + WALL_T * 0.5), "c": a + side * LANE_W}


## South rooms (CORRIDOR layout): the vestibule behind a door, in the real north
## half. Its side door (on `side`) leads into the corridor's lane.
func _stub(room: Node3D, x: float, side: float, c: Color, floor_c: Color) -> void:
	var tag := _slot_name(x)
	var l := _lines(x, side)
	var z0 := _vz(STUB_Z)
	var sd := Vector2(_vz(STUB_DOOR.x), _vz(STUB_DOOR.y))
	_wall_z_open(room, "Stub%sDoorWall" % tag, l.a, z0, 0.0, sd, c)
	_label(room, "CORRIDOR", Vector3(l.a - side * 0.04, 2.35, (sd.x + sd.y) * 0.5), -90.0 * side, 0.0012)
	_box(room, "Stub%sWall" % tag, Vector3(WALL_T, WALL_H, -z0), Vector3(l.b, WALL_H * 0.5, z0 * 0.5), c)
	_wall_x(room, "Stub%sEnd" % tag, z0 - WALL_T * 0.5, l.b - side * WALL_T * 0.5, l.a + side * WALL_T * 0.5, c)
	_box(room, "FloorStub%s" % tag, Vector3(DOOR.x, 0.05, -z0), Vector3(x, -0.025, z0 * 0.5), floor_c, false)


## A corridor scene: stub + lane + booth, on the north curve.
func _build_corridor(c: Array) -> Node3D:
	var id: StringName = c[0]
	var south: StringName = c[1]
	var north: StringName = c[2]
	var x: float = SLOT_X[c[3]]
	var side: float = c[4]
	var room: Node3D = WARP_ROOM.new()
	room.name = String(id)
	room.set(&"room_id", id)
	room.set(&"display_name", "Corridor (%s - %s)" % [NAMES[south], NAMES[north]])
	room.set(&"gain_x", GAIN_X)
	room.set(&"z_gains", PackedVector2Array(CORRIDOR_NORTH_Z))
	var spawn := Marker3D.new()
	spawn.name = "Spawn"
	_add(room, spawn)
	var l := _lines(x, side)
	var w := CORRIDOR_WALL
	var z0 := _vz(STUB_Z)
	var zb := _vz(1.25)          # booth end (the north room's south wall)
	var zl := _vz(LANE_END_Z)
	room.set(&"floor_size", Vector2(LANE_W + DOOR.x, zb - z0))
	# Stub (the south room's vestibule) and booth (the north room's), side doors on line a
	_wall_z_open(room, "StubDoorWall", l.a, z0, 0.0, Vector2(_vz(STUB_DOOR.x), _vz(STUB_DOOR.y)), w)
	_wall_z_open(room, "BoothDoorWall", l.a, 0.0, zb, Vector2(_vz(BOOTH_DOOR.x), _vz(BOOTH_DOOR.y)), w)
	# Outer side of stub and booth: one wall across the door line
	_box(room, "VestibuleWall", Vector3(WALL_T, WALL_H, zb - z0), Vector3(l.b, WALL_H * 0.5, (z0 + zb) * 0.5), w)
	# Lane outer wall, the north end (over stub and lane), the lane end, the booth end
	_box(room, "LaneWall", Vector3(WALL_T, WALL_H, zl - z0), Vector3(l.c, WALL_H * 0.5, (z0 + zl) * 0.5), w)
	_wall_x(room, "NorthEnd", z0 - WALL_T * 0.5, l.b - side * WALL_T * 0.5, l.c + side * WALL_T * 0.5, w)
	_wall_x(room, "LaneEnd", zl + WALL_T * 0.5, l.a, l.c + side * WALL_T * 0.5, w)
	_wall_x(room, "BoothEnd", zb + WALL_T * 0.5, l.b - side * WALL_T * 0.5, l.a + side * WALL_T * 0.5, w)
	# Above the doorway between stub and booth (both door leaves are shut here)
	_box(room, "DoorTop", Vector3(DOOR.x, WALL_H - DOOR.y, WALL_T), Vector3(x, (WALL_H + DOOR.y) * 0.5, 0.0), w)
	# Floors
	var lane_x := (float(l.a) + float(l.c)) * 0.5
	_box(room, "FloorStub", Vector3(DOOR.x, 0.05, -z0), Vector3(x, -0.025, z0 * 0.5), CORRIDOR_FLOOR, false)
	_box(room, "FloorBooth", Vector3(DOOR.x, 0.05, zb), Vector3(x, -0.025, zb * 0.5), CORRIDOR_FLOOR, false)
	_box(room, "FloorLane", Vector3(absf(float(l.c) - float(l.a)), 0.05, zl - z0),
			Vector3(lane_x, -0.025, (z0 + zl) * 0.5), CORRIDOR_FLOOR, false)
	# Signs over the two side doors, readable from the lane
	var yaw := 90.0 if side > 0 else -90.0
	_label(room, NAMES[south].to_upper(), Vector3(l.a + side * 0.04, 2.35, _vz((STUB_DOOR.x + STUB_DOOR.y) * 0.5)), yaw, 0.0014)
	_label(room, NAMES[north].to_upper(), Vector3(l.a + side * 0.04, 2.35, _vz(0.5)), yaw, 0.0014)
	_set_owner(room, room)
	return room


## A door leaf (door_leaf.gd) at a doorway. yaw 90: the leaf lies along z.
func _leaf(lname: String, pos: Vector3, width: float, yaw_deg: float) -> Node3D:
	var leaf := Node3D.new()
	leaf.name = lname
	leaf.set_script(LEAF_SCRIPT)
	leaf.set(&"size", Vector2(width, DOOR.y))
	leaf.position = pos
	leaf.rotation_degrees.y = yaw_deg
	return leaf


## The two airlocks of a corridor (stub end and booth end), each with its two leaves.
func _airlocks(c: Array) -> Array[Node]:
	var x: float = SLOT_X[c[3]]
	var side: float = c[4]
	var l := _lines(x, side)
	var real_x := Vector2((x - DOOR.x * 0.5) / GAIN_X, DOOR.x / GAIN_X)  # left edge, width
	var stub: Node3D = AIRLOCK_SCRIPT.new()
	stub.name = "Airlock_%s_%s" % [c[1], c[0]]
	stub.set(&"from_room", c[1])
	stub.set(&"to_room", c[0])
	stub.set(&"zone", Rect2(real_x.x, STUB_Z, real_x.y, -STUB_Z))
	stub.set(&"depth_sign", -1.0)
	stub.set(&"room_depth", 0.18)
	stub.set(&"corridor_depth", 0.4)
	stub.add_child(_leaf("Outer", Vector3(x, 0, -WALL_T * 0.5), DOOR.x, 0.0), true)
	var sd := Vector2(_vz(STUB_DOOR.x), _vz(STUB_DOOR.y))
	stub.add_child(_leaf("Inner", Vector3(l.a, 0, (sd.x + sd.y) * 0.5), sd.y - sd.x, 90.0), true)
	var booth: Node3D = AIRLOCK_SCRIPT.new()
	booth.name = "Airlock_%s_%s" % [c[2], c[0]]
	booth.set(&"from_room", c[2])
	booth.set(&"to_room", c[0])
	booth.set(&"zone", Rect2(real_x.x, 0.0, real_x.y, 1.25))
	booth.set(&"depth_sign", 1.0)
	booth.set(&"room_depth", 0.25)
	booth.set(&"corridor_depth", 0.4)
	booth.add_child(_leaf("Outer", Vector3(x, 0, WALL_T * 0.5), DOOR.x, 0.0), true)
	var bd := Vector2(_vz(BOOTH_DOOR.x), _vz(BOOTH_DOOR.y))
	booth.add_child(_leaf("Inner", Vector3(l.a, 0, (bd.x + bd.y) * 0.5), bd.y - bd.x, 90.0), true)
	return [stub, booth]


# --------------------------------------------------------------------- HUB layout

## HUB layout rooms. The lobby becomes the hub (real south half, 5 doors); every
## other room is a real-north-half room behind its hub door, on the south curve
## (gain 2 north of the door line, like the hub's own curve, so the hub and the
## open room line up). South rooms (bathrooms) are mirrored into the north half.
func _build_hub_room(spec: Dictionary) -> Node3D:
	var id: StringName = spec.id
	var room: Node3D = WARP_ROOM.new()
	room.name = String(id)
	room.set(&"room_id", id)
	room.set(&"gain_x", GAIN_X)
	room.set(&"z_gains", PackedVector2Array(SOUTH_Z))
	var spawn := Marker3D.new()
	spawn.name = "Spawn"
	_add(room, spawn)
	var depth := 2.0 * 1.25   # gain 2 over the real north half
	if id == &"lobby":
		room.set(&"display_name", "Hub (lobby)")
		var z1: float = room.call(&"warp_z", 1.25)
		room.set(&"floor_size", Vector2(2.0 * HALF_W, z1))
		_box(room, "Floor", Vector3(2.0 * HALF_W, 0.05, z1), Vector3(0, -0.025, z1 * 0.5), spec.floor, false)
		for s: float in [-1.0, 1.0]:
			_box(room, "WallE" if s > 0 else "WallW", Vector3(WALL_T, WALL_H, z1),
					Vector3(s * (HALF_W + WALL_T * 0.5), WALL_H * 0.5, z1 * 0.5), spec.wall)
		_box(room, "WallS", Vector3(2.0 * HALF_W + 2.0 * WALL_T, WALL_H, WALL_T),
				Vector3(0, WALL_H * 0.5, z1 + WALL_T * 0.5), spec.wall)
		var xs: Array[float] = []
		for r in HUB_SLOTS:
			xs.append(HUB_SLOTS[r])
		_door_wall(room, xs, HUB_DOOR.x, spec.wall)
		for r in HUB_SLOTS:
			_hub_frame(room, HUB_SLOTS[r], 1.0, NAMES[r].to_upper())
		for f in spec.furniture:
			_box(room, f[0], f[1], f[2], f[3])
		for lb in spec.get("labels", []):
			_label(room, lb[0], lb[1], lb[2], lb[3])
		var frame := Node3D.new()
		frame.name = "PortraitFrame"
		frame.set_script(FRAME_SCRIPT)
		frame.position = spec.frame
		frame.rotation.y = PI
		frame.add_to_group(&"portrait_frame", true)
		_add(room, frame)
		_floor_lines(room, 0.0, 1.25, false)
		_set_owner(room, room)
		return room
	room.set(&"display_name", NAMES[id])
	room.set(&"floor_size", Vector2(2.0 * HALF_W, depth))
	var mirror: bool = not spec.north
	_box(room, "Floor", Vector3(2.0 * HALF_W, 0.05, depth), Vector3(0, -0.025, -depth * 0.5), spec.floor, false)
	for s: float in [-1.0, 1.0]:
		_box(room, "WallE" if s > 0 else "WallW", Vector3(WALL_T, WALL_H, depth),
				Vector3(s * (HALF_W + WALL_T * 0.5), WALL_H * 0.5, -depth * 0.5), spec.wall)
	_box(room, "WallN", Vector3(2.0 * HALF_W + 2.0 * WALL_T, WALL_H, WALL_T),
			Vector3(0, WALL_H * 0.5, -depth - WALL_T * 0.5), spec.wall)
	# The room's own door wall, just north of the hub's (which holds the leaf).
	var x: float = HUB_SLOTS[id]
	var xs: Array[float] = [x]
	_door_wall(room, xs, HUB_DOOR.x, spec.wall, -WALL_T * 1.5, "RoomDoorWall")
	_hub_frame(room, x, -1.0, "HUB")
	for f in spec.furniture:
		var p: Vector3 = f[2]
		if mirror:
			p.z = -p.z
		elif p.z > 0.0:
			continue  # alcove furniture: no alcove in the hub layout
		_box(room, f[0], f[1], p, f[3])
	_label(room, NAMES[id].to_upper(), Vector3(0, 2.3, -depth + 0.05), 0.0, 0.002)
	var safe: Array = spec.safe.duplicate()
	if mirror:
		var sp: Vector3 = safe[0]
		safe[0] = Vector3(sp.x, sp.y, -sp.z)
		safe[1] = PI - float(safe[1])
	var n: Array = HUB_NOTES[id]
	# Note on the door wall facing into the room; red button table in front of it.
	_safe(room, id, safe, [Vector3(n[0], n[1], -WALL_T * 2.0), 180.0])
	_button(room, Vector2(n[2], -0.42))
	_floor_lines(room, -1.25, 0.0, true)
	_set_owner(room, room)
	return room


## Frame posts, head and a sign for a hub doorway. side +1: the hub's side
## (south), -1: the room's side (north).
func _hub_frame(room: Node3D, x: float, side: float, text: String) -> void:
	var tag := str(snappedi(x * 10.0, 1))
	var frame_c := Color(0.2, 0.14, 0.1)
	var z := side * 0.02 + (0.0 if side > 0 else -WALL_T * 2.0)
	for s: float in [-1.0, 1.0]:
		_box(room, "HubDoor%sPost%s" % [tag, "E" if s > 0 else "W"], Vector3(0.05, HUB_DOOR.y, 0.04),
				Vector3(x + s * (HUB_DOOR.x * 0.5 + 0.025), HUB_DOOR.y * 0.5, z), frame_c, false)
	_box(room, "HubDoor%sHead" % tag, Vector3(HUB_DOOR.x + 0.1, 0.05, 0.04),
			Vector3(x, HUB_DOOR.y + 0.025, z), frame_c)
	_label(room, text, Vector3(x, 2.3, z + side * 0.03), 0.0 if side > 0 else 180.0, 0.0011)


func _floor_lines(room: Node3D, z_from: float, z_to: float, north: bool) -> void:
	var lines := MeshInstance3D.new()
	lines.name = "RealFloorLines"
	lines.set_script(LINES_SCRIPT)
	lines.set(&"z_from", z_from)
	lines.set(&"z_to", z_to)
	lines.set(&"color", Color(1.0, 0.6, 0.2) if north else Color(0.3, 0.95, 1.0))
	_add(room, lines)


## The hub's door controller with one leaf per room.
func _hub_doors() -> Node3D:
	var hub: Node3D = HUB_SCRIPT.new()
	hub.name = "HubDoors"
	var ids: Array[StringName] = []
	var xs := PackedFloat32Array()
	var i := 0
	for r in HUB_SLOTS:
		ids.append(r)
		xs.append(HUB_SLOTS[r] / GAIN_X)
		hub.add_child(_leaf("Door%d" % i, Vector3(HUB_SLOTS[r], 0, -WALL_T * 0.5), HUB_DOOR.x, 0.0), true)
		i += 1
	hub.set(&"rooms", ids)
	hub.set(&"door_x", xs)
	hub.set(&"half_width", HUB_DOOR.x * 0.5 / GAIN_X)
	return hub


# ------------------------------------------------------------------ layout scenes

## A layout scene: the apartment script, the room scenes as instances under
## Rooms, and the connectors (airlocks, hub doors) under Connectors.
func _save_layout(path: String, technique: int, room_paths: Array[String], connectors: Array) -> void:
	var root := Node3D.new()
	root.name = ["PortalApartment", "CorridorApartment", "HubApartment"][technique]
	root.set_script(APARTMENT_SCRIPT)
	root.set(&"technique", technique)
	var rooms := Node3D.new()
	rooms.name = "Rooms"
	root.add_child(rooms)
	rooms.owner = root
	for p in room_paths:
		var packed := ResourceLoader.load(p, "", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
		var inst := packed.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		rooms.add_child(inst, true)
		inst.owner = root
	if not connectors.is_empty():
		var holder := Node3D.new()
		holder.name = "Connectors"
		root.add_child(holder)
		holder.owner = root
		for c: Node in connectors:
			holder.add_child(c, true)
			c.owner = root
			for leaf in c.get_children():
				leaf.owner = root
	var scene := PackedScene.new()
	var err := scene.pack(root)
	if err == OK:
		err = ResourceSaver.save(scene, path)
	print("  ", path, " -> ", "ok" if err == OK else "error %d" % err)
	root.free()
