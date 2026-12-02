extends MeshInstance3D
## Debug lines every 25 cm of REAL floor, drawn where they land in the parent
## WarpRoom. Wider gaps = longer strides. Owner: B (Narmeen).
## Group "real_floor_lines": toggle them all at once (F in the apartment scene).

## The part of the real floor this room uses (real z, +z is south).
@export var z_from: float = -1.25
@export var z_to: float = 1.25
@export var color: Color = Color(0.3, 0.95, 1.0)


func _ready() -> void:
	add_to_group(&"real_floor_lines")
	var room := get_parent() as WarpRoom
	if room == null:
		return
	var m := ImmediateMesh.new()
	var half := PlayArea.SIZE.x * 0.5
	m.surface_begin(Mesh.PRIMITIVE_LINES)
	var steps := int(round((z_to - z_from) / 0.25))
	for i in steps + 1:
		var z := room.warp_z(z_from + i * 0.25)
		m.surface_add_vertex(Vector3(-half * room.gain_x, 0.005, z))
		m.surface_add_vertex(Vector3(half * room.gain_x, 0.005, z))
	for i in 11:
		var x := (-half + i * 0.25) * room.gain_x
		m.surface_add_vertex(Vector3(x, 0.005, room.warp_z(z_from)))
		m.surface_add_vertex(Vector3(x, 0.005, room.warp_z(z_to)))
	m.surface_end()
	mesh = m
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
