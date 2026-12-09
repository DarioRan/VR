class_name Portal
extends Connector
## Portal connection (plan Section 6.3). Owner: B (Narmeen).
##
## One Portal node joins two rooms that overlap on the same physical floor.
## Put it outside the room scenes (for example as a child of Main), so it keeps
## working whichever of its two rooms is active.
##
## The portal has one front, facing +Z, in both rooms. You can only enter it from
## the front: walking through it from +Z to -Z. From behind (-Z) it is a ring you
## can see through, and walking through it does nothing: walk round to the front.
##   - In from_room, entering goes to to_room (you come out behind the portal).
##   - In to_room, with two_way on, entering from the front goes back to from_room.
##     With two_way off the portal is only there in from_room.
##   - A portal placed inside a room scene (a doorway, like the lobby gates) only
##     exists in that room: it is never two-way, since its room is hidden in to_room.
##
## Preview (B-01): while the portal is active, the opening shows the other room.
## The rooms overlap, so the "paired portal" is this same portal. The preview
## camera sits where your head will be in the other room: the head pose, with
## the other room's stride gain instead of the current one, so the view does not
## change when you step through. It only sees the other room, which is drawn on
## a preview-only render layer (11-20) that the main camera ignores.
## Mono for now: one camera at the head, sampled with SCREEN_UV.
##
## Styles: FRAME (dark box frame, rectangular opening), MYSTIC (an oval opening
## with a ring of spinning sparks, which opens up when it appears) and DOORWAY
## (just the rectangular view, for a door that already has its own frame).
## AUTO (default): DOORWAY for a portal inside a room scene, MYSTIC otherwise.
##
## TODO (B):
##   B-04: clip what lies between the head and the portal plane, half resolution
##         on the Quest (preview_scale), render only while on screen.
##   B-06: an exit transform for portals whose two ends are at different spots.
##   B-07: done. Two causes of a white flash when stepping through: the head
##         camera's near plane cut the screen quad, and a door that just switched
##         on showed its preview texture before it had rendered once. The quad is
##         now pushed back while the head is at the opening (_CROSS_PUSH), and a
##         newly switched-on preview stays hidden until its first frame is drawn.

enum Style { FRAME, MYSTIC, DOORWAY, AUTO }

const GROUP := &"portals"
## Render layers 11 to 20 are reserved for portal previews, one per visible portal.
const FIRST_PREVIEW_LAYER := 11
const PREVIEW_LAYER_COUNT := 10
const PREVIEW_MASK := ((1 << PREVIEW_LAYER_COUNT) - 1) << (FIRST_PREVIEW_LAYER - 1)
const _BASE_LAYERS_META := &"portal_base_layers"
const _SCREEN_SHADER := preload("res://connectors/portal_screen.gdshader")

## Opening size in metres (width, height). The bottom edge sits on the floor.
## MYSTIC draws an oval that fits this rectangle.
@export var opening_size: Vector2 = Vector2(1.0, 2.1)
@export var style: Style = Style.AUTO
## On: the portal is also in to_room and leads back (front side only there too).
## Off: it only exists in from_room.
@export var two_way: bool = true
## Show the other room through the opening.
@export var preview_enabled: bool = true
## Preview resolution relative to the screen (B-04: try 0.5 on the Quest).
@export_range(0.25, 1.0, 0.05) var preview_scale: float = 1.0

@export_group("Distance blur")
## Blur of the other room seen through the opening, as a fraction of the
## screen width, when you are far away. The room you are in stays sharp.
@export_range(0.0, 0.05, 0.001) var blur_max: float = 0.012
## Closer than this (metres from the opening) the other room is fully sharp.
@export var blur_clear_distance: float = 0.3
## How quickly the blur builds up with distance (1/m): blur = blur_max *
## (1 - e^(-k * (d - clear))). Non-linear: it sharpens fast only in the last
## steps before the door, like the room coming into focus as you arrive.
@export var blur_falloff: float = 1.4

@export_group("Frame style")
@export var frame_color: Color = Color(0.18, 0.18, 0.22)

@export_group("Mystic style")
@export var ring_color: Color = Color(1.0, 0.45, 0.05)
## Width of the spark ring outside the opening, in metres.
@export_range(0.05, 0.5, 0.01) var ring_width: float = 0.2
## Seconds the ring takes to open when the portal appears.
@export_range(0.0, 3.0, 0.05) var open_time: float = 0.8
## Loose sparks flying off the ring (GPU particles).
@export var sparks: bool = true

## Head movement per physics frame above this (metres) counts as a jump, not a step.
const MAX_STEP := 0.75
## You count as on a side only this far (metres) from the plane. Standing in a
## doorway, the head wobbles across the plane; without this band every wobble
## would swap rooms back and forth.
const SIDE_BAND := 0.06
## While the head is this close in front of the opening, the screen quad is moved
## this far back so the main camera's near plane never cuts it (B-07).
const _CROSS_ZONE := 0.35
const _CROSS_PUSH := 0.2

## Turns the distance blur of all previews on/off (desktop: V in the apartment).
static var blur_enabled: bool = true

var _last_side: float = 0.0
var _last_local: Vector3 = Vector3.ZERO
var _layer_bit: int = 0  # preview layer used right now, 0 = preview off
var _viewport: SubViewport
var _camera: Camera3D
var _screen: MeshInstance3D
var _material: ShaderMaterial
var _sparks: GPUParticles3D
var _open_tween: Tween
var _style: Style  # style with AUTO resolved
var _reveal_id: int = 0  # bumps each time the preview switches on


func _init() -> void:
	technique = Technique.PORTAL


func _ready() -> void:
	super()
	add_to_group(GROUP)
	_style = style
	if _style == Style.AUTO:
		_style = Style.DOORWAY if _in_room(self) else Style.MYSTIC
	_build_preview()
	if _style == Style.FRAME:
		_build_frame()
	elif _style == Style.MYSTIC and sparks:
		_build_sparks()
	RoomManager.room_entered.connect(_on_room_entered)
	# Rooms that register later (or a portal added mid-game) still get set up.
	Portal.update_all.call_deferred(get_tree())


## A portal switched off with process_mode (a closed door, or a door inside a
## room that is not active) shows no preview. When it switches on it takes the
## side you are on right now (an old side would fake a crossing, and no side
## would miss you stepping straight back out).
func _notification(what: int) -> void:
	if what == NOTIFICATION_ENABLED or what == NOTIFICATION_DISABLED:
		_last_side = 0.0
		if is_inside_tree():
			var cam := get_viewport().get_camera_3d()
			if what == NOTIFICATION_ENABLED and cam != null:
				_last_local = to_local(cam.global_position)
				_last_side = 1.0 if _last_local.z >= 0.0 else -1.0
			Portal.update_all.call_deferred(get_tree())


func _exit_tree() -> void:
	preview_enabled = false
	if RoomManager.room_entered.is_connected(_on_room_entered):
		RoomManager.room_entered.disconnect(_on_room_entered)
	Portal.update_all.call_deferred(get_tree())


## The room seen through this portal while `room_id` is active, or &"" if the
## portal is not usable from that room.
func other_room(room_id: StringName) -> StringName:
	if room_id == from_room:
		return to_room
	if room_id == to_room and _is_two_way():
		return from_room
	return &""


## two_way only works for portals outside the rooms: one inside a room scene is
## hidden with its room, so it cannot be the way back.
func _is_two_way() -> bool:
	return two_way and not _in_room(self)


func _process(_delta: float) -> void:
	if _layer_bit == 0:
		return
	var head := get_viewport().get_camera_3d()
	var current := RoomManager.current_room
	if head == null or current == null:
		return
	# The main camera must never draw the preview layers.
	head.cull_mask &= ~PREVIEW_MASK

	var size := Vector2i((get_viewport().get_visible_rect().size * preview_scale).round())
	if _viewport.size != size:
		_viewport.size = size
	_camera.fov = head.fov
	_camera.near = head.near
	_camera.far = head.far
	_camera.keep_aspect = head.keep_aspect
	_camera.global_transform = _head_in_room(head, _live_room(other_room(current.room_id)))

	# The other room shows only from the front; from behind you see through the ring.
	var local := to_local(head.global_position)
	var in_front := local.z >= 0.0
	_material.set_shader_parameter(&"show_view", 1.0 if in_front else 0.0)
	# B-07: keep the quad out of the near plane while stepping through. The image
	# is sampled in screen space, so moving the quad back does not change it.
	var at_opening := absf(local.x) <= opening_size.x * 0.5 + 0.1 \
		and local.y <= opening_size.y + 0.2
	var push := _CROSS_PUSH if in_front and at_opening and local.z < _CROSS_ZONE else 0.0
	_screen.position.z = -push
	_material.set_shader_parameter(&"blur", blur_amount(local) if blur_enabled else 0.0)


## Blur for a head at `local` (portal space): 0 at the opening, rising
## non-linearly to blur_max with the distance to the opening.
func blur_amount(local: Vector3) -> float:
	var side := maxf(absf(local.x) - opening_size.x * 0.5, 0.0)
	var d := Vector2(side, local.z).length() - blur_clear_distance
	if d <= 0.0:
		return 0.0
	return blur_max * (1.0 - exp(-blur_falloff * d))


## Where the head will be once `room` is active. Rooms overlap, so this is the
## head pose, except for stride scaling: the rig is moved by (virtual - physical)
## head position, and each room has its own mapping (one gain, or a WarpRoom curve).
func _head_in_room(head: Camera3D, room: Room) -> Transform3D:
	var t := head.global_transform
	var origin := head.get_parent() as XROrigin3D
	var stride: StrideScaler = null
	if origin != null:
		stride = origin.get_node_or_null(^"StrideScaler") as StrideScaler
	if stride == null or room == null:
		return t
	var p := head.position  # physical position in the play area
	var now := _stride_offset(stride, RoomManager.current_room, p, true)
	var there := _stride_offset(stride, room, p, false)
	t.origin += origin.global_basis * (there - now)
	return t


## How far StrideScaler moves the rig in `room` for physical head position p.
## current: use the gain applied right now (it can lag behind during a fade).
static func _stride_offset(stride: StrideScaler, room: Room, p: Vector3, current: bool) -> Vector3:
	if room == null or not stride.enabled:
		return Vector3.ZERO
	if room.has_method(&"warp") and stride.has_method(&"follows_warp"):
		var v: Vector3 = room.call(&"warp", p)
		return Vector3(v.x - p.x, 0.0, v.z - p.z)
	var g: Vector2 = stride.current_gain
	if not current:
		g = room.stride_gain.min(Vector2(stride.max_gain, stride.max_gain))
	return Vector3((g.x - 1.0) * p.x, 0.0, (g.y - 1.0) * p.z)


func _physics_process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var current := RoomManager.current_room
	if cam == null or current == null:
		return
	var p := to_local(cam.global_position)
	var in_opening := absf(p.x) <= opening_size.x * 0.5 and p.y >= -0.2 and p.y <= opening_size.y + 0.2
	var side := _last_side  # inside the band: keep the side we came from
	# Entering (front to back) switches as soon as the head passes the plane:
	# waiting SIDE_BAND behind it showed the old room's empty space behind the
	# door for a moment (a full-view white or grey flash). The band is kept on
	# the front side only, so a wobble cannot swap back: after the switch, the
	# door in the new room needs SIDE_BAND before it counts you as gone back.
	if p.z > SIDE_BAND:
		side = 1.0
	elif p.z < 0.0 and (_last_side > 0.0 or p.z < -SIDE_BAND):
		side = -1.0
	# A jump (recenter, room cycling, stride change) is not walking through.
	var walked := p.distance_to(_last_local) < MAX_STEP
	_last_local = p
	if in_opening and walked and _last_side != 0.0 and side != 0.0 and side != _last_side:
		# Only entering through the front (+Z to -Z) counts; the back does nothing.
		if side < 0.0:
			if current.room_id == from_room:
				notify_crossed(true)
			elif current.room_id == to_room and _is_two_way():
				notify_crossed(false)
	_last_side = side


func _on_room_entered(_room_id: StringName, _technique: int) -> void:
	Portal.update_all(get_tree())


## Decide, for every portal, which room it shows, and put each previewed room on
## that portal's render layer. Runs after every room change.
## The active room keeps its own layers; rooms nobody previews stay hidden.
static func update_all(tree: SceneTree) -> void:
	# On quit the autoload can be gone before this deferred call runs.
	if tree == null or not is_instance_valid(RoomManager):
		return
	var current := RoomManager.current_room
	var current_id: StringName = current.room_id if current != null else &""
	var wanted: Dictionary[StringName, Array] = {}  # room_id -> portals previewing it
	var next_layer := 0
	for node in tree.get_nodes_in_group(GROUP):
		var portal := node as Portal
		if portal == null or not portal.is_inside_tree():
			continue
		var other := portal.other_room(current_id)
		portal.visible = other != &""
		if other == &"" or not portal.preview_enabled or not portal.can_process() or _live_room(other) == null \
				or next_layer >= PREVIEW_LAYER_COUNT:
			portal._set_preview_layer(0)
			continue
		var bit := 1 << (FIRST_PREVIEW_LAYER - 1 + next_layer)
		next_layer += 1
		portal._set_preview_layer(bit)
		if not wanted.has(other):
			wanted[other] = []
		wanted[other].append(portal)

	_share_global_lights(tree)
	for id in RoomManager.room_ids():
		var room := _live_room(id)
		if room == null:
			continue
		if room == current:
			_set_layers(room, 0)
		elif wanted.has(id):
			room.visible = true
			var mask := 0
			for p: Portal in wanted[id]:
				mask |= p._layer_bit
			_set_layers(room, mask, wanted[id])
		else:
			room.visible = false
			_set_layers(room, 0)


## RoomManager.get_room(), but null for a room that was freed (RoomManager keeps
## no unregister yet, so a freed room stays in its list).
static func _live_room(room_id: StringName) -> Room:
	var room: Variant = RoomManager._rooms.get(room_id)
	return room as Room if is_instance_valid(room) else null


## A camera only uses lights on a layer it draws. Lights outside the rooms (the
## Sun in main.tscn) light every room, so they also go on the preview layers.
## Lights inside a room move with that room in _set_layers.
static func _share_global_lights(tree: SceneTree) -> void:
	for node in tree.root.find_children("*", "Light3D", true, false):
		var light := node as Light3D
		if light.has_meta(_BASE_LAYERS_META) or _in_room(light):
			continue
		light.set_meta(_BASE_LAYERS_META, light.layers)
		light.layers |= PREVIEW_MASK


static func _in_room(node: Node) -> bool:
	var n := node.get_parent()
	while n != null:
		if n is Room:
			return true
		n = n.get_parent()
	return false


## Put every VisualInstance3D under `node` on `mask`; mask 0 restores the layers
## the node had before any portal touched it. Portals inside a room are skipped.
## `portals`: the portals previewing this room. An object that lies entirely on
## the viewer's side of a portal (in front of it) is left out of that portal's
## preview, so it cannot block the view through the door (part of B-04).
## Lights always get the whole mask: they light past their own box.
static func _set_layers(node: Node, mask: int, portals: Array = []) -> void:
	for child in node.get_children():
		if child is Portal:
			continue
		if child is VisualInstance3D:
			var vi := child as VisualInstance3D
			if not vi.has_meta(_BASE_LAYERS_META):
				vi.set_meta(_BASE_LAYERS_META, vi.layers)
			if mask == 0:
				vi.layers = int(vi.get_meta(_BASE_LAYERS_META))
			elif portals.is_empty() or vi is Light3D:
				vi.layers = mask
			else:
				var m := 0
				for p: Portal in portals:
					if not p._hides(vi):
						m |= p._layer_bit
				vi.layers = m
		_set_layers(child, mask, portals)


## True if `vi` lies entirely in front of this portal (z > 0 in portal space),
## between the viewer and the opening.
func _hides(vi: VisualInstance3D) -> bool:
	var box := vi.get_aabb()
	var to_portal := global_transform.affine_inverse() * vi.global_transform
	for i in 8:
		if (to_portal * box.get_endpoint(i)).z < 0.001:
			return false
	return true


func _set_preview_layer(bit: int) -> void:
	var was_on := _layer_bit != 0
	_layer_bit = bit
	if _viewport == null:  # not ready yet; update_all runs again once it is
		return
	_camera.cull_mask = bit
	_viewport.render_target_update_mode = (
		SubViewport.UPDATE_ALWAYS if bit != 0 else SubViewport.UPDATE_DISABLED)
	if bit == 0:
		_screen.visible = false
	elif not was_on:
		_reveal_after_render()
	if _sparks != null:
		_sparks.emitting = bit != 0
	if bit != 0 and not was_on:
		_open()


## Ring opens from nothing (MYSTIC); FRAME is simply there.
func _open() -> void:
	if _open_tween != null:
		_open_tween.kill()
	if _style != Style.MYSTIC or open_time <= 0.0:
		_material.set_shader_parameter(&"open_amount", 1.0)
		return
	_material.set_shader_parameter(&"open_amount", 0.0)
	_open_tween = create_tween()
	_open_tween.tween_method(
		func(v: float) -> void: _material.set_shader_parameter(&"open_amount", v),
		0.0, 1.0, open_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _build_preview() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "PreviewViewport"
	_viewport.size = Vector2i(16, 16)
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)

	_camera = Camera3D.new()
	_camera.name = "PreviewCamera"
	_camera.cull_mask = 0
	_viewport.add_child(_camera)
	_camera.current = true

	# The quad covers the opening, plus room for the spark ring in MYSTIC.
	var margin := 2.0 * ring_width * 1.5 if _style == Style.MYSTIC else 0.0
	var quad_size := opening_size + Vector2(margin, margin)
	var quad := QuadMesh.new()
	quad.size = quad_size
	_material = ShaderMaterial.new()
	_material.shader = _SCREEN_SHADER
	_material.set_shader_parameter(&"portal_tex", _viewport.get_texture())
	_material.set_shader_parameter(&"style", 1 if _style == Style.MYSTIC else 0)
	_material.set_shader_parameter(&"quad_size", quad_size)
	_material.set_shader_parameter(&"radii", opening_size * 0.5)
	_material.set_shader_parameter(&"ring_width", ring_width)
	_material.set_shader_parameter(&"ring_color", ring_color)
	_material.set_shader_parameter(&"open_amount", 1.0)
	_screen = MeshInstance3D.new()
	_screen.name = "Screen"
	_screen.mesh = quad
	_screen.material_override = _material
	_screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_screen.position = Vector3(0.0, opening_size.y * 0.5, 0.0)
	_screen.visible = false
	add_child(_screen)


func _build_frame() -> void:
	const T := 0.06  # frame thickness and depth
	var mat := StandardMaterial3D.new()
	mat.albedo_color = frame_color
	var w := opening_size.x
	var h := opening_size.y
	var parts: Array[Array] = [
		[Vector3(T, h + T, T), Vector3(-(w + T) * 0.5, (h + T) * 0.5, 0.0)],
		[Vector3(T, h + T, T), Vector3((w + T) * 0.5, (h + T) * 0.5, 0.0)],
		[Vector3(w + 2.0 * T, T, T), Vector3(0.0, h + T * 0.5, 0.0)],
	]
	for part in parts:
		var box := BoxMesh.new()
		box.size = part[0]
		box.material = mat
		var mi := MeshInstance3D.new()
		mi.name = "Frame"
		mi.mesh = box
		mi.position = part[1]
		add_child(mi)


## Small glowing sparks thrown off the ring; they fall and fade out.
func _build_sparks() -> void:
	var radius := 0.5 * (opening_size.x + opening_size.y) * 0.5
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	process.emission_ring_axis = Vector3(0.0, 0.0, 1.0)
	process.emission_ring_radius = radius
	process.emission_ring_inner_radius = radius * 0.97
	process.emission_ring_height = 0.02
	process.direction = Vector3(0.0, 0.0, 1.0)
	process.spread = 180.0
	process.initial_velocity_min = 0.2
	process.initial_velocity_max = 0.9
	process.gravity = Vector3(0.0, -2.5, 0.0)
	process.scale_min = 0.6
	process.scale_max = 1.4
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.95, 0.6, 1.0))
	ramp.set_color(1, Color(ring_color.r, ring_color.g * 0.5, 0.0, 0.0))
	var ramp_tex := GradientTexture1D.new()
	ramp_tex.gradient = ramp
	process.color_ramp = ramp_tex

	var spark_mat := StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	spark_mat.vertex_color_use_as_albedo = true
	# Round, soft dots instead of squares.
	var dot := Gradient.new()
	dot.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	dot.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var dot_tex := GradientTexture2D.new()
	dot_tex.gradient = dot
	dot_tex.fill = GradientTexture2D.FILL_RADIAL
	dot_tex.fill_from = Vector2(0.5, 0.5)
	dot_tex.fill_to = Vector2(1.0, 0.5)
	dot_tex.width = 32
	dot_tex.height = 32
	spark_mat.albedo_texture = dot_tex
	var spark_mesh := QuadMesh.new()
	spark_mesh.size = Vector2(0.025, 0.025)
	spark_mesh.material = spark_mat

	_sparks = GPUParticles3D.new()
	_sparks.name = "Sparks"
	_sparks.amount = 90
	_sparks.lifetime = 0.7
	_sparks.process_material = process
	_sparks.draw_pass_1 = spark_mesh
	_sparks.emitting = false
	_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The emitter is a circle; stretch it to the oval of the opening.
	_sparks.position = Vector3(0.0, opening_size.y * 0.5, 0.0)
	_sparks.scale = Vector3(opening_size.x * 0.5 / radius, opening_size.y * 0.5 / radius, 1.0)
	_sparks.visibility_aabb = AABB(Vector3(-2.0, -3.0, -1.0), Vector3(4.0, 5.0, 2.0))
	add_child(_sparks)


## B-07: show the screen only once the preview viewport has rendered a real frame;
## until then its texture is empty or stale (the white flash at a door).
func _reveal_after_render() -> void:
	_screen.visible = false
	_reveal_id += 1
	var id := _reveal_id
	for i in 2:
		await RenderingServer.frame_post_draw
		if not is_inside_tree():
			return
	if id == _reveal_id and _layer_bit != 0:
		_screen.visible = true
