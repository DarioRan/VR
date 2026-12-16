extends Node3D
signal portrait_completed
const PIECES = [&"bedroom", &"kitchen", &"bathroom", &"living_room", &"main_bathroom"]
## Release zone around the frame (half sizes in metres, frame space): 1 m wide
## frame plus margin, generous height, and up to 0.45 m in front of it.
const SNAP_HALF_EXTENTS := Vector3(0.75, 0.6, 0.45)
var attached: Dictionary = {}

func slot_position(index: int) -> Vector3:
	return Vector3((index - 2) * 0.2, 0, 0)

func try_attach(piece: Node3D, piece_id: StringName) -> bool:
	var index := PIECES.find(piece_id)
	if not is_visible_in_tree() or index < 0 or attached.has(piece_id):
		return false
	# Any release near the frame counts, whatever the piece's position or
	# orientation: it goes to its own slot and is turned to face the player.
	var local := to_local(piece.global_position)
	if absf(local.x) > SNAP_HALF_EXTENTS.x or absf(local.y) > SNAP_HALF_EXTENTS.y or absf(local.z) > SNAP_HALF_EXTENTS.z:
		return false
	var slot := slot_position(index)
	attached[piece_id] = piece
	piece.reparent(self)
	piece.transform = Transform3D(Basis.IDENTITY, slot)
	if attached.size() == PIECES.size():
		portrait_completed.emit()
	return true


