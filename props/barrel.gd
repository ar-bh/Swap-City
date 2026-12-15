extends StaticBody3D

## Explosive barrel. Shooting it (player or enemy) blows it up, killing anything
## standing in the blast that has a clear line to it, shoving crates and setting off
## nearby barrels.

@export var radius := 6.5
@export var chain_delay := 0.12
@export var blast_color := Color(1.0, 0.42, 0.08, 1.0)

var _blown := false

func _ready() -> void:
	add_to_group("barrel")

func hit_by_shot(_direction: Vector3 = Vector3.ZERO, _by: Node = null) -> void:
	explode()

func explode() -> void:
	if _blown or not is_inside_tree():
		return
	_blown = true
	var center := global_position + Vector3.UP * 1.1
	collision_layer = 0
	collision_mask = 0
	visible = false
	_spawn_blast(center)
	var game := get_node_or_null("/root/Game")
	if game != null:
		game.call("sfx", "boom", center, 2.0)
	for group in ["player", "enemy"]:
		for node in get_tree().get_nodes_in_group(group):
			var body := node as Node3D
			if body == null or not body.has_method("die"):
				continue
			var middle := body.global_position + Vector3.UP * 1.75
			if middle.distance_to(center) > radius or not _clear_line(center, body):
				continue
			body.call("die", (middle - center).normalized())
	for node in get_tree().get_nodes_in_group("crate"):
		var crate := node as Node3D
		if crate != null and crate.global_position.distance_to(center) < radius and crate.has_method("blast"):
			crate.call("blast", center, 14.0)
	for node in get_tree().get_nodes_in_group("barrel"):
		var other := node as Node3D
		if other == null or other == self or not other.has_method("explode"):
			continue
		if other.global_position.distance_to(global_position) < radius:
			get_tree().create_timer(chain_delay, false, true).timeout.connect(other.explode)
	get_tree().create_timer(0.05, false).timeout.connect(queue_free)

## Walls stop the blast; bodies, crates and other barrels don't.
func _clear_line(from: Vector3, body: Node3D) -> bool:
	var to := body.global_position + Vector3.UP * 1.75
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var skip: Array[RID] = [get_rid()]
	if body is CollisionObject3D:
		skip.append((body as CollisionObject3D).get_rid())
	query.exclude = skip
	for _i in 6:
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			return true
		var collider := hit.collider as Node
		if collider is StaticBody3D or collider is CSGShape3D or collider is AnimatableBody3D:
			if not collider.is_in_group("barrel"):
				return false
		skip.append(hit.rid)
		query.exclude = skip
	return true

func _spawn_blast(center: Vector3) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var holder := Node3D.new()
	holder.name = "Blast"
	scene.add_child(holder)
	holder.global_position = center
	var shell := _blast_sphere(blast_color, 0.75)
	var core := _blast_sphere(Color(1.0, 0.95, 0.75, 1.0), 1.0)
	holder.add_child(shell)
	holder.add_child(core)
	shell.scale = Vector3.ONE * 0.3
	core.scale = Vector3.ONE * 0.2
	var tween := holder.create_tween().set_parallel(true)
	tween.tween_property(shell, "scale", Vector3.ONE * radius, 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tween.tween_property(core, "scale", Vector3.ONE * radius * 0.55, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tween.tween_property(shell.material_override, "albedo_color:a", 0.0, 0.45).set_delay(0.08)
	tween.tween_property(core.material_override, "albedo_color:a", 0.0, 0.22).set_delay(0.04)
	tween.chain().tween_callback(holder.queue_free)

func _blast_sphere(color: Color, alpha: float) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node := MeshInstance3D.new()
	node.mesh = sphere
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
