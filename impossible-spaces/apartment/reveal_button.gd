extends Node3D
## A red button on a table. Pressing it reveals the safe code on the wall in
## front (the `reveal` nodes start hidden), so the code is not readable from
## across the room. Owner: B (Narmeen).
##
## Headset: touch the button with a hand (the rig's hand spheres, like Dario's
## keypad). Desktop: B near the button (apartment.gd calls press()).
## Origin: the table top, under the middle of the button.

signal pressed

## Nodes made visible on press (the code note and its paper).
@export var reveal: Array[NodePath] = []
## Radius of what presses the button: the rig's hand spheres are 0.1 m.
@export var poke_radius: float = 0.1

const CAP_RADIUS := 0.05
const CAP_HEIGHT := 0.035
const BASE_HEIGHT := 0.025

var is_pressed: bool = false

var _cap: MeshInstance3D
var _controllers: Array[XRController3D] = []


func _ready() -> void:
	var base := MeshInstance3D.new()
	base.name = "Base"
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = CAP_RADIUS + 0.02
	base_mesh.bottom_radius = CAP_RADIUS + 0.025
	base_mesh.height = BASE_HEIGHT
	base_mesh.material = _mat(Color(0.15, 0.15, 0.17))
	base.mesh = base_mesh
	base.position.y = BASE_HEIGHT * 0.5
	add_child(base)
	_cap = MeshInstance3D.new()
	_cap.name = "Cap"
	var cap_mesh := CylinderMesh.new()
	cap_mesh.top_radius = CAP_RADIUS
	cap_mesh.bottom_radius = CAP_RADIUS
	cap_mesh.height = CAP_HEIGHT
	var red := _mat(Color(0.85, 0.08, 0.06))
	red.emission_enabled = true
	red.emission = Color(0.5, 0.02, 0.0)
	cap_mesh.material = red
	_cap.mesh = cap_mesh
	_cap.position.y = BASE_HEIGHT + CAP_HEIGHT * 0.5
	add_child(_cap)
	for p in reveal:
		var n := get_node_or_null(p) as Node3D
		if n != null:
			n.visible = false
	for n in get_tree().root.find_children("*", "XRController3D", true, false):
		_controllers.append(n)
	get_tree().node_added.connect(_on_node_added)


func press() -> void:
	if is_pressed:
		return
	is_pressed = true
	var t := create_tween()
	t.tween_property(_cap, "position:y", BASE_HEIGHT + CAP_HEIGHT * 0.15, 0.08)
	for p in reveal:
		var n := get_node_or_null(p) as Node3D
		if n != null:
			n.visible = true
	pressed.emit()


func _physics_process(_delta: float) -> void:
	if is_pressed:
		return
	var top := _cap.global_position + Vector3(0, CAP_HEIGHT * 0.5, 0)
	for c in _controllers:
		if is_instance_valid(c) and c.global_position.distance_to(top) <= poke_radius + 0.02:
			c.trigger_haptic_pulse(&"haptic", 0.0, 0.5, 0.08, 0.0)
			press()
			return


func _on_node_added(node: Node) -> void:
	if node is XRController3D:
		_controllers.append(node)


static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m
