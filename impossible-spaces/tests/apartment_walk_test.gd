extends SceneTree
## Walks the whole apartment through every door, with the portrait puzzle.
## Run from the project folder:
##   godot --headless --xr-mode off -s tests/apartment_walk_test.gd
## Exit code = number of failed checks. Owner: B (Narmeen).
const SX := {"L": -0.8333, "C": 0.0, "R": 0.8333}
var cam: XRCamera3D
var rm: Node
var hand: Node3D
var frame: Node3D
var fails := 0
var app: Node3D
var max_jump := 0.0
var max_door_fade := 0.0
var _crossing := false
var fade: Node

func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1
	print("PASS  " if ok else "FAIL  ", what, "   (in ", rm.current_room.room_id if rm.current_room != null else &"-", ")")

func _walk(to: Vector2, steps := 40) -> void:
	var from := cam.position
	var target := Vector3(to.x, 1.65, to.y)
	var last := cam.global_position
	for i in steps + 1:
		cam.position = from.lerp(target, float(i) / steps)
		await physics_frame
		await process_frame
		max_jump = maxf(max_jump, cam.global_position.distance_to(last))
		if _crossing and fade != null:
			max_door_fade = maxf(max_door_fade, fade.amount)
		last = cam.global_position

# Walk to a slot on the side we are on, then through the door.
func _go(slot: String, north: bool) -> void:
	var x: float = SX[slot]
	var here := 0.35 if not north else -0.35
	await _walk(Vector2(x, here))
	await _settle()
	_crossing = true
	await _walk(Vector2(x, -here))
	_crossing = false

func _back_out(slot: String, north: bool) -> void:
	# after a blocked door we stand behind it: step back to where we came from
	var x: float = SX[slot]
	await _walk(Vector2(x, -0.35 if north else 0.35))

func _place(piece: Node3D) -> void:
	var idx: int = frame.PIECES.find(piece.piece_id)
	piece.global_position = frame.to_global(frame.slot_position(idx))
	piece.remove_from_group("carried_portrait_piece")
	_check(frame.try_attach(piece, piece.piece_id), "placed the %s piece in the frame" % piece.piece_id)
	piece.fixed = true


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


## Read the code on the note, walk to the safe, type it, take the piece out with P.
func _take_piece(try_wrong_code := false) -> Node3D:
	var room = rm.current_room
	var safe: Node3D = room.find_child("Safe", false, false)
	var note: Label3D = room.find_child("CodeNote", false, false)
	# The code note is hidden until the red button on the table is pressed.
	var button: Node3D = room.find_child("RevealButton", false, false)
	_check(not note.visible, "%s: the code is hidden before the red button" % room.room_id)
	var bz: float = button.position.z + (0.5 if safe.position.z > 0.0 else -0.5)
	await _walk(Vector2(button.position.x / room.gain_x, _real_z(bz)), 50)
	app._desktop_press_button()
	_check(note.visible and button.is_pressed, "%s: the red button reveals the code" % room.room_id)
	var code: String = note.text.replace("SAFE", "").replace(" ", "").strip_edges()
	_check(code == safe.code, "%s: the note shows the safe code (%s)" % [room.room_id, code])
	var back := -0.6 if safe.position.z > 0.0 else 0.6  # stand in front of the safe
	await _walk(Vector2(safe.position.x / room.gain_x, _real_z(safe.position.z + back)), 60)
	app._desktop_pick_or_place()
	_check(get_first_node_in_group("carried_portrait_piece") == null, "%s: the piece is locked in the closed safe" % room.room_id)
	if try_wrong_code:
		for d in "0000":
			app._desktop_safe_key(d)
		app._desktop_safe_key("OK")
		_check(not safe.is_open, "%s: a wrong code keeps the safe shut" % room.room_id)
	for d in code:
		app._desktop_safe_key(d)
	app._desktop_safe_key("OK")
	_check(safe.is_open, "%s: typing the code opens the safe" % room.room_id)
	app._desktop_pick_or_place()
	var piece: Node3D = get_first_node_in_group("carried_portrait_piece")
	_check(piece != null, "%s: P takes the piece out of the open safe" % room.room_id)
	return piece


func _previews() -> int:
	var n := 0
	for p in get_nodes_in_group("portals"):
		if p._layer_bit != 0: n += 1
	return n

func _initialize() -> void:
	root.size = Vector2i(1152, 648)
	var main: Node3D = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	main.end_on_finish = false
	app = main.begin_trial()  # portal layout, skipping the study menu
	for i in 10:
		await process_frame
	rm = root.get_node("RoomManager")
	cam = main.get_node("XROrigin3D/XRCamera3D")
	hand = main.get_node("XROrigin3D/RightHand")
	frame = get_first_node_in_group("portrait_frame")
	fade = main.get_node("WallFade")
	cam.rotation = Vector3.ZERO
	_check(rm.current_room.room_id == &"lobby", "starts in the lobby, previews on: %d" % _previews())
	var start := cam.global_position
	_check(absf(start.z - 1.3) < 0.05 and absf(start.y - 1.43) < 0.01 and absf(cam.rotation.y) < 0.01,
			"starts in front of the portrait, eyes at 1.43 m, facing the doors (%s)" % start.snapped(Vector3.ONE * 0.01))

	# Distance blur: only the room behind a door, sharper as you get close.
	_check(cam.attributes == null, "the room you are in is never blurred (no camera depth of field)")
	var door: Node3D = null
	for p in get_nodes_in_group(&"portals"):
		if rm.current_room.is_ancestor_of(p) and absf(p.global_position.x) < 0.1:
			door = p
	var far_blur: float = door._material.get_shader_parameter(&"blur")
	await _walk(Vector2(0.0, 0.3))
	var mid_blur: float = door._material.get_shader_parameter(&"blur")
	await _walk(Vector2(0.0, 0.12))
	var near_blur: float = door._material.get_shader_parameter(&"blur")
	_check(far_blur > 0.006 and mid_blur < far_blur and near_blur < mid_blur * 0.5,
			"kitchen seen through its door: blurry from the portrait (%.4f), clearer halfway (%.4f), sharp at the door (%.4f)" % [far_blur, mid_blur, near_blur])
	await _walk(Vector2(0.0, 0.77))

	# Kitchen
	await _go("C", false)
	_check(rm.current_room.room_id == &"kitchen", "lobby C door -> kitchen, previews on: %d" % _previews())
	await _go("C", true)
	_check(rm.current_room.room_id == &"lobby", "kitchen -> lobby is open without a piece")
	await _go("C", false)
	# Safe: read the note, wrong code first, then the right one, P takes the piece.
	var p: Node3D = await _take_piece(true)
	await _go("C", true)
	_check(rm.current_room.room_id == &"lobby", "kitchen -> lobby with the piece")
	app._desktop_pick_or_place()
	_check(frame.attached.has(&"kitchen"), "P puts the kitchen piece in the frame")

	# Bedroom -> main bathroom, carry its piece back through the bedroom
	await _go("L", false)
	_check(rm.current_room.room_id == &"bedroom", "lobby L door -> bedroom")
	await _go("R", true)
	_check(rm.current_room.room_id == &"main_bathroom", "bedroom R door -> main bathroom")
	p = await _take_piece()
	await _go("R", false)
	_check(rm.current_room.room_id == &"bedroom", "main bathroom -> bedroom carrying its piece")
	await _go("L", true)
	_check(rm.current_room.room_id == &"lobby", "bedroom -> lobby carrying the main bathroom piece")
	_place(p)
	await _go("L", false)
	p = await _take_piece()
	await _go("L", true)
	_check(rm.current_room.room_id == &"lobby", "bedroom -> lobby with the bedroom piece")
	_place(p)

	# Living room -> bathroom, carry its piece back through the living room
	await _go("R", false)
	_check(rm.current_room.room_id == &"living_room", "lobby R door -> living room")
	await _go("L", true)
	_check(rm.current_room.room_id == &"bathroom", "living room L door -> bathroom")
	p = await _take_piece()
	await _go("L", false)
	_check(rm.current_room.room_id == &"living_room", "bathroom -> living room carrying its piece")
	await _go("R", true)
	_check(rm.current_room.room_id == &"lobby", "living room -> lobby carrying the bathroom piece")
	_place(p)
	await _go("R", false)
	p = await _take_piece()
	await _go("R", true)
	_check(rm.current_room.room_id == &"lobby", "living room -> lobby with the living room piece")
	_place(p)
	_check(frame.attached.size() == 5, "portrait complete (5 pieces)")

	# Standing in a doorway: the head wobbles across the door plane (seen on the
	# Quest). That must not swap rooms back and forth.
	var swaps := [0]
	rm.room_entered.connect(func(_id, _t): swaps[0] += 1)
	await _walk(Vector2(0.0, 0.3))
	await _walk(Vector2(0.0, 0.0), 20)
	swaps[0] = 0
	for i in 120:
		cam.position.z = 0.015 * sin(i * 0.7)
		cam.position.x = 0.01 * cos(i * 0.5)
		await physics_frame
	_check(swaps[0] == 0, "standing in the kitchen doorway, wobbling 1.5 cm: no room swaps (%d)" % swaps[0])
	# One small step through and straight back out.
	await _walk(Vector2(0.0, 0.3), 20)
	var before: StringName = rm.current_room.room_id
	await _walk(Vector2(0.0, -0.06), 15)
	var mid: StringName = rm.current_room.room_id
	await _walk(Vector2(0.0, 0.3), 15)
	_check(before == &"lobby" and mid == &"kitchen" and rm.current_room.room_id == &"lobby",
			"one step into the kitchen and straight back: lobby -> %s -> %s" % [mid, rm.current_room.room_id])

	# Wall fade: walk into the lobby's door wall between two doors, then back out.
	await _walk(Vector2(-0.42, 0.35))
	await _settle()
	_check(fade.amount < 0.05, "no fade standing in the lobby (%.2f)" % fade.amount)
	await _walk(Vector2(-0.42, -0.15), 20)
	await _settle()
	_check(rm.current_room.room_id == &"lobby" and fade.amount > 0.9, "head inside the lobby wall: view dark (%.2f)" % fade.amount)
	await _walk(Vector2(-0.42, 0.35), 20)
	await _settle()
	_check(fade.amount < 0.05, "stepped back out: view clear (%.2f)" % fade.amount)
	# Into furniture: the lobby bench (virtual x -1.1, z 1.6 = real -0.76, 1.0).
	await _walk(Vector2(-0.76, 1.0), 40)
	await _settle()
	_check(fade.amount > 0.9, "head inside the bench: view dark (%.2f)" % fade.amount)
	await _walk(Vector2(0.0, 0.6), 30)
	await _settle()
	_check(fade.amount < 0.05, "away from the bench: view clear (%.2f)" % fade.amount)
	_check(max_door_fade < 0.2, "walking through doors never darkens the view (max %.2f)" % max_door_fade)
	_check(max_jump < 0.08, "biggest view step per frame %.3f m (no jumps)" % max_jump)
	print("FAILURES: ", fails)
	quit(fails)
