"""Applies the swapcity gameplay changes to enemy.gd and player.gd in place.
Every edit is an exact-match replacement so the rest of the user's code is untouched."""
import re
import sys

root = sys.argv[1]


def patch(path, edits):
    with open(path, encoding="utf-8") as f:
        src = f.read()
    if "_SwapFX" in src and path.endswith("enemy.gd"):
        print("already patched", path)
        return
    if "Barrels and other props" in src and path.endswith("player.gd"):
        print("already patched", path)
        return
    for old, new in edits:
        if isinstance(old, re.Pattern):
            src, n = old.subn(lambda _m: new, src, count=1)
            if n != 1:
                raise SystemExit(f"{path}: regex not found: {old.pattern[:60]}")
            continue
        n = src.count(old)
        if n != 1:
            raise SystemExit(f"{path}: expected 1 match, found {n}: {old[:70]!r}")
        src = src.replace(old, new)
    with open(path, "w", encoding="utf-8") as f:
        f.write(src)
    print("patched", path)


# ---------------------------------------------------------------- enemy.gd
enemy_swap = '''func swap_with(visitor: Node3D) -> void:
	if swapping or not swappable or _dead:
		return
	swapping = true
	velocity = Vector3.ZERO
	_aim.visible = false
	_time = 0.0
	_phase = Phase.TRACK
	var fx := _SwapFX.new()
	fx.target = self
	fx.visitor = visitor
	fx.focus = _blob
	fx.target_color = lock_color
	fx.freeze_time = swap_freeze
	fx.travel_time = swap_time
	fx.hold_time = swap_hold
	fx.lift = swap_lift
	fx.side = swap_side
	fx.fov_kick = swap_fov_kick
	fx.on_done = _on_swap_done.bind(visitor)
	get_tree().current_scene.add_child(fx)
	fx.start()

func _on_swap_done(visitor: Node3D) -> void:
	swapping = false
	_recovering = true
	if is_instance_valid(visitor):
		var tracer := visitor.get_node_or_null("Tracer") as Node3D
		if tracer != null:
			tracer.visible = false

## Anchored enemies can't be swapped with: they get a steel body and a grey outline.
func _mark_anchored() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/outline.gdshader")
	mat.set_shader_parameter("outline_color", anchored_color)
	mat.set_shader_parameter("outline_width", 0.098)
	_blob.set("outline_material", mat)
	if _blob.has_method("_apply"):
		_blob.call("_apply", _blob)
	_paint_anchored(_blob)

func _paint_anchored(node: Node) -> void:
	if node is MeshInstance3D and node != _bullet:
		var mesh_node := node as MeshInstance3D
		var mat := mesh_node.get_active_material(0) as StandardMaterial3D
		if mat != null and mat.albedo_color.r > 0.5 and mat.albedo_color.g < 0.45:
			var steel := mat.duplicate() as StandardMaterial3D
			steel.albedo_color = anchored_body_color
			steel.albedo_texture = null
			mesh_node.material_override = steel
	for child in node.get_children():
		_paint_anchored(child)

'''

patch(f"{root}/enemy/enemy.gd", [
    ('const _WindScatter: GDScript = preload("res://fx/wind_scatter.gd")\n',
     'const _WindScatter: GDScript = preload("res://fx/wind_scatter.gd")\n'
     'const _SwapFX := preload("res://swap/swap_fx.gd")\n'),
    ('@export var swap_turn_speed := 90.0\n',
     '@export var swap_turn_speed := 90.0\n'
     '## Outline and body colour used when swappable is off ("anchored" enemies).\n'
     '@export var anchored_color := Color(0.6, 0.64, 0.72, 1.0)\n'
     '@export var anchored_body_color := Color(0.32, 0.34, 0.4, 1.0)\n'),
    ('func _ready() -> void:\n\t_player = get_tree()',
     'func _ready() -> void:\n\tadd_to_group("enemy")\n\t_player = get_tree()'),
    ('\t_shot_line = _make_line("ShotLine", lock_color)\n\t_shot_line.visible = false\n',
     '\t_shot_line = _make_line("ShotLine", lock_color)\n\t_shot_line.visible = false\n'
     '\tif not swappable:\n\t\t_mark_anchored()\n'),
    ('func _physics_process(delta: float) -> void:\n\tif _dead:\n\t\treturn\n',
     'func _physics_process(delta: float) -> void:\n\tif _dead:\n\t\treturn\n'
     '\tif global_position.y < -40.0:\n\t\tdie()\n\t\treturn\n'),
    ('\tif collider == self:\n\t\tdie(_bullet_dir)\n\t\treturn\n',
     '\tif collider == self:\n\t\tdie(_bullet_dir)\n\t\treturn\n'
     '\t# Barrels and anything else that reacts to being shot.\n'
     '\tif collider.has_method("hit_by_shot"):\n'
     '\t\tcollider.call("hit_by_shot", _bullet_dir, self)\n\t\treturn\n'
     '\t# Bullets don\'t care who they hit.\n'
     '\tif collider is Enemy:\n\t\t(collider as Enemy).die(_bullet_dir)\n\t\treturn\n'),
    (re.compile(r"func swap_with\(visitor: Node3D\) -> void:.*?(?=func _show_line\()", re.S),
     enemy_swap),
    ('\tif _dead:\n\t\treturn\n\t_dead = true\n',
     '\tif _dead:\n\t\treturn\n\t_dead = true\n\tremove_from_group("enemy")\n'),
])

# ---------------------------------------------------------------- player.gd
player_try_swap = '''func _try_swap(collider: Object, direction: Vector3) -> void:
	var body: Node = collider as Node
	# Barrels and other props that react to the shot instead of swapping.
	if body != null and body.has_method("hit_by_shot"):
		_tracer.visible = false
		body.call("hit_by_shot", direction, self)
		return
	if body == null or not swappable or not body.has_method("swap_with") or body.get("swappable") != true:
		_tracer.visible = false
		return
	body.swap_with(self)
	velocity = Vector3.ZERO
	if body.get("swapping") != true:
		_tracer.visible = false

'''

patch(f"{root}/player/player.gd", [
    (re.compile(r"func _try_swap\(collider: Object, _?direction: Vector3\) -> void:.*?(?=func _restart_level\()", re.S),
     player_try_swap),
    ('func die(direction: Vector3 = Vector3.ZERO) -> void:\n\tif _dying:\n\t\treturn\n',
     'func die(direction: Vector3 = Vector3.ZERO) -> void:\n\tif _dying:\n\t\treturn\n'
     '\t# Once the level is cleared, stray bullets and blasts can\'t take it away.\n'
     '\tvar game := get_node_or_null("/root/Game")\n'
     '\tif game != null and game.get("level_clear") == true:\n\t\treturn\n'),
    ('\tif _dying:\n\t\treturn\n\tif is_on_floor():\n',
     '\tif _dying:\n\t\treturn\n\tif global_position.y < -40.0:\n\t\tdie()\n\t\treturn\n\tif is_on_floor():\n'),
])

# ------------------------------------------------- legs.gd / arms.gd guard
# The skeleton fires one last update while a scene is being unloaded (restart, next
# level); bail out instead of reading global transforms of nodes outside the tree.
for rel in ("player/legs.gd", "player/arms.gd"):
    path = f"{root}/{rel}"
    with open(path, encoding="utf-8") as fh:
        text = fh.read()
    if "func _on_skeleton_updated() -> void:\n\tif not is_inside_tree():" in text:
        continue
    patch(path, [("func _on_skeleton_updated() -> void:\n",
                  "func _on_skeleton_updated() -> void:\n\tif not is_inside_tree():\n\t\treturn\n")])
