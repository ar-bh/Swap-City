@tool
extends Area3D

## A block of lava. Anything that falls in dies (player, enemies), crates melt.
## Resize it with `size`; the top face is the lava surface.

const _LavaShader := preload("res://props/lava.gdshader")

@export var size := Vector3(10.0, 2.4, 10.0):
	set(value):
		size = value
		_rebuild()

var _mesh: MeshInstance3D
var _shape: CollisionShape3D

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitorable = false
	_rebuild()
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body_entered)

func _rebuild() -> void:
	if not is_node_ready():
		return
	if _mesh == null:
		_mesh = MeshInstance3D.new()
		_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = _LavaShader
		_mesh.material_override = mat
		add_child(_mesh)
	if _shape == null:
		_shape = CollisionShape3D.new()
		add_child(_shape)
	var box := BoxMesh.new()
	box.size = size
	_mesh.mesh = box
	var shape := BoxShape3D.new()
	shape.size = size
	_shape.shape = shape

func _on_body_entered(body: Node3D) -> void:
	if body.has_method("die"):
		body.call("die", Vector3.UP)
	elif body.has_method("burn"):
		body.call("burn")
