extends "res://tests/walk_helpers.gd"
## Renders what you see at a few spots and saves PNGs (needs a window, not
## --headless). For checking crossings by eye. Owner: B (Narmeen).
##   godot --xr-mode off --path . -s tests/capture_views.gd -- <out_dir> <shot>
## shots: portal_cross (walking through the kitchen door, head pitched down
## 20 degrees), corridor_back (kitchen -> back to the lobby).
var out := "user://captures/"


func _snap(file: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out + file)
	print("saved ", out + file, "  room ", rm.current_room.room_id if rm.current_room else &"-",
			"  real ", cam.position.snapped(Vector3.ONE * 0.01))


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0].replace("\\", "/").trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(out)
	var shot := args[1] if args.size() > 1 else "corridor_back"
	match shot:
		"portal_cross":
			await _start(0)
			await _portal_cross()
		"corridor_back":
			await _start(1)
			await _corridor_back()
	quit()


func _portal_cross() -> void:
	for run in [0]:
		await _walk(Vector2(0.0, 0.5), 20)
		await _settle()
		cam.rotation = Vector3(deg_to_rad(-20.0), 0.0, 0.0)
		for z in [0.2, 0.06, 0.02, 0.0, -0.03, -0.055]:
			cam.position = Vector3(0.0, 1.65, z)
			for i in 4:
				await physics_frame
			await _snap("portal_z%+.3f.png" % z)
		await _walk(Vector2(0.0, -0.4), 10)
		cam.rotation = Vector3.ZERO
		await _walk(Vector2(0.0, 0.5), 20)  # back to the lobby
		await _settle()


func _corridor_back() -> void:
	tracking = false
	for p in [Vector2(0, 0.3), Vector2(0, -0.1), Vector2(0, -0.6)]:
		await _walk(p, 15)
	await _wait_room(&"corridor_kitchen")
	for p in [Vector2(0.64, -0.55), Vector2(0.64, 0.6), Vector2(0, 0.6), Vector2(0, 0.15)]:
		await _walk(p, 15)
	await _wait_room(&"kitchen")
	await _walk(Vector2(0, -0.6), 20)
	await _settle()
	# [real x, real z, yaw degrees (180 = facing south / back to the lobby), file]
	var shots := [
		[0.0, -0.7, 180.0, "1_kitchen_door_back"],
		[0.0, 0.3, 225.0, "2_in_booth_side_door"],
		[0.0, 0.55, 225.0, "3_booth_after_swap"],
		[0.64, 0.75, 0.0, "4_lane_looking_north"],
		[0.64, -0.6, 180.0, "5_lane_looking_south"],
	]
	for sh in shots:
		cam.position = Vector3(sh[0], 1.65, sh[1])
		cam.rotation = Vector3(deg_to_rad(-8.0), deg_to_rad(sh[2]), 0)
		for k in 40:
			await physics_frame
		await _snap("%s.png" % sh[3])
