extends "res://tests/walk_helpers.gd"
## Walks the HUB layout: from the lobby (the hub) through each of its 5 doors,
## takes every piece back to the portrait. Checks that only one door is open at
## a time, that a room is only swapped behind closed doors, that the hub stays
## visible next to the open room, and that the routes never walk into a wall.
## Run from the project folder:
##   godot --headless --xr-mode off --path . -s tests/hub_walk_test.gd
## Exit code = number of failed checks. Owner: B (Narmeen).
var doors: Node
var swaps := 0
var open_swaps: Array[String] = []
var max_open := 0


func _leaves() -> Array:
	var out := []
	for i in doors.rooms.size():
		out.append(doors.get_node("Door%d" % i))
	return out


func _on_entered(id: StringName, _t) -> void:
	swaps += 1
	for leaf in _leaves():
		if not leaf.is_closed():
			open_swaps.append(String(id))
			return


func _physics_tick() -> void:
	var n := 0
	for leaf in _leaves():
		if not leaf.is_closed():
			n += 1
	max_open = maxi(max_open, n)


func _visit(i: int) -> Node3D:
	var id: StringName = doors.rooms[i]
	var x: float = doors.door_x[i]
	await _walk(Vector2(x * 0.3, 0.85))
	tracking = true
	await _walk(Vector2(x, 0.3), 25)
	_check(await _wait_room(id), "walking up to hub door %d loads the %s behind it" % [i, id])
	var leaf: Node3D = doors.get_node("Door%d" % i)
	for f in 30:
		await physics_frame
	_check(leaf.is_open(), "%s: its door opens" % id)
	await _walk(Vector2(x, -0.3), 25)
	var hub: Node3D = rm.get_room(&"lobby")
	_check(app.occupied_room() == id and hub.visible, "inside the %s, the hub still visible behind the door" % id)
	tracking = false
	var piece: Node3D = await _take_piece()
	await _walk(Vector2(x, -0.3))
	tracking = true
	await _walk(Vector2(x, 0.3), 25)
	_check(app.occupied_room() == &"lobby", "back through the door: in the hub")
	await _walk(Vector2(x * 0.3, 0.85), 25)  # back towards the middle (the bench is by door 0)
	_check(await _wait_room(&"lobby"), "walking away closes the door, %s unloaded" % id)
	_check(leaf.is_closed(), "%s: its door is shut" % id)
	tracking = false
	return piece


func _initialize() -> void:
	await _start(2)
	_check(rm.current_room != null and rm.current_room.room_id == &"lobby", "hub layout starts in the lobby (the hub)")
	doors = app.find_child("HubDoors", true, false)
	_check(doors != null and doors.rooms.size() == 5, "the hub has 5 doors")
	rm.room_entered.connect(_on_entered)
	physics_frame.connect(_physics_tick)
	for leaf in _leaves():
		_check(leaf.is_closed(), "%s starts closed" % leaf.name)
	# Doors in the order a visitor might choose; every room only through the hub.
	for i in [2, 0, 1, 3, 4]:
		var p: Node3D = await _visit(i)
		await _walk(Vector2(0.0, 0.8))
		_place(p)
	_check(frame.attached.size() == 5, "portrait complete (5 pieces)")
	_check(app.pieces_placed() == 5, "layout counts 5 pieces placed")
	_check(max_open <= 1, "never more than one hub door open (max %d)" % max_open)
	_check(open_swaps.is_empty(), "rooms only swapped behind closed doors (%d swaps, open: %s)" % [swaps, open_swaps])
	_check(max_route_fade < 0.3, "the routes through the hub doors never walk into a wall (max fade %.2f, %s)" % [max_route_fade, fade_where])
	_check(max_jump < 0.08, "biggest view step per frame %.3f m (no jumps)" % max_jump)
	print("FAILURES: ", fails)
	quit(fails)
