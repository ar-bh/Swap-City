extends Node3D

var _source: Skeleton3D
var _bones: Skeleton3D
var _hip := 0
var _hip_rest := Vector3.ZERO
var _hip_rest_basis := Basis.IDENTITY
var _pelvis := Vector3.ZERO
var _scale := 1.0
var _flip_x := false
var _base_position := Vector3.ZERO

@onready var _player: CharacterBody3D = $Player
@onready var _clip: Node3D = $Clip
@onready var _camera: Camera3D = $Camera3D

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_player.set_physics_process(false)
	_player.set_process(false)
	_player.set_process_unhandled_input(false)
	var blob := _player.get_node("Blob") as Node3D
	blob.rotation = Vector3.ZERO
	var view := _player.find_child("Camera3D", true, false) as Camera3D
	if view != null:
		view.current = false
	var crosshair := _player.get_node_or_null("CanvasLayer")
	if crosshair != null:
		crosshair.visible = false
	var gun := _player.find_child("GunMount", true, false) as Node3D
	if gun != null:
		gun.visible = false
	_camera.current = true
	_camera.look_at(Vector3(0.0, 1.6, 0.0), Vector3.UP)
	_bones = _player.get_node("Blob/Skeleton") as Skeleton3D
	var ik := _bones.get_node("TwoBoneIK3D") as SkeletonModifier3D
	ik.active = false
	_stop_proc(_bones.get_node("Legs"))
	_stop_proc(_bones.get_node("Arms"))
	_source = _clip.find_child("Skeleton3D", true, false) as Skeleton3D
	_hip = _source.find_bone("mixamorig_Hips")
	var rest := _source.get_bone_global_rest(_hip)
	_hip_rest = rest.origin
	_hip_rest_basis = rest.basis
	var right_foot := _rest_local("mixamorig_RightFoot")
	_flip_x = right_foot.x > 0.0
	if _flip_x:
		right_foot.x = -right_foot.x
	var right_hip := _bones.get_bone_global_rest(_bones.find_bone("RightHip")).origin
	var left_hip := _bones.get_bone_global_rest(_bones.find_bone("LeftHip")).origin
	_pelvis = (right_hip + left_hip) * 0.5
	var blob_foot := _bones.get_bone_global_rest(_bones.find_bone("RightFoot")).origin - _pelvis
	_scale = blob_foot.length() / maxf(right_foot.length(), 0.001)
	_base_position = _player.position
	var animator := _clip.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var clip := animator.get_animation("mixamo_com").duplicate() as Animation
	clip.loop_mode = Animation.LOOP_LINEAR
	var library := AnimationLibrary.new()
	library.add_animation("dance", clip)
	animator.add_animation_library("loop", library)
	animator.play("loop/dance")
	_clip.visible = false

func _stop_proc(node: Node) -> void:
	node.set_process(false)
	node.set_physics_process(false)
	for conn in _bones.skeleton_updated.get_connections():
		var call := conn["callable"] as Callable
		if call.get_object() == node:
			_bones.skeleton_updated.disconnect(call)

func _process(_delta: float) -> void:
	var pose := _source.get_bone_global_pose(_hip)
	var shift := pose.origin - _hip_rest
	if _flip_x:
		shift.x = -shift.x
	var turned := _hip_rest_basis.inverse() * pose.basis
	if _flip_x:
		var euler := turned.get_euler()
		euler.y = -euler.y
		euler.z = -euler.z
		turned = Basis.from_euler(euler)
	_player.global_transform = Transform3D(turned, _base_position + shift * _scale)
	_solve("RightHip", "RightKnee", "RightFoot", "mixamorig_RightFoot", "mixamorig_RightLeg")
	_solve("LeftHip", "LeftKnee", "LeftFoot", "mixamorig_LeftFoot", "mixamorig_LeftLeg")
	_solve("RightShoulder", "RightElbow", "RightHand", "mixamorig_RightHand", "mixamorig_RightForeArm")
	_solve("LeftShoulder", "LeftElbow", "LeftHand", "mixamorig_LeftHand", "mixamorig_LeftForeArm")
	_bones.force_update_all_bone_transforms()
	_set_limb($"Player/Blob/Skeleton/Legs/RightPath", "RightHip", "RightKnee", "RightFoot")
	_set_limb($"Player/Blob/Skeleton/Legs/LeftPath", "LeftHip", "LeftKnee", "LeftFoot")
	_set_limb($"Player/Blob/Skeleton/Arms/RightPath", "RightShoulder", "RightElbow", "RightHand")
	_set_limb($"Player/Blob/Skeleton/Arms/LeftPath", "LeftShoulder", "LeftElbow", "LeftHand")

func _solve(root_name: String, mid_name: String, end_name: String, goal_name: String, pole_name: String) -> void:
	var root_i := _bones.find_bone(root_name)
	var mid_i := _bones.find_bone(mid_name)
	var end_i := _bones.find_bone(end_name)
	var root_rest := _bones.get_bone_rest(root_i)
	var mid_rest := _bones.get_bone_rest(mid_i)
	var end_rest := _bones.get_bone_rest(end_i)
	var root_pos := _bones.get_bone_global_rest(root_i).origin
	var goal := _mapped(goal_name)
	var pole := _mapped(pole_name)
	var upper := mid_rest.origin.length()
	var lower := end_rest.origin.length()
	var reached := _reached(root_pos, goal, upper, lower)
	var mid := _joint(root_pos, reached, pole, upper, lower)
	_aim(root_i, mid_rest.origin, root_rest.basis, mid - root_pos)
	var parent_basis := _bones.get_bone_pose(root_i).basis
	_aim(mid_i, end_rest.origin, mid_rest.basis, parent_basis.inverse() * (reached - mid))
	_bones.set_bone_pose_position(end_i, end_rest.origin)
	_bones.set_bone_pose_rotation(end_i, end_rest.basis.get_rotation_quaternion())

func _aim(bone: int, child_origin: Vector3, rest_basis: Basis, want: Vector3) -> void:
	var rest_dir := rest_basis * child_origin
	var align := _quat(rest_dir, want)
	var rest := _bones.get_bone_rest(bone)
	_bones.set_bone_pose_position(bone, rest.origin)
	_bones.set_bone_pose_rotation(bone, align * rest_basis.get_rotation_quaternion())

func _reached(root: Vector3, target: Vector3, upper: float, lower: float) -> Vector3:
	var reach := target - root
	var dir := Vector3.DOWN
	if reach.length_squared() > 0.000001:
		dir = reach.normalized()
	var dist := clampf(reach.length(), absf(upper - lower) + 0.001, upper + lower - 0.001)
	return root + dir * dist

func _joint(root: Vector3, target: Vector3, pole: Vector3, upper: float, lower: float) -> Vector3:
	var reach := target - root
	var dir := Vector3.DOWN
	if reach.length_squared() > 0.000001:
		dir = reach.normalized()
	var dist := clampf(reach.length(), absf(upper - lower) + 0.001, upper + lower - 0.001)
	var cos_ang := clampf((upper * upper + dist * dist - lower * lower) / (2.0 * upper * dist), -1.0, 1.0)
	var along := cos_ang * upper
	var out := sqrt(maxf(upper * upper - along * along, 0.0))
	var bend := pole - root
	bend = bend - dir * bend.dot(dir)
	if bend.length_squared() < 0.0001:
		bend = dir.cross(Vector3.UP)
	if bend.length_squared() < 0.0001:
		bend = dir.cross(Vector3.RIGHT)
	return root + dir * along + bend.normalized() * out

func _quat(from: Vector3, to: Vector3) -> Quaternion:
	var a := from.normalized()
	var b := to.normalized()
	var dot := a.dot(b)
	if dot > 0.9999:
		return Quaternion.IDENTITY
	if dot < -0.9999:
		var axis := a.cross(Vector3.UP)
		if axis.length_squared() < 0.0001:
			axis = a.cross(Vector3.RIGHT)
		return Quaternion(axis.normalized(), PI)
	return Quaternion(a, b)

func _mapped(bone_name: String) -> Vector3:
	var hip := _source.get_bone_global_pose(_hip)
	var local: Vector3 = hip.affine_inverse() * _source.get_bone_global_pose(_source.find_bone(bone_name)).origin
	if _flip_x:
		local.x = -local.x
	return _pelvis + local * _scale

func _rest_local(bone_name: String) -> Vector3:
	var hip := _source.get_bone_global_rest(_hip)
	return hip.affine_inverse() * _source.get_bone_global_rest(_source.find_bone(bone_name)).origin

func _set_limb(path: Path3D, root_name: String, mid_name: String, end_name: String) -> void:
	var curve := path.curve
	if curve == null:
		return
	var root := _point(root_name)
	var mid := _point(mid_name)
	var end := _point(end_name)
	var steps := 12
	if curve.point_count != steps:
		curve.clear_points()
		for _i in steps:
			curve.add_point(Vector3.ZERO)
	for i in steps:
		var t := float(i) / float(steps - 1)
		var point := root.lerp(mid, t * 2.0)
		if t >= 0.5:
			point = mid.lerp(end, (t - 0.5) * 2.0)
		curve.set_point_position(i, point)
		curve.set_point_in(i, Vector3.ZERO)
		curve.set_point_out(i, Vector3.ZERO)

func _point(bone_name: String) -> Vector3:
	return _bones.get_bone_global_pose(_bones.find_bone(bone_name)).origin
