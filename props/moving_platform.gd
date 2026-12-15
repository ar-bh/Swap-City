@tool
extends AnimatableBody3D

## A slab that slides back and forth between its start position and start + travel.
## Anything standing on it (player, enemies) rides along.

const _Tex := preload("res://assets/kenney_prototype-textures/PNG/Purple/texture_01.png")

@export var size := Vector3(7.0, 0.6, 7.0):
	set(value):
		size = value
		_rebuild()
@export var travel := Vector3(0.0, 0.0, 10.0)
@export var period := 6.0
@export_range(0.0, 1.0) var phase := 0.0

var _origin := Vector3.ZERO
var _time := 0.0
var _mesh: MeshInstance3D
var _shape: CollisionShape3D

func _ready() -> void:
	_rebuild()
	if Engine.is_editor_hint():
		return
	sync_to_physics = true
	_origin = position
	_time = phase * period
	position = _origin + travel * _blend()

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or period <= 0.0:
		return
	_time += delta
	position = _origin + travel * _blend()

func _blend() -> float:
	return 0.5 - 0.5 * cos(TAU * _time / period)

func _rebuild() -> void:
	if not is_node_ready():
		return
	if _mesh == null:
		_mesh = MeshInstance3D.new()
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = _Tex
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3(0.25, 0.25, 0.25)
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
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
