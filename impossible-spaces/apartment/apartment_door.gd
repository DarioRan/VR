extends Portal
## A door between two apartment rooms. Owner: B (Narmeen).
##
## A Portal built into its room's wall, on the real centre line (z = 0). Each
## room has its own door at the same real spot, so walking through takes you
## into the room behind it and the door stays in its wall on both sides.
##
## Doors are always open. "One piece at a time" (Sofia's portrait puzzle) is
## kept by piece.gd: you cannot pick up a second piece while holding one, so a
## door does not need to check it, and you can carry a piece from a bathroom
## back through the bedroom. A blocked door (need_piece_to_leave) says why.

const LOBBY := &"lobby"

## Sofia's stricter rule: back to the lobby only while carrying a piece (or once
## this room's piece is in the frame). Off by default: it traps visitors who
## just want to look around (tour mode) or cannot grab yet.
@export var need_piece_to_leave: bool = false

var _note: Label3D
var _note_timer: SceneTreeTimer


func notify_crossed(forward: bool = true) -> void:
	if not forward or RoomManager.current_room != get_parent():
		return
	var carried := get_tree().get_first_node_in_group("carried_portrait_piece")
	if to_room == LOBBY and need_piece_to_leave and carried == null and not _room_piece_done():
		_say("Bring this room's portrait piece\nback to the lobby")
		return
	if RoomManager.get_room(to_room) != null:
		super.notify_crossed(true)


func _room_piece_done() -> bool:
	var frame := get_tree().get_first_node_in_group("portrait_frame")
	if frame == null:
		return true  # no puzzle in this scene: doors are always open
	var attached: Variant = frame.get(&"attached")
	return attached is Dictionary and (attached as Dictionary).has(get_parent().get(&"room_id"))


## Short message in the door, on the room's side.
func _say(text: String) -> void:
	if _note == null:
		_note = Label3D.new()
		_note.pixel_size = 0.0022
		_note.font_size = 48
		_note.outline_size = 10
		_note.modulate = Color(1.0, 0.85, 0.4)
		_note.position = Vector3(0.0, 1.5, 0.05)
		add_child(_note)
	_note.text = text
	_note.visible = true
	_note_timer = get_tree().create_timer(3.0)
	var timer := _note_timer
	timer.timeout.connect(func() -> void:
		if _note_timer == timer and is_instance_valid(_note):
			_note.visible = false)
