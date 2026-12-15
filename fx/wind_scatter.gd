class_name WindScatter
extends Node3D

const LIFE := 1.05

var _pieces: Array[MeshInstance3D] = []
var _vel: Array[Vector3] = []
var _axis: Array[Vector3] = []
var _rate: Array[float] = []
var _release: Array[float] = []
var _age := 0.0
var _done := Callable()
var _shot := Vector3(0.0, 4.0, -32.0)
var _close_view := false

func blow(body: Node3D, done: Callable, direction: Vector3) -> void:
	var dir := direction
	if dir.length_squared() < 0.0001:
		dir = Vector3(0.0, 0.12, -1.0)
	dir = dir.normalized()
	_shot = dir * 16.0 + Vector3.UP * 2.4
	name = "WindScatter"
	_done = done
	process_mode = Node.PROCESS_MODE_ALWAYS
	_close_view = _camera_inside(body)
	_gather(body)
	if _close_view:
		_lay_across_view()
	_assign_release()
	body.visible = false

func _camera_inside(body: Node3D) -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return false
	return camera.global_position.distance_to(body.global_position) < 1.8

func _lay_across_view() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var look := -camera.global_basis.z
	var right := camera.global_basis.x
	var up := camera.global_basis.y
	var origin := camera.global_position
	var dir := _shot.normalized()
	var side := _side()
	var lift := side.cross(dir)
	for i in _pieces.size():
		var piece := _pieces[i]
		var to_piece := piece.global_position - origin
		var ahead := to_piece.dot(look)
		if ahead < 0.65 or to_piece.length() < 0.5:
			var dist := randf_range(0.9, 2.5)
			var across := randf_range(-1.05, 1.05)
			var rise := randf_range(-0.5, 0.65)
			piece.global_position = origin + look * dist + right * across + up * rise
			piece.scale = Vector3.ONE * randf_range(0.55, 0.85)
		var fan := side * randf_range(-7.0, 7.0) + lift * randf_range(-3.0, 5.0)
		_vel[i] = dir * randf_range(9.0, 15.0) + fan

func _gather(node: Node) -> void:
	if node is CSGPolygon3D:
		_from_tube(node as CSGPolygon3D)
	elif node is MeshInstance3D:
		_from_mesh(node as MeshInstance3D)
	for child in node.get_children():
		_gather(child)

func _from_tube(tube: CSGPolygon3D) -> void:
	if not tube.visible and not tube.has_meta("fast_tube"):
		return
	var path := tube.get_node_or_null(tube.path_node) as Path3D
	if path == null or path.curve == null:
		return
	var length := path.curve.get_baked_length()
	var color := _albedo(tube.material)
	var distance := 0.09
	while distance < length:
		var local: Vector3 = path.curve.sample_baked(distance)
		_add_piece(path.global_transform * local, color, randf_range(0.32, 0.46), false)
		distance += 0.3

func _from_mesh(mesh_node: MeshInstance3D) -> void:
	if mesh_node.mesh == null or mesh_node.get_parent() is Marker3D:
		return
	var aabb := mesh_node.get_aabb()
	var scale := mesh_node.global_transform.basis.get_scale().abs()
	var longest := maxf(aabb.size.x * scale.x, maxf(aabb.size.y * scale.y, aabb.size.z * scale.z))
	if longest < 0.05 or longest > 4.0:
		return
	var color := _albedo(mesh_node.get_active_material(0))
	var gun := _under_gun(mesh_node)
	var body := mesh_node.name == "Body"
	var count := 2
	if body:
		count = 20
	elif gun:
		count = 3 if _close_view else 2
	elif longest > 0.35:
		count = 3
	for _i in count:
		var local := _box_point(aabb)
		if body:
			local = _ball_point(aabb.get_center(), aabb.size.x * 0.42)
		var size := clampf(longest * 0.45, 0.16, 0.4)
		if body:
			size = randf_range(0.42, 0.64)
		_add_piece(mesh_node.global_transform * local, color, size, body or not gun)

func _under_gun(node: Node) -> bool:
	var current := node.get_parent()
	while current != null:
		if current.name == "SpaceGun" or current.name == "Pistol":
			return true
		current = current.get_parent()
	return false

func _ball_point(center: Vector3, radius: float) -> Vector3:
	var dir := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
	if dir.length_squared() < 0.0001:
		dir = Vector3.UP
	dir = dir.normalized()
	return center + dir * radius * pow(randf(), 0.34)

func _box_point(aabb: AABB) -> Vector3:
	var origin := aabb.position
	var size := aabb.size
	return Vector3(
		randf_range(origin.x, origin.x + size.x),
		randf_range(origin.y, origin.y + size.y),
		randf_range(origin.z, origin.z + size.z)
	)

func _albedo(mat: Material) -> Color:
	var color := Color(0.75, 0.78, 0.8, 1.0)
	if mat is BaseMaterial3D:
		color = (mat as BaseMaterial3D).albedo_color
	var shade := randf_range(0.78, 1.0)
	return Color(color.r * shade, color.g * shade, color.b * shade, 1.0)

func _side() -> Vector3:
	var dir := _shot.normalized()
	var side := dir.cross(Vector3.UP)
	if side.length_squared() < 0.0001:
		side = Vector3.RIGHT
	return side.normalized()

func _add_piece(at: Vector3, color: Color, size: float, round: bool) -> void:
	var piece := MeshInstance3D.new()
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if round:
		var sphere := SphereMesh.new()
		sphere.radius = size * 0.5
		sphere.height = size
		sphere.radial_segments = 8
		sphere.rings = 4
		piece.mesh = sphere
	else:
		var box := BoxMesh.new()
		box.size = Vector3(size, size * randf_range(0.75, 1.2), size * randf_range(0.7, 1.15))
		piece.mesh = box
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	piece.material_override = mat
	add_child(piece)
	piece.global_position = at
	piece.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	var axis := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
	if axis.length_squared() < 0.0001:
		axis = Vector3.UP
	var side := _side()
	var lift := side.cross(_shot.normalized())
	var spread := side * randf_range(-4.0, 4.0) + lift * randf_range(-1.2, 2.6)
	_pieces.append(piece)
	_vel.append(_shot * randf_range(0.85, 1.1) + spread)
	_axis.append(axis.normalized())
	_rate.append(randf_range(1.2, 4.0))
	_release.append(0.0)

func _assign_release() -> void:
	if _pieces.is_empty():
		return
	var wind_dir := _shot.normalized()
	var min_d := 100000.0
	var max_d := -100000.0
	for piece in _pieces:
		var along := piece.global_position.dot(wind_dir)
		min_d = minf(min_d, along)
		max_d = maxf(max_d, along)
	var span := maxf(max_d - min_d, 0.001)
	for i in _pieces.size():
		var along := _pieces[i].global_position.dot(wind_dir)
		_release[i] = (along - min_d) / span * 0.05

func _process(delta: float) -> void:
	_age += delta
	var wind_dir := _shot.normalized()
	var side := wind_dir.cross(Vector3.UP)
	if side.length_squared() < 0.0001:
		side = Vector3.RIGHT
	side = side.normalized()
	var lift := side.cross(wind_dir)
	for i in _pieces.size():
		if _age < _release[i]:
			continue
		var since := _age - _release[i]
		var flutter := side * sin(since * 8.0 + float(i)) * 2.2
		flutter += lift * cos(since * 6.0 + float(i) * 0.7) * 1.2
		var vel := _vel[i].lerp(_shot + flutter, 1.0 - exp(-10.0 * delta))
		_vel[i] = vel
		var piece := _pieces[i]
		piece.global_position += vel * delta
		piece.rotate(_axis[i], _rate[i] * delta)
		if _age > 0.55:
			var fade := 1.0 - clampf((_age - 0.55) / (LIFE - 0.55), 0.0, 1.0)
			var mat := piece.material_override as StandardMaterial3D
			var color := mat.albedo_color
			color.a = fade
			mat.albedo_color = color
	if _age < LIFE:
		return
	set_process(false)
	if _done.is_valid():
		_done.call()
	queue_free()
