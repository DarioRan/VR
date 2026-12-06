extends Node3D
## An automatic door leaf that sinks into the floor to open. Owner: B (Narmeen).
##
## Used by the corridor airlocks and the hub doors: rooms are only swapped while
## the leaves around the player are closed, so nobody sees the swap (change
## blindness, Suma et al. 2011). A closed leaf is a solid panel in the doorway.
## Origin: bottom centre of the doorway. The leaf spans x and is thin in z;
## rotate the node to put it in a wall along z.

signal fully_closed
signal fully_open

## Doorway size in metres (width, height).
@export var size: Vector2 = Vector2(0.8, 2.1)
@export var thickness: float = 0.03
@export var color: Color = Color(0.36, 0.24, 0.15)
## Seconds to open or close.
@export var duration: float = 0.25
@export var start_open: bool = false

## 0 closed .. 1 open.
var amount: float = 0.0
var target: float = 0.0

var _panel: MeshInstance3D


func _ready() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(size.x - 0.01, size.y - 0.005, thickness)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material = mat
	_panel = MeshInstance3D.new()
	_panel.name = "Panel"
	_panel.mesh = mesh
	add_child(_panel)
	# Handle on both faces, so it reads as a door.
	for s: float in [-1.0, 1.0]:
		var handle := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(0.12, 0.025, 0.03)
		var hmat := StandardMaterial3D.new()
		hmat.albedo_color = Color(0.8, 0.75, 0.55)
		hmat.metallic = 0.6
		hm.material = hmat
		handle.mesh = hm
		handle.position = Vector3(size.x * 0.32, 0.0, s * (thickness * 0.5 + 0.015))
		_panel.add_child(handle)
	amount = 1.0 if start_open else 0.0
	target = amount
	_apply()


func open() -> void:
	target = 1.0


func close() -> void:
	target = 0.0


func is_closed() -> bool:
	return amount <= 0.0


func is_open() -> bool:
	return amount >= 1.0


## Jump straight to open or closed (layout start).
func snap(open_now: bool) -> void:
	amount = 1.0 if open_now else 0.0
	target = amount
	_apply()


func _process(delta: float) -> void:
	# Exact compare: is_equal_approx would stop at 1e-7, where is_closed() is
	# still false and the hub/airlock would wait for this door forever.
	if amount == target:
		return
	var was := amount
	amount = move_toward(amount, target, delta / maxf(duration, 0.01))
	_apply()
	if amount <= 0.0 and was > 0.0:
		fully_closed.emit()
	elif amount >= 1.0 and was < 1.0:
		fully_open.emit()


func _apply() -> void:
	if _panel == null:
		return
	# Sinks into the floor: hidden below y = 0 by the floor box.
	_panel.position.y = size.y * 0.5 - amount * (size.y + 0.02)
	_panel.visible = amount < 1.0
