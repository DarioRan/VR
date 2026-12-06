extends "res://tests/walk_helpers.gd"
## Walks the CORRIDOR layout: every corridor both ways, every piece, the
## portrait. Checks that rooms and corridors only swap while both airlock doors
## are shut, and that the routes never walk you into a wall.
## Run from the project folder:
##   godot --headless --xr-mode off --path . -s tests/corridor_walk_test.gd
## Exit code = number of failed checks. Owner: B (Narmeen).
const SX := {"L": -0.8333, "C": 0.0, "R": 0.8333}
## corridor id -> [south room, north room, slot, side] (as in build_apartment.gd)
const CORRIDORS := {
	&"corridor_bedroom": [&"lobby", &"bedroom", "L", 1.0],
	&"corridor_kitchen": [&"lobby", &"kitchen", "C", 1.0],
	&"corridor_living_room": [&"lobby", &"living_room", "R", -1.0],
	&"corridor_main_bathroom": [&"main_bathroom", &"bedroom", "R", -1.0],
	&"corridor_bathroom": [&"bathroom", &"living_room", "L", 1.0],
}
var swaps := 0
var open_swaps: Array[String] = []


func _airlock(a: StringName, b: StringName) -> Node:
	for n in app.find_children("Airlock_*", "", true, false):
		if (n.from_room == a and n.to_room == b) or (n.from_room == b and n.to_room == a):
			return n
	return null


var _prev: StringName = &""
func _on_entered(id: StringName, _t) -> void:
	swaps += 1
	var lock := _airlock(_prev, id)
	if lock != null:
		var outer = lock.get_node("Outer")
		var inner = lock.get_node("Inner")
		if not (outer.is_closed() and inner.is_closed()):
			open_swaps.append("%s->%s" % [_prev, id])
	_prev = id


## South room -> its corridor -> north room.
func _south_to_north(cid: StringName) -> void:
	var c: Array = CORRIDORS[cid]
	var sx: float = SX[c[2]]
	var lane: float = sx + c[3] * 0.55
	await _walk(Vector2(sx, 0.3))
	tracking = true
	await _walk(Vector2(sx, -0.1), 15)
	await _walk(Vector2(sx, -0.45), 15)
	_check(await _wait_room(cid), "%s -> %s (behind closed doors)" % [c[0], cid])
	await _walk(Vector2(lane, -0.35), 15)
	await _walk(Vector2(lane, 0.6), 40)
	await _walk(Vector2(sx, 0.6), 15)
	await _walk(Vector2(sx, 0.15), 15)
	_check(await _wait_room(c[1]), "%s -> %s" % [cid, c[1]])
	await _walk(Vector2(sx, -0.4), 20)
	tracking = false


## North room -> its corridor -> south room.
func _north_to_south(cid: StringName) -> void:
	var c: Array = CORRIDORS[cid]
	var sx: float = SX[c[2]]
	var lane: float = sx + c[3] * 0.55
	await _walk(Vector2(sx, -0.4))
	tracking = true
	await _walk(Vector2(sx, 0.6), 35)
	_check(await _wait_room(cid), "%s -> %s (behind closed doors)" % [c[1], cid])
	await _walk(Vector2(lane, 0.6), 15)
	await _walk(Vector2(lane, -0.35), 40)
	await _walk(Vector2(sx, -0.45), 15)
	await _walk(Vector2(sx, -0.1), 15)
	_check(await _wait_room(c[0]), "%s -> %s" % [cid, c[0]])
	await _walk(Vector2(sx, 0.3), 20)
	tracking = false


func _initialize() -> void:
	await _start(1)
	_check(rm.current_room != null and rm.current_room.room_id == &"lobby", "corridor layout starts in the lobby")
	_prev = rm.current_room.room_id
	rm.room_entered.connect(_on_entered)
	_check(app.find_children("Airlock_*", "", true, false).size() == 10, "10 airlocks (2 per corridor)")
	var p: Node3D

	# Kitchen and back
	await _south_to_north(&"corridor_kitchen")
	p = await _take_piece()
	await _north_to_south(&"corridor_kitchen")
	_place(p)

	# Bedroom, main bathroom (through the bedroom), back
	await _south_to_north(&"corridor_bedroom")
	p = await _take_piece()
	await _north_to_south(&"corridor_main_bathroom")
	_check(rm.current_room.room_id == &"main_bathroom", "reached the main bathroom")
	var p2: Node3D = await _take_piece()
	await _south_to_north(&"corridor_main_bathroom")
	await _north_to_south(&"corridor_bedroom")
	_check(rm.current_room.room_id == &"lobby", "back in the lobby with two pieces")
	_place(p)
	_place(p2)

	# Living room, bathroom (through the living room), back
	await _south_to_north(&"corridor_living_room")
	p = await _take_piece()
	await _north_to_south(&"corridor_bathroom")
	_check(rm.current_room.room_id == &"bathroom", "reached the bathroom")
	p2 = await _take_piece()
	await _south_to_north(&"corridor_bathroom")
	await _north_to_south(&"corridor_living_room")
	_check(rm.current_room.room_id == &"lobby", "back in the lobby with two pieces")
	_place(p)
	_place(p2)
	_check(frame.attached.size() == 5, "portrait complete (5 pieces)")
	_check(app.pieces_placed() == 5, "layout counts 5 pieces placed")

	_check(open_swaps.is_empty(), "every room/corridor swap happened behind two shut doors (%d swaps, open: %s)" % [swaps, open_swaps])
	_check(max_route_fade < 0.3, "the routes through doors and corridors never walk into a wall (max fade %.2f, %s)" % [max_route_fade, fade_where])
	_check(max_jump < 0.08, "biggest view step per frame %.3f m (no jumps)" % max_jump)
	print("FAILURES: ", fails)
	quit(fails)
