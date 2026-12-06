extends Node3D
## The whole apartment on one 2.5 x 2.5 m real floor. Owner: B (Narmeen),
## rooms and puzzle from Sofia's lobby prototype (C).
## Root of a layout scene (apartment/layouts/portal.tscn, corridor.tscn,
## hub.tscn), loaded by the study app (main.tscn, study/study_app.gd) under its
## World node; the XR rig lives in main.tscn. Layouts, rooms and stride curves:
## apartment/tools/build_apartment.gd. The old rig test scene is tests/rig_test.tscn.
##
## Desktop keys: W A S D walk on the real floor, arrows turn, H debug HUD,
## F real-floor lines, P pick up / place / drop a portrait piece (or E + right
## mouse button = grab with the right hand, as in the simulator).
## Safes (Dario's, one per room): the piece is locked inside; the code is on a
## note on the wall behind you as you come in. Headset: touch the keys. Desktop:
## numpad (Dario's keys) or 0-9, Enter = OK, Backspace = clear, near the safe.
## Red button (one per room): reveals the code note. Headset: touch it. Desktop: B.
## V: blur of the rooms seen through the doors on/off (connectors/portal.gd).
## Headset: walk; grip picks up a portrait piece.

const Piece = preload("res://lobby_prototype/piece.gd")
const Frame = preload("res://lobby_prototype/portrait_frame.gd")

## All five pieces are in the portrait: the task is done.
signal finished

## Room connection technique of this layout (Connector.Technique: 0 portals,
## 1 corridors, 2 hub). Logged with every event.
@export var technique: int = 0
@export var start_room: StringName = &"lobby"
## Real position where the visitor starts: just in front of the portrait on
## the lobby's south wall (virtual z 1.3, the frame is at 1.79), facing the
## three doors (north).
@export var start_position: Vector2 = Vector2(0.0, 0.77)
## Desktop eye height: a 152 cm (5 ft) person's eyes are at about 1.43 m.
## On the headset you see from your own real eye height.
@export var desktop_eye_height: float = 1.43

## Desktop P key: how close (virtual metres) a piece or the frame must be.
const REACH := 1.5
var _pieces: Array[Node3D] = []
var _origin: XROrigin3D


func _ready() -> void:
	# The rig is in main.tscn (group xr_origin), or a sibling in older test scenes.
	_origin = get_tree().get_first_node_in_group(&"xr_origin") as XROrigin3D
	if _origin == null:
		_origin = get_node_or_null(^"../XROrigin3D") as XROrigin3D
	RoomManager.set_technique(technique)
	# Rooms registered themselves in their own _ready(), which runs before this one.
	for hand in [&"LeftHand", &"RightHand"]:
		var c := _origin.get_node_or_null(NodePath(hand))
		if c != null:
			c.add_to_group(&"portrait_hands")
	for index in Frame.PIECES.size():
		var id: StringName = Frame.PIECES[index]
		var room := RoomManager.get_room(id)
		var slot: Node = room.find_child("PieceSlot", true, false) if room != null else null
		if slot == null:
			push_warning("Apartment: no PieceSlot in room '%s'" % id)
			continue
		var piece := Piece.new()
		piece.configure(id, index)
		slot.add_child(piece)
		_pieces.append(piece)
		var safe := slot.get_parent()
		if safe.has_signal(&"solved"):
			_lock_in_safe(piece, slot, safe)
	var frame := get_tree().get_first_node_in_group(&"portrait_frame")
	if frame != null:
		frame.portrait_completed.connect(_on_portrait_completed.bind(frame))
	RoomManager.activate(start_room)
	if not _headset_running():
		var cam := _origin.get_node(^"XRCamera3D") as XRCamera3D
		cam.position = Vector3(start_position.x, desktop_eye_height, start_position.y)
		cam.rotation = Vector3.ZERO  # facing north: the doors


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F:
		for n in get_tree().get_nodes_in_group(&"real_floor_lines"):
			(n as Node3D).visible = not (n as Node3D).visible
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_P \
			and not _headset_running():
		_desktop_pick_or_place()
	elif event is InputEventKey and event.pressed and not event.echo and not _headset_running():
		var k := (event as InputEventKey).keycode
		if k >= KEY_0 and k <= KEY_9:
			_desktop_safe_key(str(k - KEY_0))
		elif k == KEY_ENTER:
			_desktop_safe_key("OK")
		elif k == KEY_BACKSPACE:
			_desktop_safe_key("C")
		elif k == KEY_V:
			Portal.blur_enabled = not Portal.blur_enabled
		elif k == KEY_B:
			_desktop_press_button()


## The piece waits, hidden and frozen, until its safe opens.
func _lock_in_safe(piece: Node3D, slot: Node, safe: Node) -> void:
	var placeholder := slot.get_node_or_null(^"Placeholder")
	if placeholder != null:
		placeholder.queue_free()
	piece.visible = false
	piece.process_mode = Node.PROCESS_MODE_DISABLED
	safe.connect(&"solved", func() -> void:
		piece.visible = true
		piece.process_mode = Node.PROCESS_MODE_INHERIT)


## Desktop: B presses the red button in the current room, if you stand near it.
func _desktop_press_button() -> void:
	var room := RoomManager.current_room
	if room == null:
		return
	var button := room.find_child("RevealButton", false, false) as Node3D
	var cam := _origin.get_node(^"XRCamera3D") as Node3D
	if button != null and _flat_distance(button, cam) < REACH:
		button.call(&"press")


## Desktop: type on the safe in the current room, if you stand near it.
func _desktop_safe_key(key: String) -> void:
	var room := RoomManager.current_room
	var safe: Node3D = null
	if room != null:
		safe = room.find_child("Safe", false, false) as Node3D
	var cam := _origin.get_node(^"XRCamera3D") as Node3D
	if safe != null and _flat_distance(safe, cam) < REACH:
		safe.call(&"press", key)


## Desktop stand-in for grabbing: P picks up the nearest piece, puts the carried
## piece in the frame when the frame is near, or drops it.
func _desktop_pick_or_place() -> void:
	var cam := _origin.get_node(^"XRCamera3D") as Node3D
	var hand := _origin.get_node_or_null(^"RightHand") as Node3D
	var carried := get_tree().get_first_node_in_group(&"carried_portrait_piece") as Node3D
	if carried == null:
		var best: Node3D = null
		for p in _pieces:
			if not is_instance_valid(p) or p.get(&"fixed") or not p.is_visible_in_tree():
				continue
			var d := _flat_distance(p, cam)
			if d < REACH and (best == null or d < _flat_distance(best, cam)):
				best = p
		if best != null and hand != null:
			best.add_to_group(&"carried_portrait_piece")
			best.reparent(hand)
			best.position = Vector3(0.0, 0.0, -0.035)
		return
	carried.remove_from_group(&"carried_portrait_piece")
	var frame := get_tree().get_first_node_in_group(&"portrait_frame") as Node3D
	if frame != null and frame.is_visible_in_tree() and _flat_distance(frame, cam) < REACH:
		var id: StringName = carried.get(&"piece_id")
		carried.global_position = frame.to_global(frame.call(&"slot_position", Frame.PIECES.find(id)))
		if frame.call(&"try_attach", carried, id):
			carried.set(&"fixed", true)
			carried.set_physics_process(false)
			return
	carried.reparent(RoomManager.current_room)


func _flat_distance(a: Node3D, b: Node3D) -> float:
	var d := a.global_position - b.global_position
	return Vector2(d.x, d.z).length()


## The room the visitor is actually standing in (for the study's room counts).
## Hub layout: the hub room behind an open door only counts once you are in it.
func occupied_room() -> StringName:
	var hub := find_child("HubDoors", true, false)
	if hub != null:
		return hub.call(&"occupied_room")
	var room := RoomManager.current_room
	return room.room_id if room != null else &""


func pieces_placed() -> int:
	var frame := get_tree().get_first_node_in_group(&"portrait_frame")
	return (frame.get(&"attached") as Dictionary).size() if frame != null else 0


func _on_portrait_completed(frame: Node3D) -> void:
	EventLogger.log_event("puzzle_solved", {"id": "portrait"})
	finished.emit()
	var l := Label3D.new()
	l.text = "Portrait complete!"
	l.pixel_size = 0.003
	l.font_size = 64
	l.outline_size = 12
	l.modulate = Color(1.0, 0.85, 0.3)
	l.position = Vector3(0.0, -0.42, 0.0)
	frame.add_child(l)


func _headset_running() -> bool:
	var xr := XRServer.primary_interface
	return xr != null and xr.is_initialized() and xr.get_name() != "XRSimulator"
