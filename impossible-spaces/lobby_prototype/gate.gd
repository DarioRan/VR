extends Portal

func _ready() -> void:
	if from_room == &"lobby":
		technique = Connector.Technique.HUB
	elif to_room == &"lobby":
		technique = Connector.Technique.PORTAL
	else:
		technique = Connector.Technique.CORRIDOR
	super._ready()

func notify_crossed(forward: bool = true) -> void:
	if not forward or RoomManager.current_room != get_parent():
		return
	var piece := get_tree().get_first_node_in_group("carried_portrait_piece")
	if to_room == &"lobby" and piece == null:
		return
	if to_room != &"lobby" and piece != null:
		return
	if RoomManager.get_room(to_room) != null:
		super.notify_crossed(true)

func _notification(what: int) -> void:
	if what == NOTIFICATION_ENABLED:
		_last_side = 0.0

