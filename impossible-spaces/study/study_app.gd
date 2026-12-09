extends Node3D
## The study app: main.tscn's root. Owner: B (Narmeen).
##
## Flow per participant:
##   1. NAME      type your name on the panel keyboard (desktop: just type, Enter)
##   2. CHOOSE    pick a technique: Portals, Corridors or Central hub. The panel
##                suggests a counterbalanced order (study_data.gd ORDERS).
##   3. READY     walk to the green circle (the lobby's start spot, in front of
##                the portrait), then Start. (desktop: Enter)
##   4. TRIAL     the apartment in that technique: open the 5 safes, bring the 5
##                pieces to the portrait. Ends when the portrait is complete.
##                Abort to the questions: desktop End.
## Restart at any time: hold the right B button 1 s (desktop: Home). Drops the
## running trial (not saved) and goes back to 1 (NAME) in the start space.
##   5. QUESTIONS 8 statements, 1 (strongly disagree) to 5 (strongly agree)
##                (desktop: 1-5). Then the trial is saved and you are back at 2.
## Data: study/study_data.gd (CSV files in user://study/), measures:
## study/study_recorder.gd, every event: EventLogger (user://logs/).

const StudyData = preload("res://study/study_data.gd")
const UIPanel = preload("res://study/ui_panel.gd")
const Recorder = preload("res://study/study_recorder.gd")

const LAYOUTS := ["res://apartment/layouts/portal.tscn",
		"res://apartment/layouts/corridor.tscn", "res://apartment/layouts/hub.tscn"]
## Real spot where every trial starts: the lobby, in front of the portrait,
## facing the doors (north).
const START := Vector2(0.0, 0.77)
const START_RADIUS := 0.3
## How far from the circle's centre Start still works (metres): generous, the
## circle is a target, not a test.
const START_TOLERANCE := 0.6
const QUESTIONS := [
	["q_presence", "I felt like I was really inside the apartment."],
	["q_natural", "Going from one room to the next felt natural."],
	["q_oriented", "I always knew where I was in the apartment."],
	["q_floorplan", "I could draw the apartment's floor plan from memory."],
	["q_spacious", "The rooms felt spacious, not cramped."],
	["q_sick", "I felt dizzy, sick or uncomfortable."],
	["q_effort", "Finding my way around took a lot of effort."],
	["q_enjoy", "I enjoyed walking through the apartment."],
]
const LIKERT := ["1\nStrongly disagree", "2\nDisagree", "3\nNeutral", "4\nAgree", "5\nStrongly agree"]
const KEY_ROWS := ["QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM"]

enum State { NAME, CHOOSE, READY, TRIAL, QUESTIONS }

var state: State = State.NAME
var participant: Dictionary = {}
var technique := 0
var layout: Node = null
var last_result: Dictionary = {}
## Tests: keep the apartment loaded when the portrait is complete.
var end_on_finish := true

var _name := ""
var _question := 0
var _answers := {}
var _metrics := {}
var _started := ""
var _restart_hold := 0.0
var _restart_armed := true  # release B before the next restart can trigger
## Seconds to hold the right B button to restart.
const RESTART_HOLD := 1.0

@onready var _origin: XROrigin3D = $XROrigin3D
@onready var _camera: XRCamera3D = $XROrigin3D/XRCamera3D
@onready var _world: Node3D = $World
@onready var _fade: Node = $WallFade
var _panel: Node3D
var _menu: Node3D
var _recorder: Node


func _ready() -> void:
	_origin.add_to_group(&"xr_origin")
	for hand in [&"LeftHand", &"RightHand"]:
		var c := _origin.get_node_or_null(NodePath(hand))
		if c != null:
			c.add_to_group(&"portrait_hands")
	_menu = _build_menu_world()
	add_child(_menu)
	_panel = UIPanel.new()
	_panel.name = "Panel"
	add_child(_panel)
	_panel.pressed.connect(_on_pressed)
	_recorder = Recorder.new()
	_recorder.name = "Recorder"
	add_child(_recorder)
	if not _headset_running():
		_camera.position = Vector3(0.0, 1.43, 0.3)
		_camera.rotation = Vector3.ZERO
	_show_name.call_deferred()


# ------------------------------------------------------------------ pages

func _show_name() -> void:
	state = State.NAME
	_menu.visible = true
	_panel.visible = true
	var buttons := []
	var key := Vector2(0.085, 0.075)
	for r in KEY_ROWS.size():
		var row: String = KEY_ROWS[r]
		var y := 0.03 - r * 0.092
		var x0 := -(row.length() - 1) * 0.095 * 0.5 - (0.05 if r == 2 else 0.0)
		for i in row.length():
			buttons.append({"id": "key_" + row[i], "text": row[i], "pos": Vector2(x0 + i * 0.095, y), "size": key})
	buttons.append({"id": "back", "text": "Del", "pos": Vector2(0.38, 0.03 - 2 * 0.092), "size": Vector2(0.13, 0.075)})
	buttons.append({"id": "space", "text": "Space", "pos": Vector2(-0.12, -0.26), "size": Vector2(0.45, 0.075)})
	buttons.append({"id": "ok", "text": "OK", "pos": Vector2(0.3, -0.26), "size": Vector2(0.22, 0.075),
			"enabled": not _name.strip_edges().is_empty()})
	_panel.show_page("Welcome!", _name_text(), buttons)
	_panel.place_in_front(_camera)


func _name_text() -> String:
	return "Please type your name:\n%s_" % _name


func _show_choose(message: String = "") -> void:
	state = State.CHOOSE
	_menu.visible = true
	_panel.visible = true
	var done := StudyData.done_techniques(participant.id)
	var order: Array = participant.order
	var next := -1
	for t in order:
		if not done.has(t):
			next = t
			break
	var buttons := []
	for t in 3:
		var text: String = StudyData.TECHNIQUE_NAMES[t]
		if done.has(t):
			text += "\n(done)"
		elif t == next:
			text += "\n(next)"
		buttons.append({"id": "tech_%d" % t, "text": text, "pos": Vector2(-0.36 + t * 0.36, -0.02),
				"size": Vector2(0.32, 0.2), "done": done.has(t), "font": 34})
	buttons.append({"id": "new", "text": "New participant", "pos": Vector2(0.0, -0.27), "size": Vector2(0.42, 0.08)})
	var order_names := " > ".join(order.map(func(t: int) -> String: return StudyData.TECHNIQUE_NAMES[t]))
	var body := "%sChoose how the rooms are connected.\nSuggested order: %s" % [
			message + "\n" if message != "" else "", order_names]
	if done.size() == 3:
		body = "%sAll three done, thank you! Take the headset off,\nor press New participant." % (
				message + "\n" if message != "" else "")
	_panel.show_page("Hello %s (%s)" % [participant.name, participant.id], body, buttons)
	_panel.place_in_front(_camera)


func _show_ready() -> void:
	state = State.READY
	_menu.visible = true
	_panel.visible = true
	var body := ("Task: find the 5 portrait pieces, one in each room's safe.\n" +
			"Press the red button to see the safe's code, type it on the safe,\n" +
			"take the piece and put it in the lobby portrait.\n\n" +
			"Walk to the green circle, then press Start.")
	_panel.show_page(StudyData.TECHNIQUE_NAMES[technique], body,
			[{"id": "start", "text": "Start", "pos": Vector2(0.0, -0.25), "size": Vector2(0.3, 0.1)},
			{"id": "cancel", "text": "Back", "pos": Vector2(-0.38, -0.25), "size": Vector2(0.2, 0.1)}])
	_panel.place_in_front(_camera)


func _show_question(i: int) -> void:
	state = State.QUESTIONS
	_question = i
	var buttons := []
	for k in 5:
		buttons.append({"id": "likert_%d" % (k + 1), "text": LIKERT[k], "pos": Vector2(-0.42 + k * 0.21, -0.14),
				"size": Vector2(0.19, 0.18), "font": 26})
	_panel.show_page("Question %d of %d" % [i + 1, QUESTIONS.size()], "\n" + QUESTIONS[i][1], buttons)
	if i == 0:
		_panel.place_in_front(_camera)


# ------------------------------------------------------------------ actions

func _on_pressed(id: String) -> void:
	match state:
		State.NAME:
			if id.begins_with("key_"):
				_type(id.substr(4))
			elif id == "space":
				_type(" ")
			elif id == "back":
				_backspace()
			elif id == "ok":
				_confirm_name()
		State.CHOOSE:
			if id.begins_with("tech_"):
				technique = int(id.substr(5))
				_show_ready()
			elif id == "new":
				_name = ""
				participant = {}
				_show_name()
		State.READY:
			if id == "start":
				if _in_start_circle() or not _headset_running():
					begin_trial()
				else:
					_panel.set_body("Please stand in the green circle first,\nthen press Start.")
			elif id == "cancel":
				_show_choose()
		State.QUESTIONS:
			if id.begins_with("likert_"):
				answer(int(id.substr(7)))


func _type(ch: String) -> void:
	if _name.length() >= 24:
		return
	_name += ch if _name.is_empty() else ch.to_lower()
	_show_name()


func _backspace() -> void:
	_name = _name.left(-1)
	_show_name()


func _confirm_name() -> void:
	if _name.strip_edges().is_empty():
		return
	participant = StudyData.add_participant(_name)
	EventLogger.set_participant(participant.id)
	_show_choose()


## Loads the technique's apartment and starts measuring. Returns the layout.
func begin_trial() -> Node:
	if participant.is_empty():
		participant = {"id": "P00", "name": "test", "order": [0, 1, 2]}
		EventLogger.set_participant(participant.id)
	state = State.TRIAL
	# The apartment's doors follow your real floor position: undo any debug
	# joystick move so what you see lines up with where you really stand.
	var stride := _origin.get_node_or_null(^"StrideScaler")
	if stride != null and stride.has_method(&"reset_base"):
		stride.call(&"reset_base")
	_menu.visible = false
	_panel.visible = false
	layout = (load(LAYOUTS[technique]) as PackedScene).instantiate()
	_world.add_child(layout)
	_fade.call(&"clear_cache")
	if end_on_finish:
		layout.connect(&"finished", end_trial.bind(true))
	_started = Time.get_datetime_string_from_system()
	EventLogger.log_event("trial_start", {"technique": StudyData.TECHNIQUES[technique]})
	_recorder.start(layout, _camera, _fade)
	return layout


## Ends the trial (completed: all pieces placed) and starts the questions.
func end_trial(completed: bool) -> void:
	if state != State.TRIAL:
		return
	_metrics = _recorder.stop(completed)
	EventLogger.log_event("trial_end", {"technique": StudyData.TECHNIQUES[technique], "completed": completed})
	if layout != null:
		layout.queue_free()
		layout = null
	RoomManager.current_room = null
	_answers = {}
	_menu.visible = true
	_panel.visible = true
	_show_question(0)


## Answer the current question (1..5).
func answer(value: int) -> void:
	if state != State.QUESTIONS:
		return
	_answers[QUESTIONS[_question][0]] = value
	if _question + 1 < QUESTIONS.size():
		_show_question(_question + 1)
		return
	var done := StudyData.done_techniques(participant.id)
	var row := {
		"participant_id": participant.id,
		"technique": StudyData.TECHNIQUES[technique],
		"trial_index": done.size() + 1,
		"started": _started,
	}
	row.merge(_metrics)
	for q in QUESTIONS:
		row[q[0]] = _answers.get(q[0], "")
	StudyData.save_result(row)
	last_result = row
	EventLogger.log_event("questionnaire_done", {"technique": StudyData.TECHNIQUES[technique]})
	_show_choose("Saved, thank you!")


# ------------------------------------------------------------------ input

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_HOME:
		restart()
		get_viewport().set_input_as_handled()
		return
	match state:
		State.NAME:
			if key.keycode >= KEY_A and key.keycode <= KEY_Z:
				_type(char(key.keycode))
			elif key.keycode == KEY_SPACE:
				_type(" ")
			elif key.keycode == KEY_BACKSPACE:
				_backspace()
			elif key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
				_confirm_name()
		State.CHOOSE:
			if key.keycode >= KEY_1 and key.keycode <= KEY_3:
				_on_pressed("tech_%d" % (key.keycode - KEY_1))
			elif key.keycode == KEY_N:
				_on_pressed("new")
		State.READY:
			if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
				begin_trial()
			elif key.keycode == KEY_ESCAPE:
				_show_choose()
		State.TRIAL:
			if key.keycode == KEY_END:
				end_trial(false)
		State.QUESTIONS:
			if key.keycode >= KEY_1 and key.keycode <= KEY_5:
				answer(key.keycode - KEY_0)
	if state != State.TRIAL:
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_check_restart_button(delta)
	if state != State.TRIAL:
		_keep_panel_comfortable()


## Hold the right B button RESTART_HOLD seconds: restart().
func _check_restart_button(delta: float) -> void:
	var right := _origin.get_node_or_null(^"RightHand") as XRController3D
	if right == null or not right.is_button_pressed(&"by_button"):
		_restart_hold = 0.0
		_restart_armed = true
		return
	if not _restart_armed:
		return
	_restart_hold += delta
	if _restart_hold >= RESTART_HOLD:
		_restart_armed = false
		restart()


## Back to the very start: drop any running trial (not saved), clear the name,
## and show the start space (green circle) with the name page.
func restart() -> void:
	if state == State.TRIAL:
		_recorder.stop(false)
		EventLogger.log_event("trial_end", {"technique": StudyData.TECHNIQUES[technique],
				"completed": false, "restarted": true})
	EventLogger.log_event("restart", {"from": State.keys()[state]})
	if layout != null:
		layout.queue_free()
		layout = null
	RoomManager.current_room = null
	var stride := _origin.get_node_or_null(^"StrideScaler")
	if stride != null and stride.has_method(&"reset_base"):
		stride.call(&"reset_base")
	_name = ""
	_answers = {}
	_question = 0
	_menu.visible = true
	_panel.visible = true
	_show_name()


# ------------------------------------------------------------------ helpers

## Menu pages: if you walked up to the panel (closer than 0.5 m), away from it
## (over 1.6 m) or turned away (over 75 degrees), it moves back in front of you.
func _keep_panel_comfortable() -> void:
	if not _panel.visible:
		return
	var to_panel := _panel.global_position - _camera.global_position
	to_panel.y = 0.0
	var look := -_camera.global_basis.z
	look.y = 0.0
	var d := to_panel.length()
	var off := 0.0
	if d > 0.01 and look.length() > 0.01:
		off = rad_to_deg(look.angle_to(to_panel))
	if d < 0.5 or d > 1.6 or off > 75.0:
		_panel.place_in_front(_camera)


## Where you appear to stand (global), so the debug joystick counts too: it
## slides the play area instead of moving your real position.
func _in_start_circle() -> bool:
	var p := _camera.global_position
	return Vector2(p.x - START.x, p.z - START.y).length() < START_TOLERANCE


func _headset_running() -> bool:
	var xr := XRServer.primary_interface
	return xr != null and xr.is_initialized() and xr.get_name() != "XRSimulator"


## The empty space shown between trials: the real 2.5 x 2.5 m floor with its
## edge, and the green start circle.
func _build_menu_world() -> Node3D:
	var root := Node3D.new()
	root.name = "MenuWorld"
	var size := PlayArea.SIZE
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	floor_mesh.mesh = plane
	floor_mesh.material_override = _unshaded(Color(0.18, 0.2, 0.24))
	root.add_child(floor_mesh)
	for s: float in [-1.0, 1.0]:
		for axis in 2:
			var edge := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(size.x, 0.01, 0.03) if axis == 0 else Vector3(0.03, 0.01, size.y)
			edge.mesh = box
			edge.material_override = _unshaded(Color(0.9, 0.9, 0.95))
			edge.position = Vector3(0, 0.005, s * size.y * 0.5) if axis == 0 else Vector3(s * size.x * 0.5, 0.005, 0)
			root.add_child(edge)
	var ring := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = START_RADIUS
	disc.bottom_radius = START_RADIUS
	disc.height = 0.01
	ring.mesh = disc
	ring.material_override = _unshaded(Color(0.2, 0.85, 0.35, 0.6))
	ring.position = Vector3(START.x, 0.01, START.y)
	root.add_child(ring)
	var arrow := Label3D.new()
	arrow.text = "START\n^ face this way ^"
	arrow.font_size = 64
	arrow.pixel_size = 0.0015
	arrow.rotation_degrees = Vector3(-90, 0, 0)
	arrow.position = Vector3(START.x, 0.02, START.y - 0.02)
	root.add_child(arrow)
	return root


static func _unshaded(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m
