extends Node
## Desktop only: walk with your real feet, in the XR simulator. Owner: B (Narmeen).
##
## DebugLocomotion (WASD) slides the whole play area, so your real position on
## the floor never changes and stride gain never shows. This node turns it off
## and moves the head inside the play area instead, as if you walked:
##   W A S D  walk (relative to where you look)
##   arrow keys  turn your head left / right
## The head stays 0.1 m inside the real 2.5 x 2.5 m floor, like the guardian.
## Does nothing when a headset is running.

@export var speed: float = 1.0            # real metres per second
@export var turn_speed_deg: float = 90.0
@export var origin_path: NodePath = ^"../XROrigin3D"

var _camera: XRCamera3D


func _ready() -> void:
	var origin := get_node_or_null(origin_path) as XROrigin3D
	if origin == null:
		return
	if XRServer.primary_interface != null and XRServer.primary_interface.is_initialized() \
			and XRServer.primary_interface.get_name() != "XRSimulator":
		return
	_camera = origin.get_node_or_null(^"XRCamera3D") as XRCamera3D
	var loco := origin.get_node_or_null(^"DebugLocomotion")
	if loco != null:
		loco.set(&"enabled", false)


func _physics_process(delta: float) -> void:
	if _camera == null:
		return
	var turn := float(Input.is_physical_key_pressed(KEY_LEFT)) - float(Input.is_physical_key_pressed(KEY_RIGHT))
	if turn != 0.0:
		_camera.rotate(Vector3.UP, deg_to_rad(turn_speed_deg) * turn * delta)
	var input := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S)))
	if input == Vector2.ZERO:
		return
	var b := _camera.basis
	var forward := Vector3(-b.z.x, 0.0, -b.z.z).normalized()
	var right := Vector3(b.x.x, 0.0, b.x.z).normalized()
	var p := _camera.position + (right * input.x + forward * input.y).normalized() * speed * delta
	var half := PlayArea.SIZE * 0.5 - Vector2(0.1, 0.1)
	p.x = clampf(p.x, -half.x, half.x)
	p.z = clampf(p.z, -half.y, half.y)
	_camera.position = p
