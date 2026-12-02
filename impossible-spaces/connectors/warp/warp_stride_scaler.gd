class_name WarpStrideScaler
extends StrideScaler
## StrideScaler that also follows a WarpRoom's stride curve. Owner: B (Narmeen).
## Prototype: the test scene swaps the rig's StrideScaler script for this one,
## so Ahmed's stride_scaler.gd stays as it is. Other rooms work as before.
##
## In a WarpRoom: origin = base + (warp(head) - head), so the head lands at
## warp(head) in the room. current_gain shows the local gain (debug HUD).
## The global cap (max_gain) is not applied to the curve yet.


func _physics_process(delta: float) -> void:
	var room := RoomManager.current_room as WarpRoom
	if room == null or not enabled or _camera == null:
		super(delta)
		return
	var p := _camera.position
	var v := room.warp(p)
	var offset := Vector3(v.x - p.x, 0.0, v.z - p.z)
	_origin.global_transform = Transform3D(_base.basis, _base.origin + _base.basis * offset)
	current_gain = room.local_gain(p)
	_waiting_for_dark = false


## Tells Portal that this scaler applies WarpRoom curves.
func follows_warp() -> bool:
	return true
