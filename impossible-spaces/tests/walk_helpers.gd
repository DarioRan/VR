extends SceneTree
## Shared helpers for the layout walk tests (corridor_walk_test, hub_walk_test).
## The head is moved like a person walking; the game does the rest.
## Owner: B (Narmeen).
var cam: XRCamera3D
var rm: Node
var frame: Node3D
var fade: Node
var app: Node3D  # the layout (CorridorApartment / HubApartment)
var main: Node3D
var fails := 0
var max_jump := 0.0
## Darkest wall fade while `tracking` (walking the routes between rooms).
var max_route_fade := 0.0
var tracking := false
var fade_where := ""


func _track_fade() -> void:
	if tracking and fade.amount > max_route_fade + 0.001:
		max_route_fade = fade.amount
		fade_where = "%s at real (%.2f, %.2f)" % [rm.current_room.room_id if rm.current_room != null else &"-", cam.position.x, cam.position.z]


func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1
	print("PASS  " if ok else "FAIL  ", what, "   (in ", rm.current_room.room_id if rm.current_room != null else &"-", ")")


## Loads main.tscn and starts a trial of `technique` (0 portal, 1 corridor, 2 hub).
func _start(technique: int) -> void:
	root.size = Vector2i(1152, 648)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	main.end_on_finish = false
	main.technique = technique
	cam = main.get_node("XROrigin3D/XRCamera3D")
	cam.position = Vector3(0.0, 1.65, 0.77)
	cam.rotation = Vector3.ZERO
	app = main.begin_trial()
	for i in 10:
		await process_frame
	rm = root.get_node("RoomManager")
	frame = get_first_node_in_group("portrait_frame")
	fade = main.get_node("WallFade")


func _walk(to: Vector2, steps := 30) -> void:
	var from := cam.position
	var target := Vector3(to.x, 1.65, to.y)
	var d := Vector2(target.x - from.x, target.z - from.z)
	if d.length() > 0.05:
		cam.rotation.y = atan2(-d.x, -d.y)  # face where you walk
	var last := cam.global_position
	for i in steps + 1:
		cam.position = from.lerp(target, float(i) / steps)
		await physics_frame
		await process_frame
		var jump := cam.global_position.distance_to(last)
		if tracking and rm.current_room != null:
			max_jump = maxf(max_jump, jump) if jump < 1.0 else max_jump
		_track_fade()
		last = cam.global_position


## Stands still until the current room is `id` (max ~3 s). True if it got there.
func _wait_room(id: StringName, frames := 180) -> bool:
	for i in frames:
		if rm.current_room != null and rm.current_room.room_id == id:
			return true
		await physics_frame
		_track_fade()
	return rm.current_room != null and rm.current_room.room_id == id


func _settle() -> void:
	for i in 30:
		await physics_frame


## Real z on the floor for a virtual z in the current room (curves only grow).
func _real_z(vz: float) -> float:
	var room = rm.current_room
	var lo := -1.25
	var hi := 1.25
	for i in 40:
		var mid := (lo + hi) * 0.5
		if room.warp_z(mid) < vz:
			lo = mid
		else:
			hi = mid
	return (lo + hi) * 0.5


## Red button -> code -> safe -> piece (P). Walks straight, so it may cut
## through furniture; the fade is not tracked here.
func _take_piece() -> Node3D:
	var room = rm.current_room
	var safe: Node3D = room.find_child("Safe", false, false)
	var note: Label3D = room.find_child("CodeNote", false, false)
	var button: Node3D = room.find_child("RevealButton", false, false)
	var bz: float = button.position.z + (0.5 if safe.position.z > 0.0 else -0.5)
	await _walk(Vector2(button.position.x / room.gain_x, _real_z(bz)), 40)
	app._desktop_press_button()
	_check(note.visible, "%s: the red button reveals the code" % room.room_id)
	var code: String = note.text.replace("SAFE", "").replace(" ", "").strip_edges()
	var back := -0.6 if safe.position.z > 0.0 else 0.6
	await _walk(Vector2(safe.position.x / room.gain_x, _real_z(safe.position.z + back)), 40)
	app._desktop_pick_or_place()
	for d in code:
		app._desktop_safe_key(d)
	app._desktop_safe_key("OK")
	_check(safe.is_open, "%s: the code opens the safe" % room.room_id)
	app._desktop_pick_or_place()
	var piece: Node3D = get_first_node_in_group("carried_portrait_piece")
	_check(piece != null, "%s: took the piece" % room.room_id)
	return piece


func _place(piece: Node3D) -> void:
	if piece == null:
		_check(false, "no piece to place")
		return
	var idx: int = frame.PIECES.find(piece.piece_id)
	piece.global_position = frame.to_global(frame.slot_position(idx))
	piece.remove_from_group("carried_portrait_piece")
	_check(frame.try_attach(piece, piece.piece_id), "placed the %s piece in the frame" % piece.piece_id)
	piece.fixed = true
