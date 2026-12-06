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

const OUT_DIR := "res://apartment/rooms/"
# Loaded at runtime: with -s this script compiles before the autoloads exist.
var WARP_ROOM: Script
var DOOR_SCRIPT: Script
var LINES_SCRIPT: Script
var FRAME_SCRIPT: Script
var SAFE_SCENE: PackedScene
var CLUE_SCRIPT: Script
var BUTTON_SCRIPT: Script

const GAIN_X := 1.44
const NORTH_Z := [Vector2(0.0, 2.0), Vector2(0.2, 0.5)]
const SOUTH_Z := [Vector2(0.0, 2.0), Vector2(1.25, 1.0)]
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

var _mats: Dictionary = {}


func _initialize() -> void:
	WARP_ROOM = load("res://connectors/warp/warp_room.gd")
	DOOR_SCRIPT = load("res://apartment/apartment_door.gd")
	LINES_SCRIPT = load("res://connectors/warp/real_floor_lines.gd")
	FRAME_SCRIPT = load("res://lobby_prototype/portrait_frame.gd")
	SAFE_SCENE = load("res://extension/puzzles/office_safe/office_safe.tscn")
	CLUE_SCRIPT = load("res://extension/puzzles/office_safe/code_clue.gd")
	BUTTON_SCRIPT = load("res://apartment/reveal_button.gd")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	for spec in _rooms():
		var room := _build(spec)
		_save(room, OUT_DIR + String(spec.id) + ".tscn")
	print("apartment rooms written to ", OUT_DIR)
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
	room.set(&"z_gains", PackedVector2Array(NORTH_Z if north else SOUTH_Z))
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
	if north:
		for slot in doors:
			_booth(room, SLOT_X[slot], z1, spec.wall)
	else:
		_door_wall(room, doors, spec.wall)
	for slot in doors:
		_door(room, spec.id, doors[slot], SLOT_X[slot], north)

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
func _booth(room: Node3D, x: float, depth: float, c: Color) -> void:
	var tag := _slot_name(x)
	for s: float in [-1.0, 1.0]:
		var wx := x + s * (DOOR.x * 0.5 + WALL_T * 0.5)
		_box(room, "Booth%s%s" % [tag, "E" if s > 0 else "W"], Vector3(WALL_T, WALL_H, depth),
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
func _door_wall(room: Node3D, doors: Dictionary, c: Color) -> void:
	var cuts: Array[float] = []
	for slot in doors:
		cuts.append(SLOT_X[slot])
	cuts.sort()
	var x := -HALF_W
	var i := 0
	for d: float in cuts:
		var left: float = d - DOOR.x * 0.5
		if left - x > 0.001:
			_box(room, "DoorWall%d" % i, Vector3(left - x, WALL_H, WALL_T),
					Vector3((x + left) * 0.5, WALL_H * 0.5, -WALL_T * 0.5), c)
			i += 1
		_box(room, "DoorWall%sTop" % _slot_name(d), Vector3(DOOR.x, WALL_H - DOOR.y, WALL_T),
				Vector3(d, (WALL_H + DOOR.y) * 0.5, -WALL_T * 0.5), c)
		x = d + DOOR.x * 0.5
	_box(room, "DoorWall%d" % i, Vector3(HALF_W - x, WALL_H, WALL_T),
			Vector3((x + HALF_W) * 0.5, WALL_H * 0.5, -WALL_T * 0.5), c)


## Door portal + frame + sign on the room's side. North rooms face north.
func _door(room: Node3D, from: StringName, to: StringName, x: float, north: bool) -> void:
	var tag := _slot_name(x)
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
