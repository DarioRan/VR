extends Node3D
signal portrait_completed
const PIECES = [&"bedroom", &"kitchen", &"bathroom", &"living_room", &"main_bathroom"]
var attached: Dictionary = {}

func slot_position(index: int) -> Vector3:
	return Vector3((index - 2) * 0.2, 0, 0)

func try_attach(piece: Node3D, piece_id: StringName) -> bool:
	var index := PIECES.find(piece_id)
	if not is_visible_in_tree() or index < 0 or attached.has(piece_id):
		return false
	var slot := slot_position(index)
	if piece.global_position.distance_to(to_global(slot)) > 0.19:
		return false
	attached[piece_id] = piece
	piece.reparent(self)
	piece.transform = Transform3D(Basis.IDENTITY, slot)
	if attached.size() == PIECES.size():
		portrait_completed.emit()
	return true


