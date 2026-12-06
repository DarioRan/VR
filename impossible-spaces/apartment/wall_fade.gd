extends Node
## Darkens the view when your head goes into a wall or furniture, or out of the
## room. Owner: B (Narmeen).
##
## Virtual walls cannot stop a real body, so going through one is made
## unpleasant instead: the deeper you are inside, the darker it gets, with a
## "step back" note. It clears as soon as you step out. Walls at the edge of
## the real floor are covered by the guardian and BoundaryMonitor; this is for
## walls and furniture in the middle of the real floor.
##
## Solid boxes: MeshInstance3D nodes in the active room with the meta "solid"
## (set by apartment/tools/build_apartment.gd). Only the floor plan counts:
## a box is a rectangle on the floor, grown by body_radius.
## Own fade sphere, so it does not fight BoundaryMonitor over ScreenFade.

@export var origin_path: NodePath = ^"../XROrigin3D"
## How far around the head counts as your body (metres).
@export var body_radius: float = 0.08
## How deep inside before the view is fully dark (metres).
@export var full_dark_depth: float = 0.2
@export var color: Color = Color(0.05, 0.05, 0.08)

var amount: float = 0.0  # 0 clear .. 1 dark, read by tests

var _camera: XRCamera3D
var _sphere: MeshInstance3D
var _material: StandardMaterial3D
var _note: Label3D
var _rects: Dictionary = {}  # Room -> {"solids": Array[Rect2], "floors": Array[Rect2]}


## Forget cached room boxes (call after loading another layout).
func clear_cache() -> void:
	_rects.clear()


func _ready() -> void:
	var origin := get_node_or_null(origin_path) as XROrigin3D
	if origin == null:
		return
	_camera = origin.get_node_or_null(^"XRCamera3D") as XRCamera3D
	if _camera == null:
		return
	var mesh := SphereMesh.new()
	mesh.radius = 0.2
	mesh.height = 0.4
	mesh.flip_faces = true
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.no_depth_test = true
	_material.render_priority = 100
	_sphere = MeshInstance3D.new()
	_sphere.name = "WallFadeSphere"
	_sphere.mesh = mesh
	_sphere.material_override = _material
	_sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sphere.visible = false
	_camera.add_child(_sphere)
	_note = Label3D.new()
	_note.name = "WallFadeNote"
	_note.text = "You are inside a wall\nstep back"
	_note.pixel_size = 0.0008
	_note.font_size = 48
	_note.outline_size = 8
	_note.no_depth_test = true
	_note.render_priority = 101
	_note.position = Vector3(0.0, 0.0, -0.18)
	_note.visible = false
	_camera.add_child(_note)


func _physics_process(delta: float) -> void:
	if _camera == null:
		return
	var target := depth_at(_camera.global_position)
	amount = move_toward(amount, target, delta * 6.0)
	_material.albedo_color = Color(color, amount * 0.92)
	_sphere.visible = amount > 0.01
	_note.visible = amount > 0.5


## 0 when the point is free, rising to 1 inside a solid box or outside the room.
## Counts every visible room (the hub layout shows the hub and one room at once)
## and every floor piece of a room (meshes named Floor...: corridors and
## vestibules have several).
func depth_at(p: Vector3) -> float:
	var floors: Array[Rect2] = []
	var solids: Array[Rect2] = []
	for room in _visible_rooms():
		var info: Dictionary = _rects.get(room, {})
		if info.is_empty():
			info = _collect(room)
			_rects[room] = info
		floors.append_array(info.floors)
		solids.append_array(info.solids)
	if floors.is_empty() and solids.is_empty():
		return 0.0
	var q := Vector2(p.x, p.z)
	var deepest := 0.0
	if not floors.is_empty():
		# Out of the room (through a wall): darker the further out. The first
		# 12 cm are free: a door only counts once you are 6 cm through it, so
		# you are briefly past the old room's edge before the next takes over.
		var out := INF
		for r in floors:
			var d := Vector2(maxf(r.position.x - q.x, q.x - r.end.x),
					maxf(r.position.y - q.y, q.y - r.end.y)).max(Vector2.ZERO).length()
			out = minf(out, d)
		deepest = maxf(deepest, out - 0.12)
	for r: Rect2 in solids:
		var grown := r.grow(body_radius)
		if grown.has_point(q):
			var inside := minf(minf(q.x - grown.position.x, grown.end.x - q.x),
					minf(q.y - grown.position.y, grown.end.y - q.y))
			deepest = maxf(deepest, inside)
	return clampf(deepest / full_dark_depth, 0.0, 1.0)


func _visible_rooms() -> Array[Node3D]:
	var rooms: Array[Node3D] = []
	var current := RoomManager.current_room
	if current != null:
		rooms.append(current)
	for id in RoomManager.room_ids():
		var r := RoomManager.get_room(id)
		# Active rooms only: portal previews make rooms visible but leave them disabled.
		if r != null and r != current and r.visible and r.is_inside_tree() \
				and r.process_mode != Node.PROCESS_MODE_DISABLED:
			rooms.append(r)
	return rooms


func _collect(room: Node) -> Dictionary:
	var solids: Array[Rect2] = []
	var floors: Array[Rect2] = []
	for node in room.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if String(mi.name).begins_with("Floor"):
			floors.append(_floor_rect(mi))
		elif mi.has_meta(&"solid"):
			solids.append(_floor_rect(mi))
	return {"solids": solids, "floors": floors}


## The box's footprint on the floor (global x, z).
static func _floor_rect(mi: MeshInstance3D) -> Rect2:
	var box := mi.global_transform * mi.get_aabb()
	return Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
