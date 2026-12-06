extends Node3D
## A floating 3D panel with a title, text and buttons. Owner: B (Narmeen).
##
## Headset: point at a button with either controller (a laser shows where) and
## pull the trigger, or poke the button with the hand. Desktop: the study app
## maps keys to the same button ids.
## Panel space: origin in the middle, +x right, +y up, metres; it faces +z.

signal pressed(id: String)

const BG := Color(0.1, 0.11, 0.14, 0.92)
const BUTTON := Color(0.23, 0.33, 0.5)
const BUTTON_HOVER := Color(0.36, 0.52, 0.78)
const BUTTON_OFF := Color(0.25, 0.25, 0.27)
const BUTTON_DONE := Color(0.2, 0.42, 0.28)

@export var size: Vector2 = Vector2(1.1, 0.75)

var _bg: MeshInstance3D
var _title: Label3D
var _body: Label3D
var _buttons: Array[Dictionary] = []  # {id, rect, mesh, label, enabled, color}
var _hover := {}    # controller -> button id
var _poking := {}   # controller -> button id being touched
var _lasers := {}   # controller -> laser holder (Node3D)
var _controllers: Array[XRController3D] = []


func _ready() -> void:
	_bg = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	_bg.mesh = quad
	_bg.material_override = _mat(BG, true)
	_bg.position.z = -0.005
	add_child(_bg)
	_title = _make_label(48, Vector3(0, size.y * 0.5 - 0.06, 0.002))
	_title.modulate = Color(1.0, 0.86, 0.5)
	_body = _make_label(30, Vector3(0, size.y * 0.5 - 0.13, 0.002))
	_body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.width = (size.x - 0.08) / _body.pixel_size
	for n in get_tree().root.find_children("*", "XRController3D", true, false):
		_add_controller(n as XRController3D)
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is XRController3D:
			_add_controller(n))


## Shows a page. buttons: [{id, text, pos: Vector2, size: Vector2, enabled?, done?}].
func show_page(title: String, body: String, buttons: Array) -> void:
	_title.text = title
	_body.text = body
	for b in _buttons:
		b.mesh.queue_free()
	_buttons.clear()
	_hover.clear()
	_poking.clear()
	for spec in buttons:
		var mesh := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = spec.size
		mesh.mesh = q
		var enabled: bool = spec.get("enabled", true)
		var color: Color = BUTTON_DONE if spec.get("done", false) else (BUTTON if enabled else BUTTON_OFF)
		mesh.material_override = _mat(color, false)
		mesh.position = Vector3(spec.pos.x, spec.pos.y, 0.0)
		add_child(mesh)
		var label := Label3D.new()
		label.text = spec.text
		label.font_size = int(spec.get("font", 30))
		label.pixel_size = 0.001
		label.outline_size = 6
		label.position = Vector3(0, 0, 0.003)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.width = (float(spec.size.x) - 0.01) / label.pixel_size
		mesh.add_child(label)
		_buttons.append({"id": spec.id, "rect": Rect2(spec.pos - spec.size * 0.5, spec.size),
				"mesh": mesh, "enabled": enabled, "color": color})


func set_body(body: String) -> void:
	_body.text = body


## Puts the panel in front of the camera, at a comfortable height, facing it.
func place_in_front(camera: Node3D, distance: float = 0.85, drop: float = 0.2) -> void:
	var f := -camera.global_basis.z
	f.y = 0.0
	if f.length() < 0.01:
		f = Vector3(0, 0, -1)
	f = f.normalized()
	var p := camera.global_position + f * distance
	p.y = maxf(camera.global_position.y - drop, 0.9)
	global_position = p
	look_at(p + f, Vector3.UP)  # -z away from the camera, so +z faces it


func _process(_delta: float) -> void:
	var active := is_visible_in_tree()
	for c in _controllers:
		if not is_instance_valid(c):
			continue
		var laser: Node3D = _lasers.get(c)
		var hit := _hit(c) if active else {}
		var id: String = hit.get("id", "")
		_hover[c] = id
		if laser != null:
			laser.visible = active and c.get_is_active()
			var length: float = hit.get("distance", 1.5)
			laser.scale = Vector3(1, 1, length)
		# Poke: the hand touches the panel over a button.
		var touching := ""
		if active and hit.has("depth") and absf(hit.depth) < 0.04:
			touching = hit.get("id", "")
		if touching != "" and _poking.get(c, "") != touching:
			_press(touching)
		_poking[c] = touching
	for b in _buttons:
		var hovered: bool = b.enabled and _hover.values().has(b.id)
		(b.mesh.material_override as StandardMaterial3D).albedo_color = BUTTON_HOVER if hovered else b.color


## Where the controller's ray meets the panel: {id, distance, depth}.
func _hit(c: XRController3D) -> Dictionary:
	var local_origin := to_local(c.global_position)
	var local_dir := (global_basis.inverse() * -c.global_basis.z).normalized()
	var result := {"depth": local_origin.z}
	if absf(local_dir.z) < 0.0001:
		return result
	var t := -local_origin.z / local_dir.z
	var p := local_origin + local_dir * t
	if absf(local_origin.z) < 0.04:
		p = local_origin  # poking: use the hand position itself
		t = 0.0
	elif t < 0.0:
		return result
	var q := Vector2(p.x, p.y)
	if absf(q.x) > size.x * 0.5 or absf(q.y) > size.y * 0.5:
		return result
	result.distance = t
	for b in _buttons:
		if b.enabled and b.rect.has_point(q):
			result.id = b.id
	return result


func _add_controller(c: XRController3D) -> void:
	if _controllers.has(c):
		return
	_controllers.append(c)
	var laser := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.004, 0.004, 1.0)
	laser.mesh = box
	laser.material_override = _mat(Color(0.5, 0.8, 1.0, 0.7), true)
	laser.position = Vector3.ZERO
	# The box runs from 0 to -1 along z after scaling: shift it by half.
	var holder := Node3D.new()
	holder.name = "StudyLaser"
	c.add_child(holder)
	laser.position = Vector3(0, 0, -0.5)
	holder.add_child(laser)
	laser.visible = false
	_lasers[c] = holder
	c.button_pressed.connect(func(action: String) -> void:
		if action == "trigger_click" and is_visible_in_tree():
			var id: String = _hover.get(c, "")
			if id != "":
				_press(id))


func _press(id: String) -> void:
	for b in _buttons:
		if b.id == id and b.enabled:
			pressed.emit(id)
			return


func _make_label(font: int, pos: Vector3) -> Label3D:
	var l := Label3D.new()
	l.font_size = font
	l.pixel_size = 0.001
	l.outline_size = 8
	l.position = pos
	add_child(l)
	return l


static func _mat(c: Color, transparent: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if transparent or c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m
