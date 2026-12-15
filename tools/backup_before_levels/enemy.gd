class_name Enemy
extends CharacterBody3D

@export_group("Aim")
@export var track_time := 1.5
@export var lock_time := 0.5
@export var aim_height := 1.6
@export var turn_follow := 14.0
@export var aim_thickness := 0.1
@export var aim_color := Color(1.0, 0.85, 0.15, 1.0)
@export var lock_color := Color(1.0, 0.12, 0.08, 1.0)

@export_group("Shot")
@export var bullet_speed := 14.0
@export var bullet_color := Color(0.0, 0.0, 0.0, 1.0)
@export var gravity := 9.8 * 3.0

@export_group("Swap")
@export var swappable := true
## Frozen beat before the bodies start moving.
@export var swap_freeze := 0.2
## How long the two bodies take to trade places while the game is paused.
@export var swap_time := 0.5
## Frozen beat after they arrive, before the game resumes.
@export var swap_hold := 0.15
@export var swap_lift := 0.6
@export var swap_side := 1.2
@export var swap_fov_kick := 8.0
## Degrees per second the enemy turns while finding the player again after a swap.
@export var swap_turn_speed := 90.0

const _WindScatter: GDScript = preload("res://fx/wind_scatter.gd")

enum Phase { TRACK, LOCK, FIRE }

var _phase: Phase = Phase.TRACK
var _time := 0.0
var _locked_dir := Vector3(0.0, 0.0, 1.0)
# The bullet flies on its own, so a swap mid-flight does not stop it.
var _flying := false
var _bullet_dir := Vector3(0.0, 0.0, 1.0)
var _player: Node3D
var _aim: MeshInstance3D
# A separate red line follows the bullet, so it stays even after a swap hands _aim back to tracking.
var _shot_line: MeshInstance3D
var _dot_verts: PackedVector3Array
var _dot_norms: PackedVector3Array
var _dot_indices: PackedInt32Array
## True while the game is paused for this enemy's swap.
var swapping := false
var _dead := false
var _bullet_flown := 0.0
# After a swap the enemy keeps its old facing and turns slowly until it faces the player again.
var _recovering := false

@onready var _blob: Node3D = %Blob
@onready var _arm_aim: Node3D = %ArmAim
@onready var _gun_mount: Node3D = %GunMount
@onready var _muzzle: Marker3D = %Muzzle
@onready var _bullet: MeshInstance3D = %Bullet

func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player") as Node3D
	_bullet.top_level = true
	_bullet.visible = false
	var bullet_mesh := _bullet.mesh as SphereMesh
	if bullet_mesh != null:
		bullet_mesh.radius = 0.12
		bullet_mesh.height = 0.24
	var bullet_mat := _bullet.get_active_material(0) as StandardMaterial3D
	if bullet_mat != null:
		bullet_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bullet_mat.albedo_color = bullet_color
		bullet_mat.emission_enabled = false
	var outline := ShaderMaterial.new()
	outline.shader = load("res://shaders/outline.gdshader")
	outline.set_shader_parameter("outline_color", Color.WHITE)
	outline.set_shader_parameter("outline_width", 0.04)
	_bullet.material_overlay = outline
	var dot := SphereMesh.new()
	dot.radius = 0.07
	dot.height = 0.14
	dot.radial_segments = 10
	dot.rings = 5
	var arrays := dot.surface_get_arrays(0)
	_dot_verts = arrays[Mesh.ARRAY_VERTEX]
	_dot_norms = arrays[Mesh.ARRAY_NORMAL]
	_dot_indices = arrays[Mesh.ARRAY_INDEX]
	_aim = _make_line("AimLine", aim_color)
	_shot_line = _make_line("ShotLine", lock_color)
	_shot_line.visible = false

func _make_line(line_name: String, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = line_name
	node.top_level = true
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	node.material_override = mat
	add_child(node)
	return node

func _physics_process(delta: float) -> void:
	if _dead:
		return
	if not is_on_floor():
		velocity.y -= gravity * delta
	velocity.x = 0.0
	velocity.z = 0.0
	move_and_slide()
	_find_player()
	if _flying:
		_fly(delta)
	match _phase:
		Phase.TRACK:
			_track(delta)
		Phase.LOCK:
			_lock(delta)

func _find_player() -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D

func _track(delta: float) -> void:
	if _player != null:
		var target := _player.global_position + Vector3.UP * aim_height
		_aim_at(target, delta)
		_locked_dir = _barrel_dir()
	_show_line(_aim, _muzzle.global_position, _locked_dir, aim_color)
	if _recovering or not _sees_player():
		_time = 0.0
		return
	_time += delta
	if _time < track_time:
		return
	if _player != null:
		_snap_barrel_at(_player.global_position + Vector3.UP * aim_height)
		_locked_dir = _barrel_dir()
	_time = 0.0
	_phase = Phase.LOCK

func _lock(delta: float) -> void:
	_show_line(_aim, _muzzle.global_position, _locked_dir, lock_color)
	_time += delta
	if _time < lock_time:
		return
	_time = 0.0
	_bullet.visible = true
	_bullet.global_position = _muzzle.global_position + _locked_dir * 0.2
	_bullet_dir = _locked_dir
	_bullet_flown = 0.0
	_flying = true
	_aim.visible = false
	_show_line(_shot_line, _bullet.global_position, _bullet_dir, lock_color)
	_phase = Phase.FIRE

func _fly(delta: float) -> void:
	var step := bullet_speed * delta
	var from := _bullet.global_position
	# The player moves before this runs. If they stepped onto the bullet, the
	# next ray starts inside them and Godot will not report that body.
	var buried := _touching(from)
	if buried != null and not (buried == self and _bullet_flown < 2.4):
		_bullet.global_position = from
		_end_shot({"collider": buried, "position": from})
		return
	var to := from + _bullet_dir * step
	var hit := _spherecast(from, to)
	_bullet_flown += step
	if not hit.is_empty():
		var struck := hit.collider as Node
		if struck == self and _bullet_flown < 2.4:
			_bullet.global_position = to
		else:
			var hit_pos: Vector3 = from
			if hit.has("position"):
				hit_pos = hit.position
			_bullet.global_position = hit_pos
			_end_shot(hit)
			return
	else:
		_bullet.global_position = to
	if _bullet_flown >= 2.4 and _covers_self(_bullet.global_position):
		_end_shot({"collider": self, "position": _bullet.global_position})
		return
	_show_line(_shot_line, _bullet.global_position, _bullet_dir, lock_color)

func _end_shot(hit: Dictionary) -> void:
	_bullet.visible = false
	_shot_line.visible = false
	_flying = false
	if _phase == Phase.FIRE:
		_time = 0.0
		_phase = Phase.TRACK
	if hit.is_empty():
		return
	var collider := hit.collider as Node
	if collider == null:
		return
	if collider == self:
		die(_bullet_dir)
		return
	if collider is Player or collider.is_in_group("player"):
		(collider as Player).die(_bullet_dir)

func _aim_at(target: Vector3, delta: float) -> void:
	var current_yaw := _blob.rotation.y
	var current_pitch := _arm_aim.rotation.x
	var solved := _barrel_angles(target, current_yaw, current_pitch)
	if _recovering:
		_blob.rotation.y = rotate_toward(current_yaw, solved.x, deg_to_rad(swap_turn_speed) * delta)
		_arm_aim.rotation.x = rotate_toward(current_pitch, solved.y, deg_to_rad(swap_turn_speed) * delta)
		if absf(angle_difference(_blob.rotation.y, solved.x)) < deg_to_rad(3.0):
			_recovering = false
		return
	var follow := 1.0 - exp(-turn_follow * delta)
	_blob.rotation.y = lerp_angle(current_yaw, solved.x, follow)
	_arm_aim.rotation.x = lerp_angle(current_pitch, solved.y, follow)

## Yaw and pitch that point the barrel at the target. The pistol sits in the
## right hand, so the body ends up turned a little off the target.
func _barrel_angles(target: Vector3, yaw: float, pitch: float) -> Vector2:
	for _step in 5:
		_blob.rotation.y = yaw
		_arm_aim.rotation.x = pitch
		var to_target := target - _muzzle.global_position
		if to_target.length_squared() < 0.0001:
			break
		var dir := to_target.normalized()
		yaw = atan2(dir.x, dir.z)
		var horizontal := Vector2(dir.x, dir.z).length()
		pitch = -atan2(dir.y, horizontal)
	return Vector2(yaw, pitch)

func _snap_barrel_at(target: Vector3) -> void:
	var solved := _barrel_angles(target, _blob.rotation.y, _arm_aim.rotation.x)
	_blob.rotation.y = solved.x
	_arm_aim.rotation.x = solved.y

## Where the pistol barrel points right now.
func _barrel_dir() -> Vector3:
	var barrel := _muzzle.global_basis.z
	if barrel.length_squared() < 0.0001:
		return Vector3(0.0, 0.0, 1.0)
	return barrel.normalized()

func swap_with(visitor: Node3D) -> void:
	if swapping or not swappable:
		return
	swapping = true
	velocity = Vector3.ZERO
	_aim.visible = false
	_time = 0.0
	_phase = Phase.TRACK

	var yaw_node := visitor.get_node_or_null("CameraYaw") as Node3D
	var pitch_node := visitor.get_node_or_null("CameraYaw/CameraPitch") as Node3D
	var visitor_blob := visitor.get_node_or_null("Blob") as Node3D
	var visitor_arm := visitor.get_node_or_null("%ArmAim") as Node3D
	var camera := visitor.get_node_or_null("%Camera3D") as Camera3D

	var my_start := global_position
	var visitor_start := visitor.global_position
	var base_fov := 75.0
	if camera != null:
		base_fov = camera.fov

	# Both bodies swing out to opposite sides so they pass around each other instead of through.
	var side := (visitor_start - my_start).cross(Vector3.UP)
	if side.length_squared() > 0.0001:
		side = side.normalized() * swap_side

	# Physics only catches up with the new positions after the game resumes, so the
	# two bodies ignore each other until then instead of shoving the player aside.
	var other := visitor as PhysicsBody3D
	if other != null:
		add_collision_exception_with(other)
		other.add_collision_exception_with(self)

	# Freeze the whole game; only this tween keeps running while it is paused.
	get_tree().paused = true
	var tween := get_tree().create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_interval(swap_freeze)
	tween.tween_method(func(t: float) -> void:
		var bump := sin(t * PI)
		var lift := Vector3.UP * swap_lift * bump
		global_position = my_start.lerp(visitor_start, t) + lift + side * bump
		visitor.global_position = visitor_start.lerp(my_start, t) + lift - side * bump
		# Stay aimed at this body the whole way across, so the trade stays in view.
		_focus_camera(yaw_node, pitch_node, visitor_blob, visitor_arm)
		if camera != null:
			camera.fov = base_fov + swap_fov_kick * bump
	, 0.0, 1.0, swap_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_interval(swap_hold)
	tween.tween_callback(func() -> void:
		global_position = visitor_start
		visitor.global_position = my_start
		if camera != null:
			camera.fov = base_fov
		_snap_feet(self)
		_snap_feet(visitor)
		swapping = false
		_recovering = true
		var tracer := visitor.get_node_or_null("Tracer") as Node3D
		if tracer != null:
			tracer.visible = false
		get_tree().paused = false
		if other != null:
			get_tree().create_timer(0.2, false, true).timeout.connect(func() -> void:
				if is_instance_valid(self) and is_instance_valid(other):
					remove_collision_exception_with(other)
					other.remove_collision_exception_with(self)))

func _snap_feet(body: Node) -> void:
	var legs := body.get_node_or_null("Blob/Skeleton/Legs")
	if legs != null and legs.has_method("snap_feet"):
		legs.call("snap_feet")

func _focus_camera(yaw_node: Node3D, pitch_node: Node3D, visitor_blob: Node3D, visitor_arm: Node3D) -> void:
	if yaw_node == null or pitch_node == null:
		return
	var to_focus := _blob.global_position - yaw_node.global_position
	if to_focus.length_squared() < 0.0001:
		return
	var yaw := atan2(-to_focus.x, -to_focus.z)
	var horizontal := Vector2(to_focus.x, to_focus.z).length()
	var pitch := atan2(-to_focus.y, horizontal)
	pitch = clampf(pitch, deg_to_rad(-75.0), deg_to_rad(75.0))
	yaw_node.rotation.y = yaw
	pitch_node.rotation.x = pitch
	if visitor_blob != null:
		visitor_blob.rotation.y = yaw + PI
	if visitor_arm != null:
		visitor_arm.rotation.x = -pitch

func _show_line(line: MeshInstance3D, from: Vector3, direction: Vector3, color: Color) -> void:
	if direction.length_squared() < 0.0001 or _dot_verts.is_empty():
		line.visible = false
		return
	var dir := direction.normalized()
	var end := from + dir * 100000.0
	var hit := _raycast(from, end, true)
	if not hit.is_empty():
		end = hit.position
	var length := from.distance_to(end)
	if length < 0.05:
		line.visible = false
		return
	var count := int(length / 0.42)
	if count < 1:
		count = 1
	if count > 500:
		count = 500
	var spacing := length / float(count)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := 0
	var vert_count := _dot_verts.size()
	for i in count:
		var at := from + dir * (spacing * (float(i) + 0.5))
		for v in vert_count:
			tool.set_normal(_dot_norms[v])
			tool.add_vertex(_dot_verts[v] + at)
		for index in _dot_indices:
			tool.add_index(index + base)
		base += vert_count
	line.mesh = tool.commit()
	line.visible = true
	line.global_transform = Transform3D.IDENTITY
	var mat := line.material_override as StandardMaterial3D
	mat.albedo_color = color

func die(direction: Vector3 = Vector3.ZERO) -> void:
	if _dead:
		return
	_dead = true
	_flying = false
	_aim.visible = false
	_shot_line.visible = false
	_bullet.visible = false
	collision_layer = 0
	var burst: Node3D = _WindScatter.new() as Node3D
	get_tree().current_scene.add_child(burst)
	burst.call("blow", _blob, queue_free, direction)

func _touching(point: Vector3) -> Node:
	var shape := SphereShape3D.new()
	shape.radius = 0.2
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = shape
	params.transform = Transform3D(Basis.IDENTITY, point)
	params.collide_with_areas = false
	params.collide_with_bodies = true
	var hits := get_world_3d().direct_space_state.intersect_shape(params, 8)
	var other: Node = null
	for hit in hits:
		var body := hit.collider as Node
		if body == null:
			continue
		if body is Player or body.is_in_group("player"):
			return body
		if body == self:
			if other == null:
				other = body
		elif other == null:
			other = body
	return other

func _spherecast(from: Vector3, to: Vector3) -> Dictionary:
	var motion := to - from
	if motion.length_squared() < 0.000001:
		return {}
	var shape := SphereShape3D.new()
	shape.radius = 0.2
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = shape
	params.transform = Transform3D(Basis.IDENTITY, from)
	params.motion = motion
	params.collide_with_areas = false
	params.collide_with_bodies = true
	if _bullet_flown < 2.4:
		params.exclude = [get_rid()]
	var space := get_world_3d().direct_space_state
	var fractions := space.cast_motion(params)
	if fractions[0] >= 1.0:
		return {}
	var contact := from + motion * clampf(fractions[1], 0.0, 1.0)
	var body := _touching(contact)
	if body == null:
		body = _touching(from + motion * fractions[0])
	if body == null:
		return _raycast(from, to, false, _bullet_flown >= 2.4)
	return {"collider": body, "position": contact}

func _covers_self(point: Vector3) -> bool:
	var params := PhysicsPointQueryParameters3D.new()
	params.position = point
	params.collide_with_areas = false
	params.collide_with_bodies = true
	var hits := get_world_3d().direct_space_state.intersect_point(params, 8)
	for hit in hits:
		if hit.collider == self:
			return true
	return false

func _raycast(from: Vector3, to: Vector3, through_player: bool = false, include_self: bool = false) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var skip: Array[RID] = []
	if not include_self:
		skip.append(get_rid())
	if through_player and _player is CollisionObject3D:
		skip.append((_player as CollisionObject3D).get_rid())
	query.exclude = skip
	return get_world_3d().direct_space_state.intersect_ray(query)

func _sees_player() -> bool:
	if _player == null:
		return false
	var target := _player.global_position + Vector3.UP * aim_height
	var hit := _raycast(_muzzle.global_position, target, false)
	if hit.is_empty():
		return true
	var collider := hit.collider as Object
	return collider is Player or (collider is Node and (collider as Node).is_in_group("player"))
