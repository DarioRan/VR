extends Node3D
const Piece = preload("res://lobby_prototype/piece.gd")
const Frame = preload("res://lobby_prototype/portrait_frame.gd")

func _ready() -> void:
	$Rig/LeftHand.add_to_group("portrait_hands")
	$Rig/RightHand.add_to_group("portrait_hands")
	for index in Frame.PIECES.size():
		var id: StringName = Frame.PIECES[index]
		var scene := load("res://lobby_prototype/%s.tscn" % id) as PackedScene
		var room := scene.instantiate() as Room
		var piece := Piece.new()
		piece.configure(id, index)
		room.get_node("PieceSlot").add_child(piece)
		add_child(room)
	for hall in [preload("res://lobby_prototype/bedroom_hall.tscn"), preload("res://lobby_prototype/living_hall.tscn")]:
		add_child(hall.instantiate())
	RoomManager.activate(&"lobby")


