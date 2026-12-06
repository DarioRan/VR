extends Node
## Measures one trial (one technique, one participant). Owner: B (Narmeen).
##
## Quantitative measures, all from the head and the game state:
##   duration_s              start of the trial to the last portrait piece (or abort)
##   completed               1 if all 5 pieces are in the portrait
##   pieces_placed           pieces in the portrait at the end
##   safes_opened, wrong_codes
##   boundary_hits           times the head left the real square minus 0.2 m
##                           (same rule as BoundaryMonitor), boundary_time_s outside
##   wall_entries            times the head went into a virtual wall / furniture
##                           (WallFade more than half dark), wall_time_s inside
##   room_entries            moves into another room (corridors not counted)
##   rooms_visited           different rooms seen from the inside (of 6)
##   corridor_entries, corridor_time_s   CORRIDOR layout only
##   real_distance_m         walked on the real floor
##   virtual_distance_m      covered in the apartment (stride gain included)
##   fps_mean, fps_min       frames per second (min over 1 s windows)
##   recenters               recalibrations during the trial

var running := false

var _layout: Node
var _camera: XRCamera3D
var _fade: Node
var _t0_ms := 0
var _stats := {}
var _last_real := Vector3.INF
var _last_virtual := Vector3.INF
var _outside := false
var _in_wall := false
var _room: StringName = &""
var _rooms_seen := {}
var _fps_frames := 0
var _fps_time := 0.0
var _all_frames := 0
var _all_time := 0.0


func start(layout: Node, camera: XRCamera3D, wall_fade: Node) -> void:
	_layout = layout
	_camera = camera
	_fade = wall_fade
	_t0_ms = Time.get_ticks_msec()
	_stats = {
		"safes_opened": 0, "wrong_codes": 0,
		"boundary_hits": 0, "boundary_time_s": 0.0,
		"wall_entries": 0, "wall_time_s": 0.0,
		"room_entries": 0, "corridor_entries": 0, "corridor_time_s": 0.0,
		"real_distance_m": 0.0, "virtual_distance_m": 0.0,
		"fps_min": INF, "recenters": 0,
	}
	_last_real = Vector3.INF
	_last_virtual = Vector3.INF
	_outside = false
	_in_wall = false
	_room = &""
	_rooms_seen = {}
	_fps_frames = 0
	_fps_time = 0.0
	_all_frames = 0
	_all_time = 0.0
	if not EventLogger.event_logged.is_connected(_on_event):
		EventLogger.event_logged.connect(_on_event)
	running = true


## Stops and returns the measures (ordered, ready for the CSV).
func stop(completed: bool) -> Dictionary:
	running = false
	if EventLogger.event_logged.is_connected(_on_event):
		EventLogger.event_logged.disconnect(_on_event)
	var pieces := 0
	if is_instance_valid(_layout) and _layout.has_method(&"pieces_placed"):
		pieces = _layout.call(&"pieces_placed")
	var fps_min: float = _stats.fps_min
	return {
		"duration_s": snappedf((Time.get_ticks_msec() - _t0_ms) / 1000.0, 0.1),
		"completed": 1 if completed else 0,
		"pieces_placed": pieces,
		"safes_opened": _stats.safes_opened,
		"wrong_codes": _stats.wrong_codes,
		"boundary_hits": _stats.boundary_hits,
		"boundary_time_s": snappedf(_stats.boundary_time_s, 0.1),
		"wall_entries": _stats.wall_entries,
		"wall_time_s": snappedf(_stats.wall_time_s, 0.1),
		"room_entries": _stats.room_entries,
		"rooms_visited": _rooms_seen.size(),
		"corridor_entries": _stats.corridor_entries,
		"corridor_time_s": snappedf(_stats.corridor_time_s, 0.1),
		"real_distance_m": snappedf(_stats.real_distance_m, 0.01),
		"virtual_distance_m": snappedf(_stats.virtual_distance_m, 0.01),
		"fps_mean": snappedf(_all_frames / maxf(_all_time, 0.001), 0.1),
		"fps_min": snappedf(fps_min if fps_min != INF else 0.0, 0.1),
		"recenters": _stats.recenters,
	}


func _process(delta: float) -> void:
	if not running:
		return
	_all_frames += 1
	_all_time += delta
	_fps_frames += 1
	_fps_time += delta
	if _fps_time >= 1.0:
		_stats.fps_min = minf(_stats.fps_min, _fps_frames / _fps_time)
		_fps_frames = 0
		_fps_time = 0.0


func _physics_process(delta: float) -> void:
	if not running or _camera == null:
		return
	var real := _camera.position
	var virtual := _camera.global_position
	# Distances; jumps over 0.5 m in one frame are recenters or swaps, not walking.
	if _last_real != Vector3.INF:
		var dr := Vector2(real.x - _last_real.x, real.z - _last_real.z).length()
		if dr < 0.5:
			_stats.real_distance_m += dr
		var dv := Vector2(virtual.x - _last_virtual.x, virtual.z - _last_virtual.z).length()
		if dv < 0.5:
			_stats.virtual_distance_m += dv
	_last_real = real
	_last_virtual = virtual
	# Boundary (same rule as BoundaryMonitor)
	var outside := not PlayArea.is_inside(real)
	if outside and not _outside:
		_stats.boundary_hits += 1
	_outside = outside
	if outside:
		_stats.boundary_time_s += delta
	# Walls and furniture
	var amount: float = _fade.get(&"amount") if _fade != null else 0.0
	var in_wall := amount > 0.5
	if in_wall and not _in_wall:
		_stats.wall_entries += 1
	_in_wall = in_wall
	if in_wall:
		_stats.wall_time_s += delta
	# Rooms
	var room: StringName = &""
	if is_instance_valid(_layout) and _layout.has_method(&"occupied_room"):
		room = _layout.call(&"occupied_room")
	var corridor := String(room).begins_with("corridor_")
	if corridor:
		_stats.corridor_time_s += delta
	if room != _room and room != &"":
		if _room != &"":
			if corridor:
				_stats.corridor_entries += 1
			else:
				_stats.room_entries += 1
		if not corridor:
			_rooms_seen[room] = true
		_room = room


func _on_event(event_name: String, data: Dictionary) -> void:
	match event_name:
		"code_entered":
			if not data.get("ok", false):
				_stats.wrong_codes += 1
		"puzzle_solved":
			if String(data.get("id", "")).begins_with("safe_"):
				_stats.safes_opened += 1
		"recentered":
			_stats.recenters += 1
