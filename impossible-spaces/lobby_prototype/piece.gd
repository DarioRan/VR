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
	# Drawing only on the front (+Z). The back is a plain grey card, so once the
	# piece snaps in, the grey side faces the frame and the drawing faces the player.
	sprite.double_sided = false
	add_child(sprite)
	var back := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(width, IMAGE.get_height()) * sprite.pixel_size
	back.mesh = quad
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.45, 0.45, 0.45)
	grey.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	back.material_override = grey
	# A QuadMesh faces +Z; turn it round so it faces -Z, just behind the drawing.
	back.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -0.001))
	add_child(back)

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


