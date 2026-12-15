extends Node3D

## Replaces the CSGPolygon3D arm/leg tubes of a character with a plain tube mesh.
## The CSG tubes follow curves that change every frame, which made Godot redo a full
## CSG rebuild for every limb of every character each frame (the main cause of lag).
## Each replacement samples the same Path3D curve and only rebuilds when it changes.

const SIDES := 8
const RINGS := 12

var _tube: CSGPolygon3D
var _path: Path3D
var _radius := 0.14
var _dirty := true
var _mesh := ArrayMesh.new()
var _view: MeshInstance3D

static func convert_all(root: Node) -> void:
	# The foot/hand target markers carry small coloured planes for editing; hide them in game.
	for node in root.find_children("*", "MeshInstance3D", true, false):
		if node.get_parent() is Marker3D:
			(node as MeshInstance3D).visible = false
	for node in root.find_children("*", "CSGPolygon3D", true, false):
		var tube := node as CSGPolygon3D
		if tube.mode != CSGPolygon3D.MODE_PATH or tube.has_meta("fast_tube"):
			continue
		var path := tube.get_node_or_null(tube.path_node) as Path3D
		if path == null or path.curve == null:
			continue
		var fast: Node3D = (load("res://fx/fast_tubes.gd") as GDScript).new()
		fast.name = tube.name + "Fast"
		fast.call("setup", tube, path)
		path.add_child(fast)

func setup(tube: CSGPolygon3D, path: Path3D) -> void:
	_tube = tube
	_path = path
	var widest := 0.0
	for p in tube.polygon:
		widest = maxf(widest, p.length())
	if widest > 0.0:
		_radius = widest
	_view = MeshInstance3D.new()
	_view.name = "Mesh"
	_view.mesh = _mesh
	_view.material_override = tube.material
	_view.material_overlay = tube.material_overlay
	_view.cast_shadow = tube.cast_shadow
	add_child(_view)
	# Keep the CSG node for the death scatter (it reads the path and material from it),
	# but stop it from following the curve and hide it.
	tube.set_meta("fast_tube", true)
	tube.mode = CSGPolygon3D.MODE_DEPTH
	tube.visible = false
	path.curve.changed.connect(func() -> void: _dirty = true)

func _process(_delta: float) -> void:
	if _view != null and _tube != null and _view.material_overlay != _tube.material_overlay:
		_view.material_overlay = _tube.material_overlay
	if _dirty:
		_dirty = false
		_rebuild()

func _rebuild() -> void:
	var curve := _path.curve
	var length := curve.get_baked_length()
	_mesh.clear_surfaces()
	if length < 0.01:
		return
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var indices := PackedInt32Array()
	verts.resize((RINGS + 1) * SIDES + 2)
	norms.resize(verts.size())
	var up := Vector3.UP
	var prev_tangent := Vector3.ZERO
	var centers: Array[Vector3] = []
	for r in RINGS + 1:
		centers.append(curve.sample_baked(length * float(r) / float(RINGS)))
	for r in RINGS + 1:
		var a := centers[maxi(r - 1, 0)]
		var b := centers[mini(r + 1, RINGS)]
		var tangent := (b - a)
		if tangent.length_squared() < 1e-8:
			tangent = prev_tangent if prev_tangent != Vector3.ZERO else Vector3.DOWN
		tangent = tangent.normalized()
		prev_tangent = tangent
		var side := tangent.cross(up)
		if side.length_squared() < 1e-6:
			side = tangent.cross(Vector3.RIGHT)
		side = side.normalized()
		up = side.cross(tangent).normalized()
		for s in SIDES:
			var ang := TAU * float(s) / float(SIDES)
			var n := side * cos(ang) + up * sin(ang)
			verts[r * SIDES + s] = centers[r] + n * _radius
			norms[r * SIDES + s] = n
	for r in RINGS:
		for s in SIDES:
			var i0 := r * SIDES + s
			var i1 := r * SIDES + (s + 1) % SIDES
			var i2 := i0 + SIDES
			var i3 := i1 + SIDES
			indices.append_array([i0, i1, i2, i1, i3, i2])
	# End caps. Godot treats clockwise triangles as front faces.
	var first := (RINGS + 1) * SIDES
	verts[first] = centers[0]
	norms[first] = -prev_tangent
	verts[first + 1] = centers[RINGS]
	norms[first + 1] = prev_tangent
	for s in SIDES:
		indices.append_array([first, (s + 1) % SIDES, s])
		indices.append_array([first + 1, RINGS * SIDES + s, RINGS * SIDES + (s + 1) % SIDES])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = indices
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
