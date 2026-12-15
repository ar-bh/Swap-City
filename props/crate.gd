extends RigidBody3D

## Placeholder crate. Blocks bullets, gets knocked around by blasts, and can be
## swapped with just like an enemy: shoot it and you take its place.

const _SwapFX := preload("res://swap/swap_fx.gd")

@export var swappable := true
@export var size := 2.5
@export var swap_color := Color(1.0, 0.58, 0.12, 1.0)

## True while the game is paused for this crate's swap.
var swapping := false
var _burning := false

func _ready() -> void:
	add_to_group("crate")

func swap_with(visitor: Node3D) -> void:
	if swapping or not swappable or _burning:
		return
	swapping = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	freeze = true
	var ghost := BoxMesh.new()
	ghost.size = Vector3.ONE * size
	var fx := _SwapFX.new()
	fx.target = self
	fx.visitor = visitor
	fx.focus = self
	fx.target_color = swap_color
	fx.target_foot = Vector3(0.0, -size * 0.5, 0.0)
	fx.target_center = Vector3.ZERO
	fx.target_ghost_mesh = ghost
	fx.side = 0.9
	fx.on_done = _on_swap_done.bind(visitor)
	get_tree().current_scene.add_child(fx)
	fx.start()

func _on_swap_done(visitor: Node3D) -> void:
	swapping = false
	freeze = false
	sleeping = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	if is_instance_valid(visitor):
		var tracer := visitor.get_node_or_null("Tracer") as Node3D
		if tracer != null:
			tracer.visible = false

## Blasts shove crates around.
func blast(from: Vector3, strength: float) -> void:
	if swapping or _burning:
		return
	var away := global_position - from
	if away.length_squared() < 0.0001:
		away = Vector3.UP
	sleeping = false
	apply_central_impulse((away.normalized() + Vector3.UP * 0.6) * strength * mass * 0.5)

## Lava eats crates.
func burn() -> void:
	if _burning:
		return
	_burning = true
	swappable = false
	set_deferred("freeze", true)
	collision_layer = 0
	var tween := create_tween()
	tween.tween_property(self, "global_position", global_position + Vector3.DOWN * size, 0.8)
	tween.tween_callback(queue_free)
