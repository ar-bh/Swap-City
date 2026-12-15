extends RefCounted

## Dotted lines drawn with one MultiMesh per line instead of rebuilding a mesh of
## spheres every frame (that was the main source of lag with several enemies aiming).

const MAX_DOTS := 500

static func place(line: MeshInstance3D, from: Vector3, dir: Vector3, count: int, spacing: float, radius: float = 0.07) -> void:
	var mm := _multimesh(line, radius)
	count = clampi(count, 0, MAX_DOTS)
	mm.visible_instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, from + dir * (spacing * (float(i) + 0.5))))
	line.mesh = null
	line.global_transform = Transform3D.IDENTITY
	line.visible = true

static func _multimesh(line: MeshInstance3D, radius: float) -> MultiMesh:
	var holder := line.get_node_or_null("Dots") as MultiMeshInstance3D
	if holder == null:
		holder = MultiMeshInstance3D.new()
		holder.name = "Dots"
		holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var dot := SphereMesh.new()
		dot.radius = radius
		dot.height = radius * 2.0
		dot.radial_segments = 8
		dot.rings = 4
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = dot
		mm.instance_count = MAX_DOTS
		mm.visible_instance_count = 0
		holder.multimesh = mm
		line.add_child(holder)
	holder.material_override = line.material_override
	return holder.multimesh
