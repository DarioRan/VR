extends SceneTree
## The study app from name to saved CSV rows, as the panel buttons would drive it.
## Writes to user://study_test/ (wiped first), never to the real study data.
## Run from the project folder:
##   godot --headless --xr-mode off --path . -s tests/study_flow_test.gd
## Exit code = number of failed checks. Owner: B (Narmeen).
const StudyData = preload("res://study/study_data.gd")
const DIR := "user://study_test/"
var fails := 0
var main: Node3D
var cam: XRCamera3D


func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1
	print("PASS  " if ok else "FAIL  ", what)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame


func _press(id: String) -> void:
	main._on_pressed(id)
	await process_frame


func _wipe() -> void:
	var d := DirAccess.open(DIR)
	if d != null:
		for f in d.get_files():
			d.remove(f)


func _initialize() -> void:
	root.size = Vector2i(1152, 648)
	StudyData.dir = DIR
	_wipe()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _frames(5)
	cam = main.get_node("XROrigin3D/XRCamera3D")
	_check(main.state == main.State.NAME, "starts by asking for the name")

	# 1. Name on the panel keyboard
	for k in ["key_A", "key_D", "key_A", "space", "key_L", "key_X", "back", "key_O"]:
		await _press(k)
	_check(main._name == "Ada lo", "typed 'Ada lo' with the panel keys (%s)" % main._name)
	await _press("ok")
	_check(main.state == main.State.CHOOSE and main.participant.id == "P01", "OK -> participant P01, technique choice")
	var people := StudyData.read_csv(DIR + "participants.csv")
	_check(people.size() == 1 and people[0].name == "Ada lo" and people[0].participant_id == "P01"
			and people[0].order == "PORTAL-CORRIDOR-HUB", "participants.csv: P01, Ada lo, order PORTAL-CORRIDOR-HUB")

	# 2. Corridors, aborted after stepping out of the boundary twice
	await _press("tech_1")
	_check(main.state == main.State.READY, "Corridors -> the start page")
	var panel: Node3D = main.get_node("Panel")
	var gap := func() -> float:
		var v: Vector3 = panel.global_position - cam.global_position
		return Vector2(v.x, v.z).length()
	_check(gap.call() > 0.6, "the start page is in front of you, not in your face (%.2f m)" % gap.call())
	cam.position = Vector3(panel.global_position.x, 1.65, panel.global_position.z + 0.2)  # walk up to it
	await _frames(3)
	_check(gap.call() > 0.6, "walk up to the panel: it moves back to a comfortable distance (%.2f m)" % gap.call())
	cam.position = Vector3(0.0, 1.65, 0.77)
	await _frames(3)
	await _press("start")
	_check(main.state == main.State.TRIAL and main.layout != null and main.layout.name == "CorridorApartment",
			"Start -> the corridor apartment")
	await _frames(10)
	_check(root.get_node("RoomManager").current_room != null and root.get_node("RoomManager").current_room.room_id == &"lobby", "the trial starts in the lobby")
	for i in 2:
		cam.position = Vector3(0.0, 1.65, 0.77)
		await _frames(5)
		cam.position = Vector3(1.2, 1.65, 0.77)  # past the 0.2 m margin of the 2.5 m square
		await _frames(5)
	cam.position = Vector3(0.0, 1.65, 0.77)
	await _frames(5)
	main.end_trial(false)  # = End key / hold B
	await _frames(2)
	_check(main.state == main.State.QUESTIONS and main.layout == null, "abort -> the apartment is gone, questions start")
	for v in [4, 3, 2, 1, 5, 1, 2, 4]:
		await _press("likert_%d" % v)
	_check(main.state == main.State.CHOOSE, "8 answers -> back to the technique choice")
	var rows := StudyData.read_csv(DIR + "results_CORRIDOR.csv")
	_check(rows.size() == 1, "results_CORRIDOR.csv has one row")
	if rows.size() == 1:
		var r: Dictionary = rows[0]
		_check(r.participant_id == "P01" and r.technique == "CORRIDOR" and r.trial_index == "1" and r.completed == "0",
				"row: P01, CORRIDOR, trial 1, not completed")
		_check(r.boundary_hits == "2" and float(r.boundary_time_s) > 0.0, "row: 2 boundary hits (%s, %s s outside)" % [r.boundary_hits, r.boundary_time_s])
		_check(r.q_presence == "4" and r.q_sick == "1" and r.q_spacious == "5" and r.q_enjoy == "4", "row: the answers are stored")
		_check(not r.values().has("Ada lo") and not r.has("name"), "row has no name (pseudonymous)")
		for k in ["duration_s", "wall_entries", "real_distance_m", "virtual_distance_m", "fps_mean", "rooms_visited"]:
			_check(r.has(k), "row has %s (%s)" % [k, r.get(k, "-")])
	_check(StudyData.read_csv(DIR + "results_all.csv").size() == 1, "results_all.csv has the same row")
	_check(StudyData.done_techniques("P01") == [1], "P01 has done Corridors")

	# 3. Portals, completed: the portrait triggers the questions by itself
	await _press("tech_0")
	await _press("start")
	await _frames(10)
	_check(main.layout != null and main.layout.name == "Apartment" or main.layout.get(&"technique") == 0,
			"Start -> the portal apartment (%s)" % main.layout.name)
	var frame: Node3D = get_first_node_in_group("portrait_frame")
	for piece in main.layout._pieces:
		var idx: int = frame.PIECES.find(piece.piece_id)
		piece.global_position = frame.to_global(frame.slot_position(idx))
		frame.try_attach(piece, piece.piece_id)
	await _frames(3)
	_check(main.state == main.State.QUESTIONS, "portrait complete -> the trial ends by itself")
	for v in [5, 5, 4, 4, 3, 1, 1, 5]:
		await _press("likert_%d" % v)
	rows = StudyData.read_csv(DIR + "results_PORTAL.csv")
	_check(rows.size() == 1 and rows[0].completed == "1" and rows[0].pieces_placed == "5" and rows[0].trial_index == "2",
			"results_PORTAL.csv: completed, 5 pieces, trial 2")
	_check(StudyData.read_csv(DIR + "results_all.csv").size() == 2, "results_all.csv has both trials")

	# 4. A second participant gets the next counterbalanced order
	await _press("new")
	_check(main.state == main.State.NAME and main._name == "", "New participant -> empty name page")
	for k in ["key_B", "key_O"]:
		await _press(k)
	await _press("ok")
	_check(main.participant.id == "P02" and main.participant.order == [1, 2, 0], "P02 gets order CORRIDOR-HUB-PORTAL")
	_check(StudyData.done_techniques("P02").is_empty(), "P02 has nothing done yet")

	_wipe()
	print("FAILURES: ", fails)
	quit(fails)
