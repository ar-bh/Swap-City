extends Node3D

## Plays one swap between a target (enemy, crate...) and the visitor (the player).
## The game is frozen while the two bodies trade places along arcs. To make the trade
## easy to read, a ghost of each body stays where it started, each body leaves a trail
## in its own colour, the screen edges flash in the player's colour, and the visitor's
## camera tracks the target so the crosshair ends up right on it.

const GHOST_ALPHA := 0.28
const LINGER := 0.55
const FADE := 0.45
const TRAIL_SPACING := 0.32
const TRAIL_DOT := 0.09
const FLASH_SHADER := "shader_type canvas_item;
uniform vec4 tint : source_color = vec4(0.36, 0.9, 0.62, 1.0);
uniform float flash = 0.0;
uniform float edge = 0.0;
void fragment() {
	vec2 d = UV - vec2(0.5);
	float v = smoothstep(0.3, 0.75, length(d) * 1.35);
	COLOR = vec4(tint.rgb, clamp(flash + v * edge, 0.0, 1.0));
}"

var target: Node3D
var visitor: Node3D
## The point the visitor's crosshair follows during and after the swap.
var focus: Node3D
var target_color := Color(1.0, 0.16, 0.1, 1.0)
var visitor_color := Color(0.3647, 0.9059, 0.6196, 1.0)
## Offset from each body's origin to the spot on the ground it stands on.
var target_foot := Vector3.ZERO
var visitor_foot := Vector3.ZERO
## Offset from each body's origin to the middle of its ghost.
var target_center := Vector3(0.0, 1.75, 0.0)
var visitor_center := Vector3(0.0, 1.75, 0.0)
var target_ghost_mesh: Mesh
var visitor_ghost_mesh: Mesh
var freeze_time := 0.2
var travel_time := 0.5
var hold_time := 0.15
var lift := 0.6
var side := 1.2
var fov_kick := 8.0
## Called once the bodies are in place and the game is running again.
var on_done := Callable()

var _yaw: Node3D
var _pitch: Node3D
var _visitor_blob: Node3D
var _visitor_arm: Node3D
var _camera: Camera3D
var _base_fov := 75.0
var _min_pitch := -60.0
var _max_pitch := 40.0
var _target_start := Vector3.ZERO
var _visitor_start := Vector3.ZERO
var _target_end := Vector3.ZERO
var _visitor_end := Vector3.ZERO
var _side_dir := Vector3.ZERO
var _target_path := PackedVector3Array()
var _visitor_path := PackedVector3Array()
var _target_trail: MeshInstance3D
var _visitor_trail: MeshInstance3D
var _fade_mats: Array[StandardMaterial3D] = []
var _outline_mats: Array[ShaderMaterial] = []
var _rings: Array[Node3D] = []
## [ghost, half height, radius] so a ghost can hide while the camera is inside it.
var _ghosts: Array = []
var _overlay: ColorRect
var _overlay_layer: CanvasLayer
var _dot_verts: PackedVector3Array
var _dot_norms: PackedVector3Array
var _dot_indices: PackedInt32Array

func start() -> void:
	name = "SwapFX"
	process_mode = Node.PROCESS_MODE_ALWAYS
	top_level = true
	_find_visitor_parts()
	var bullet: Variant = visitor.get("bullet_color")
	if bullet is Color:
		visitor_color = bullet
	_cache_dot()

	_target_start = target.global_position
	_visitor_start = visitor.global_position
	# Each body ends up standing exactly where the other one stood.
	_target_end = _visitor_start + visitor_foot - target_foot
	_visitor_end = _target_start + target_foot - visitor_foot
	_side_dir = (_visitor_start - _target_start).cross(Vector3.UP)
	if _side_dir.length_squared() > 0.0001:
		_side_dir = _side_dir.normalized() * side
	else:
		_side_dir = Vector3.ZERO

	# "You were here" / "they were here" markers.
	# No body-shaped ghosts: just a ring where you stood, plus the trails.
	_spawn_ring(_visitor_start + visitor_foot, visitor_color)
	_target_trail = _make_trail(target_color)
	_visitor_trail = _make_trail(visitor_color)
	_build_overlay()

	# Physics only catches up with the new positions after the game resumes, so the
	# two bodies ignore each other until then instead of shoving each other aside.
	_set_exception(true)

	var game := get_node_or_null("/root/Game")
	if game != null:
		game.call("sfx", "swap")
	get_tree().paused = true
	var tween := create_tween()
	tween.tween_method(_flash, 0.55, 0.0, freeze_time).set_ease(Tween.EASE_OUT)
	tween.tween_method(_step, 0.0, 1.0, travel_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_interval(hold_time)
	tween.tween_callback(_finish)

func _find_visitor_parts() -> void:
	_yaw = visitor.get_node_or_null("CameraYaw") as Node3D
	_pitch = visitor.get_node_or_null("CameraYaw/CameraPitch") as Node3D
	_visitor_blob = visitor.get_node_or_null("Blob") as Node3D
	_visitor_arm = visitor.get_node_or_null("%ArmAim") as Node3D
	_camera = visitor.get_node_or_null("%Camera3D") as Camera3D
	if _camera != null:
		_base_fov = _camera.fov
	var low: Variant = visitor.get("min_pitch")
	if low is float:
		_min_pitch = low
	var high: Variant = visitor.get("max_pitch")
	if high is float:
		_max_pitch = high

func _process(_delta: float) -> void:
	_hide_ghosts_around_camera()

## In first person the camera starts inside the player's own ghost; its outline shell
## would fill the whole screen, so a ghost only shows once the camera is outside it.
func _hide_ghosts_around_camera() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	for entry in _ghosts:
		var ghost := entry[0] as MeshInstance3D
		var local := eye - ghost.global_position
		var inside := absf(local.y) < float(entry[1]) + 0.35 and Vector2(local.x, local.z).length() < float(entry[2]) + 0.35
		ghost.visible = not inside

func _flash(amount: float) -> void:
	if _overlay != null:
		(_overlay.material as ShaderMaterial).set_shader_parameter("flash", amount * 0.5)
		(_overlay.material as ShaderMaterial).set_shader_parameter("edge", 0.0)

func _step(t: float) -> void:
	if not is_instance_valid(target) or not is_instance_valid(visitor):
		return
	var bump := sin(t * PI)
	var up := Vector3.UP * lift * bump
	target.global_position = _target_start.lerp(_target_end, t) + up + _side_dir * bump
	visitor.global_position = _visitor_start.lerp(_visitor_end, t) + up - _side_dir * bump
	_target_path.append(target.global_position + target_center)
	_visitor_path.append(visitor.global_position + visitor_center)
	_draw_trail(_target_trail, _target_path)
	_draw_trail(_visitor_trail, _visitor_path)
	aim_visitor_at_focus()
	if _camera != null:
		_camera.fov = _base_fov + fov_kick * bump
	if _overlay != null:
		(_overlay.material as ShaderMaterial).set_shader_parameter("edge", 0.6 * bump)
	for ring in _rings:
		ring.scale = Vector3(1.0 + 0.25 * bump, 0.25, 1.0 + 0.25 * bump)

func _finish() -> void:
	if is_instance_valid(target):
		target.global_position = _target_end
	if is_instance_valid(visitor):
		visitor.global_position = _visitor_end
	aim_visitor_at_focus()
	if _camera != null:
		_camera.fov = _base_fov
	if _overlay_layer != null:
		_overlay_layer.queue_free()
		_overlay_layer = null
		_overlay = null
	_snap_feet(target)
	_snap_feet(visitor)
	var tree := get_tree()
	tree.paused = false
	if on_done.is_valid():
		on_done.call()
	tree.create_timer(0.2, false, true).timeout.connect(_set_exception.bind(false))
	var fade := create_tween()
	fade.tween_interval(LINGER)
	fade.tween_method(_fade, 1.0, 0.0, FADE)
	fade.tween_callback(queue_free)

## Turns the visitor so the crosshair (the centre of its camera) sits on the focus point.
## In third person the camera hangs off to the side of the pivot, so this is solved a
## few times rather than just pointing the pivot at the target.
func aim_visitor_at_focus() -> void:
	if _yaw == null or _pitch == null or not is_instance_valid(focus):
		return
	var point := focus.global_position
	var offset := Vector3.ZERO
	if _camera != null:
		offset = _pitch.global_transform.affine_inverse() * _camera.global_position
	var yaw := _yaw.rotation.y
	var pitch := _pitch.rotation.x
	var parent_basis := Basis.IDENTITY
	var parent := _yaw.get_parent() as Node3D
	if parent != null:
		parent_basis = parent.global_basis.orthonormalized()
	for _i in 8:
		var look := parent_basis * Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
		var eye := _pitch.global_position + look * offset
		var to_point := parent_basis.inverse() * (point - eye)
		if to_point.length_squared() < 0.0001:
			break
		yaw = atan2(-to_point.x, -to_point.z)
		pitch = atan2(to_point.y, Vector2(to_point.x, to_point.z).length())
	pitch = clampf(pitch, deg_to_rad(_min_pitch), deg_to_rad(_max_pitch))
	_yaw.rotation.y = yaw
	_pitch.rotation.x = pitch
	if _visitor_blob != null:
		_visitor_blob.rotation.y = yaw + PI
	if _visitor_arm != null:
		_visitor_arm.rotation.x = -pitch

func _set_exception(on: bool) -> void:
	var a := target as PhysicsBody3D
	var b := visitor as PhysicsBody3D
	if a == null or b == null or not is_instance_valid(a) or not is_instance_valid(b):
		return
	if on:
		a.add_collision_exception_with(b)
		b.add_collision_exception_with(a)
	else:
		a.remove_collision_exception_with(b)
		b.remove_collision_exception_with(a)

func _snap_feet(body: Node) -> void:
	if not is_instance_valid(body):
		return
	var legs := body.get_node_or_null("Blob/Skeleton/Legs")
	if legs != null and legs.has_method("snap_feet"):
		legs.call("snap_feet")

func _fade(amount: float) -> void:
	for mat in _fade_mats:
		var c := mat.albedo_color
		c.a = mat.get_meta("alpha", 1.0) * amount
		mat.albedo_color = c
	for mat in _outline_mats:
		mat.set_shader_parameter("outline_width", 0.06 * amount)

func _unshaded(color: Color, alpha: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.set_meta("alpha", alpha)
	_fade_mats.append(mat)
	return mat

func _spawn_ghost(at: Vector3, mesh: Mesh, color: Color) -> void:
	var shape := mesh
	if shape == null:
		var capsule := CapsuleMesh.new()
		capsule.radius = 1.1
		capsule.height = 3.5
		shape = capsule
	var ghost := MeshInstance3D.new()
	ghost.mesh = shape
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost.material_override = _unshaded(color, GHOST_ALPHA)
	var outline := ShaderMaterial.new()
	outline.shader = load("res://shaders/outline.gdshader")
	outline.set_shader_parameter("outline_color", color)
	outline.set_shader_parameter("outline_width", 0.06)
	_outline_mats.append(outline)
	ghost.material_overlay = outline
	add_child(ghost)
	ghost.global_position = at
	var aabb := shape.get_aabb()
	_ghosts.append([ghost, aabb.size.y * 0.5, maxf(aabb.size.x, aabb.size.z) * 0.5])

func _spawn_ring(at: Vector3, color: Color) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 1.25
	torus.outer_radius = 1.55
	torus.rings = 32
	torus.ring_segments = 6
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.material_override = _unshaded(color, 0.9)
	add_child(ring)
	ring.global_position = at + Vector3.UP * 0.08
	ring.scale = Vector3(1.0, 0.25, 1.0)
	_rings.append(ring)

func _make_trail(color: Color) -> MeshInstance3D:
	var trail := MeshInstance3D.new()
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail.material_override = _unshaded(color, 0.95)
	add_child(trail)
	trail.global_transform = Transform3D.IDENTITY
	return trail

func _draw_trail(trail: MeshInstance3D, path: PackedVector3Array) -> void:
	if path.size() < 2 or _dot_verts.is_empty():
		return
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := 0
	var carry := 0.0
	var count := path.size()
	for i in range(1, count):
		var from := path[i - 1]
		var to := path[i]
		var length := from.distance_to(to)
		var along := carry
		while along < length:
			var at := from.lerp(to, along / length)
			# Dots grow toward the body so the trail reads as motion, not a static line.
			var size := TRAIL_DOT * lerpf(0.45, 1.25, float(i) / float(count - 1))
			for v in _dot_verts.size():
				tool.set_normal(_dot_norms[v])
				tool.add_vertex(_dot_verts[v] * size + at)
			for index in _dot_indices:
				tool.add_index(index + base)
			base += _dot_verts.size()
			along += TRAIL_SPACING
		carry = along - length
	if base == 0:
		return
	trail.mesh = tool.commit()

func _cache_dot() -> void:
	var dot := SphereMesh.new()
	dot.radius = 1.0
	dot.height = 2.0
	dot.radial_segments = 8
	dot.rings = 4
	var arrays := dot.surface_get_arrays(0)
	_dot_verts = arrays[Mesh.ARRAY_VERTEX]
	_dot_norms = arrays[Mesh.ARRAY_NORMAL]
	_dot_indices = arrays[Mesh.ARRAY_INDEX]

func _build_overlay() -> void:
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.layer = 4
	add_child(_overlay_layer)
	_overlay = ColorRect.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	var shader := Shader.new()
	shader.code = FLASH_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("tint", visitor_color)
	_overlay.material = mat
	_overlay_layer.add_child(_overlay)
