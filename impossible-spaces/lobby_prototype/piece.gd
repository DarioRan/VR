extends Node3D
const IMAGE := preload("res://lobby_prototype/portrait.svg")
var piece_id: StringName
var hand: XRController3D
var fixed := false
var previous_grips: Dictionary = {}

func configure(id: StringName, index: int) -> void:
	piece_id = id
	var crop := AtlasTexture.new()
	crop.atlas = IMAGE
	var width := IMAGE.get_width() / 5.0
	crop.region = Rect2(index * width, 0, width, IMAGE.get_height())
	var sprite := Sprite3D.new()
	sprite.texture = crop
	sprite.pixel_size = 0.002
	sprite.double_sided = true
	add_child(sprite)

func _physics_process(_dt: float) -> void:
	if fixed:
		return
	if hand:
		if not hand.is_button_pressed("grip_click") and hand.get_float("grip") < 0.55:
			var carrier := hand
			hand = null
			remove_from_group("carried_portrait_piece")
			previous_grips[carrier] = false
			var frame := get_tree().get_first_node_in_group("portrait_frame")
			if frame and frame.try_attach(self, piece_id):
				fixed = true
				set_physics_process(false)
			else:
				reparent(RoomManager.current_room)
		return
	for node in get_tree().get_nodes_in_group("portrait_hands"):
		var controller := node as XRController3D
		var pressed := controller.is_button_pressed("grip_click") or controller.get_float("grip") >= 0.55
		var was_pressed: bool = previous_grips.get(controller, false)
		previous_grips[controller] = pressed
		if pressed and not was_pressed and global_position.distance_to(controller.global_position) < 0.2:
			if get_tree().get_first_node_in_group("carried_portrait_piece") != null:
				continue
			add_to_group("carried_portrait_piece")
			hand = controller
			reparent(hand)
			position = Vector3(0, 0, -0.035)
			return


