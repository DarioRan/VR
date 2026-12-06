extends SceneTree
## Headless smoke test for the core contracts. Run from the project folder:
##   godot --headless --xr-mode off -s tests/smoke_test.gd
## Exit code = number of failed checks.
## Project classes (Portal, BoundaryMonitor...) are loaded at runtime, not named
## directly: with -s this script compiles before the autoloads exist.

var _failures: int = 0


func _check(ok: bool, what: String) -> void:
	if ok:
		print("PASS  ", what)
	else:
		_failures += 1
		printerr("FAIL  ", what)


func _wait_physics(n: int = 2) -> void:
	for i in n:
		await physics_frame


## Last row of the current session CSV, split into columns (handles the quoted JSON column).
func _last_log_row(logger: Node) -> PackedStringArray:
	var f := FileAccess.open(logger.file_path, FileAccess.READ)
	if f == null:
		return PackedStringArray()
	var row := PackedStringArray()
	while not f.eof_reached():
		var r := f.get_csv_line()
		if r.size() > 1:
			row = r
	return row


func _initialize() -> void:
	var main: Node3D = load("res://tests/rig_test.tscn").instantiate()
	root.add_child(main)
	await _wait_physics()

	var rm: Node = root.get_node("RoomManager")
	var room01: Node3D = main.get_node("Rooms/Room01")
	var room02: Node3D = main.get_node("Rooms/Room02")
	var origin: XROrigin3D = main.get_node("XROrigin3D")
	var cam: XRCamera3D = origin.get_node("XRCamera3D")

	# RoomManager
	_check(rm.current_room == room01, "starts in room_01")
	_check(room01.visible and not room02.visible, "only the active room is visible")
	rm.activate(&"room_02")
	_check(rm.current_room == room02 and not room01.visible and room02.visible, "activate() swaps rooms")

	# Stride scaling: room_02 is 5 x 2.5 m -> gain (2, 1).
	# Entering with the head 0.5 m off-centre is a 0.5 m jump, so the new gain
	# waits for the screen fade to reach black (A-04).
	var stride: Node = origin.get_node("StrideScaler")
	var fade: Node = cam.get_node("ScreenFade")
	rm.activate(&"room_01")
	cam.position = Vector3(0.5, 1.7, 0.5)
	await _wait_physics()
	var darkest := [0.0]
	var watch := func() -> void: darkest[0] = maxf(darkest[0], fade.get_amount())
	process_frame.connect(watch)
	rm.activate(&"room_02")
	await _wait_physics(1)
	_check(stride.current_gain == Vector2.ONE, "big gain change waits for the fade")
	await _wait_physics(40)
	process_frame.disconnect(watch)
	_check(darkest[0] > 0.95, "fade reaches black during the gain change (%.2f)" % darkest[0])
	var head := cam.global_position
	_check(is_equal_approx(head.x, 1.0) and is_equal_approx(head.z, 0.5),
		"stride gain 2 on x in room_02 (head at %s)" % head)
	_check(fade.get_amount() < 0.01, "fade clears after the gain change")

	# Small jump near the centre: applied at once, no fade
	cam.position = Vector3(0.01, 1.7, 0.0)
	rm.activate(&"room_01")
	await _wait_physics(1)
	_check(stride.current_gain == Vector2.ONE, "small gain change applies at once")
	rm.activate(&"room_02")
	await _wait_physics(1)

	# Pilot gain caps (A-07): 2.0 -> 1.25 -> 1.5 -> 2.0
	_check(is_equal_approx(stride.cycle_gain_cap(), 1.25), "gain cap cycles to 1.25")
	await _wait_physics(1)
	_check(is_equal_approx(stride.current_gain.x, 1.25), "cap limits room_02 gain to 1.25")
	stride.cycle_gain_cap()
	stride.cycle_gain_cap()
	_check(is_equal_approx(stride.max_gain, 2.0), "gain cap cycles back to 2.0")
	await _wait_physics(1)

	# Footprint shows the scaled play area
	var footprint: Node3D = main.get_node("PlayAreaOutline")
	_check(is_equal_approx(footprint.global_basis.get_scale().x, 2.0), "footprint scaled by the gain")

	# Hands are small spheres, not stretched capsules
	var hand_mesh: SphereMesh = origin.get_node("LeftHand/Area3D/MeshInstance3D").mesh
	_check(is_equal_approx(hand_mesh.height, hand_mesh.radius * 2.0), "hand mesh is a sphere")

	# Boundary warning (A-06): dark near the edge, clear in the centre
	var monitor: Node = origin.get_node("BoundaryMonitor")
	cam.position = Vector3(0.0, 1.7, 0.0)
	await _wait_physics()
	_check(fade.get_amount() < 0.01, "no warning in the centre")
	cam.position = Vector3(1.05, 1.7, 0.0)
	await _wait_physics()
	_check(fade.get_amount() > 0.3, "warning 0.2 m from the edge (%.2f)" % fade.get_amount())
	cam.position = Vector3(0.0, 1.7, 0.0)
	await _wait_physics()

	# Boundary: 1.2 m from the centre is past the 0.2 m margin
	var hits := [0]
	monitor.boundary_left.connect(func() -> void: hits[0] += 1)
	cam.position = Vector3(1.2, 1.7, 0.0)
	await _wait_physics()
	cam.position = Vector3(1.15, 1.7, 0.0)
	await _wait_physics()
	_check(hits[0] == 1, "one boundary hit per exit (got %d)" % hits[0])

	# Portal crossing: walk from +Z to -Z through a portal at the centre
	cam.position = Vector3(0.0, 1.7, 0.0)
	rm.activate(&"room_01")
	await _wait_physics()
	var portal: Node3D = load("res://connectors/portal.gd").new()
	portal.from_room = &"room_01"
	portal.to_room = &"room_02"
	main.add_child(portal)
	cam.position = Vector3(0.0, 1.7, 0.3)
	await _wait_physics()
	cam.position = Vector3(0.0, 1.7, -0.3)
	await _wait_physics()
	_check(rm.current_room == room02, "portal crossing activates to_room")
	_check(rm.current_technique == 0, "technique is PORTAL")

	# Debug joystick locomotion (stick input fed through the XR simulator's trackers)
	portal.queue_free()
	var left_tracker := XRServer.get_tracker(&"left_hand") as XRPositionalTracker
	var right_tracker := XRServer.get_tracker(&"right_hand") as XRPositionalTracker
	_check(left_tracker != null and right_tracker != null, "controller trackers exist")
	if left_tracker != null and right_tracker != null:
		cam.position = Vector3(0.0, 1.7, 0.0)
		await _wait_physics()
		var start := cam.global_position
		var forward := Vector3(-cam.global_basis.z.x, 0.0, -cam.global_basis.z.z).normalized()
		left_tracker.set_input("primary", Vector2(0.0, 1.0))
		await _wait_physics(30)
		left_tracker.set_input("primary", Vector2.ZERO)
		await _wait_physics()
		var moved := (cam.global_position - start).dot(forward)
		_check(moved > 0.5 and moved < 1.0, "left stick moves forward (%.2f m in 0.5 s)" % moved)

		var yaw_before := cam.global_basis.get_euler().y
		var pos_before := cam.global_position
		right_tracker.set_input("primary", Vector2(1.0, 0.0))
		await _wait_physics(10)
		right_tracker.set_input("primary", Vector2.ZERO)
		await _wait_physics()
		var turned := rad_to_deg(angle_difference(yaw_before, cam.global_basis.get_euler().y))
		_check(is_equal_approx(snappedf(turned, 0.1), -30.0), "right stick snap-turns once (%.1f deg)" % turned)
		_check(cam.global_position.distance_to(pos_before) < 0.01, "snap turn pivots around the head")

		# Recenter (A-01) undoes debug joystick moves
		origin.recenter()
		await _wait_physics()
		var back := cam.global_position
		_check(absf(back.x) < 0.01 and absf(back.z) < 0.01, "recenter resets the play area (head at %s)" % back)

	# EventLogger: room_entered records the connector used, technique column stays the layout's
	var logger: Node = root.get_node("EventLogger")
	var corridor: Node3D = load("res://connectors/corridor.gd").new()
	rm.on_connector_crossed(corridor, rm.current_room.room_id, &"room_01")
	corridor.free()
	var row := _last_log_row(logger)
	_check(row.size() == 8 and row[4] == "room_entered" and row[2] == "PORTAL" and row[7].contains("CORRIDOR"),
		"room_entered logs via=CORRIDOR, technique column PORTAL (%s)" % [row])

	logger.set_participant(" P07 ")
	logger.log_event("piece_collected", {"piece_id": 6})
	row = _last_log_row(logger)
	_check(row.size() == 8 and row[1] == "P07" and row[3] == "room_01" and row[4] == "piece_collected"
		and JSON.parse_string(row[7]) == {"piece_id": 6.0},
		"participant and data written to the CSV (%s)" % [row])

	# DebugHud: attached to the camera, shows room and participant, red near the edge
	var hud: Node = root.get_node("DebugHud")
	cam.position = Vector3(0.0, 1.7, 0.0)
	hud.toggle()
	hud.toggle()  # off and on again forces a refresh
	await process_frame
	await process_frame
	var label := cam.get_node_or_null("DebugHud") as Label3D
	_check(label != null and label.visible, "HUD label is attached to the camera")
	_check(hud.get_text().contains("room_01") and hud.get_text().contains("P07")
		and hud.get_text().contains("cap 2.00"),
		"HUD shows room, gain cap and participant (%s)" % hud.get_text().replace("\n", " | "))
	cam.position = Vector3(1.15, 1.7, 0.0)
	hud.toggle()
	hud.toggle()  # off and on again forces a refresh
	await process_frame
	await process_frame
	_check(hud.get_text().contains("edge  0.10 m") and label.modulate == hud.COLOR_WARN,
		"HUD warns 0.10 m from the edge (%s)" % hud.get_text().replace("\n", " | "))
	hud.toggle()
	await process_frame
	await process_frame
	_check(not label.visible, "HUD toggles off")
	# Left X toggles it on the Quest; left Y is the stride cap and leaves it alone.
	var left := XRServer.get_tracker(&"left_hand") as XRPositionalTracker
	if left != null:
		left.set_input("ax_button", true)
		left.set_input("ax_button", false)
		await process_frame
		await process_frame
		_check(label.visible, "left X toggles the HUD")
		var cap_before: float = stride.max_gain
		left.set_input("by_button", true)
		left.set_input("by_button", false)
		await process_frame
		await process_frame
		_check(label.visible, "left Y does not toggle the HUD")
		stride.max_gain = cap_before  # Y cycled the cap: put it back
	else:
		hud.toggle()

	await _check_office(main, rm, cam)

	print("\n%d failure(s)" % _failures)
	quit(_failures)


## Office (Sofia's lobby plan): one lane from the lobby door north to the safe, a
## freestanding one-way return portal that opens after the pickup.
func _check_office(main: Node3D, rm: Node, cam: XRCamera3D) -> void:
	var office: Node3D = load("res://rooms/office.tscn").instantiate()
	main.add_child(office)
	rm.activate(&"office")
	await _wait_physics(3)

	_check(rm.current_room == office and office.stride_gain == Vector2.ONE, "office registers, gain 1")
	var door: Marker3D = office.get_door(&"lobby")
	_check(door != null and door.position.is_equal_approx(Vector3(0, 0, 0.45))
		and (-door.basis.z).is_equal_approx(Vector3.BACK), "Door_lobby on the lane, facing out (south)")
	var slot: Marker3D = office.get_node("SafeSlot")
	_check(slot.position.is_equal_approx(Vector3(0, 0, -1)) and (-slot.basis.z).is_equal_approx(Vector3.BACK),
		"safe slot at the north end of the lane, facing south")
	# The whole lane (door to safe front) stays inside the play area minus the boundary margin.
	var play_area: GDScript = load("res://core/play_area.gd")
	var lane_ok := true
	for p: Vector3 in [Vector3(-0.375, 0, 0.45), Vector3(0.375, 0, -0.8)]:
		lane_ok = lane_ok and play_area.is_inside(p)
	_check(lane_ok, "lane inside the safe play area")

	# Rays: through the door, through the south wall beside it, and along both lane edges.
	var space := main.get_world_3d().direct_space_state
	var hit := func(from: Vector3, to: Vector3) -> bool:
		return not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to)).is_empty()
	_check(not hit.call(Vector3(0, 1.2, 0.9), Vector3(0, 1.2, 0.0)), "lobby door is walkable")
	_check(hit.call(Vector3(0.7, 1.2, 0.9), Vector3(0.7, 1.2, 0.0)), "south wall is solid beside the door")
	_check(not hit.call(Vector3(-0.37, 0.4, 0.4), Vector3(-0.37, 0.4, -0.78))
		and not hit.call(Vector3(0.37, 0.4, 0.4), Vector3(0.37, 0.4, -0.78)), "lane is clear up to the safe")

	# Return portal: walking south through it does nothing while closed, goes to the lobby once open.
	var lobby: Node3D = load("res://rooms/room.gd").new()
	lobby.room_id = &"lobby"
	main.add_child(lobby)
	var walk_south := func() -> void:
		cam.global_position = Vector3(0, 1.7, -0.5)
		await _wait_physics()
		cam.global_position = Vector3(0, 1.7, 0.1)
		await _wait_physics()
	await walk_south.call()
	_check(rm.current_room == office and not office.get_node("ReturnPortal/Surface").visible,
		"closed return portal does nothing")
	await _check_safe(main, office)
	_check(office.return_portal_open, "opening the safe opens the return portal")
	await walk_south.call()
	_check(rm.current_room == lobby and rm.current_technique == 0, "open return portal leads south to the lobby")
	rm.activate(&"office")
	lobby.queue_free()
	office.queue_free()


## P2 safe: clue shows the code, keypad by touch and by API, wrong and right code, door, log.
func _check_safe(main: Node3D, office: Node3D) -> void:
	var safe: Node3D = office.get_node("SafeSlot/OfficeSafe")
	var clue: Label3D = office.get_node("CodeClue")
	var spaced := PackedStringArray()
	for ch: String in safe.code:
		spaced.append(ch)
	_check(clue.text == "SAFE\n" + " ".join(spaced), "code note shows the safe code (%s)" % clue.text.replace("\n", " "))

	# Touch key 5 with a hand sphere (radius 0.1): one press while held, again after pulling back.
	var poker := XRController3D.new()
	poker.tracker = &"test_poker"
	main.add_child(poker)
	var keypad: Node3D = safe.get_node("Keypad")
	var five: Vector2 = safe._key_center(4)
	var away := keypad.to_global(Vector3(five.x, five.y, -0.3))
	var touch := keypad.to_global(Vector3(five.x, five.y, -0.09))
	poker.global_position = away
	await _wait_physics()
	poker.global_position = touch
	await _wait_physics(4)
	_check(safe.entry == "5", "touching key 5 presses it once (entry '%s')" % safe.entry)
	poker.global_position = away
	await _wait_physics()
	poker.global_position = touch
	await _wait_physics()
	_check(safe.entry == "55", "pull back and touch again presses again (entry '%s')" % safe.entry)
	poker.queue_free()

	var results: Array[bool] = []
	safe.code_entered.connect(func(ok: bool) -> void: results.append(ok))
	safe.press("C")
	for k in ["1", "2", "3", "OK"]:
		safe.press(k)
	_check(results == [false] and not safe.is_open and safe.entry == "", "wrong code is rejected")

	var solved := [false]
	safe.solved.connect(func() -> void: solved[0] = true)
	var door: Node3D = safe.get_node("DoorHinge/Door")
	var closed_pos := door.global_position
	for ch: String in safe.code:
		safe.press(ch)
	safe.press("OK")
	await create_timer(1.5).timeout
	_check(safe.is_open and solved[0] and results == [false, true], "right code opens the safe")
	var swing := (door.global_position - closed_pos).dot(-safe.global_basis.z)
	_check(swing > 0.1, "door swings out towards the player (%.2f m)" % swing)
	var log_text := FileAccess.get_file_as_string(root.get_node("EventLogger").file_path)
	_check(log_text.contains("code_entered") and log_text.contains("puzzle_solved"),
		"code_entered and puzzle_solved are logged")
