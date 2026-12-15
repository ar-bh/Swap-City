extends Area3D

## Launches the player straight up when they step on it.

@export var launch_speed := 26.0

@onready var _glow: Node3D = get_node_or_null("Glow") as Node3D

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitorable = false
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player") or not (body is CharacterBody3D):
		return
	var character := body as CharacterBody3D
	character.velocity.y = launch_speed
	var game := get_node_or_null("/root/Game")
	if game != null:
		game.call("sfx", "boing")
	if _glow != null:
		_glow.scale = Vector3(1.6, 1.0, 1.6)
		var tween := create_tween()
		tween.tween_property(_glow, "scale", Vector3.ONE, 0.35).set_ease(Tween.EASE_OUT)
