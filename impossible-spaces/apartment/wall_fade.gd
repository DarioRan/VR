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
var _rects: Dictionary = {}  # Room -> {"solids": Array[Rect2], "floor": Rect2}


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
func depth_at(p: Vector3) -> float:
	var room := RoomManager.current_room
	if room == null:
		return 0.0
	var info: Dictionary = _rects.get(room, {})
	if info.is_empty():
		info = _collect(room)
		_rects[room] = info
	var q := Vector2(p.x, p.z)
	var deepest := 0.0
	var floor_rect: Rect2 = info.floor
	if floor_rect.has_area() and not floor_rect.has_point(q):
		# Out of the room (through a wall): darker the further out. The first
		# 12 cm are free: a door only counts once you are 6 cm through it, so
		# you are briefly past the old room's edge before the next takes over.
		var out := Vector2(maxf(floor_rect.position.x - q.x, q.x - floor_rect.end.x),
				maxf(floor_rect.position.y - q.y, q.y - floor_rect.end.y)).max(Vector2.ZERO).length()
		deepest = maxf(deepest, out - 0.12)
	for r: Rect2 in info.solids:
		var grown := r.grow(body_radius)
		if grown.has_point(q):
			var inside := minf(minf(q.x - grown.position.x, grown.end.x - q.x),
					minf(q.y - grown.position.y, grown.end.y - q.y))
			deepest = maxf(deepest, inside)
	return clampf(deepest / full_dark_depth, 0.0, 1.0)


func _collect(room: Node) -> Dictionary:
	var solids: Array[Rect2] = []
	var floor_rect := Rect2()
	for node in room.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.name == &"Floor":
			floor_rect = _floor_rect(mi)
		elif mi.has_meta(&"solid"):
			solids.append(_floor_rect(mi))
	return {"solids": solids, "floor": floor_rect}


## The box's footprint on the floor (global x, z).
static func _floor_rect(mi: MeshInstance3D) -> Rect2:
	var box := mi.global_transform * mi.get_aabb()
	return Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
