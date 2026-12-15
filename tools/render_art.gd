extends SceneTree
# godot --script art.gd -- <mode> <out_dir>
#   mode: shots (1280x720 window) | cover (1260x1000) | banner (1920x480) | icon (1024x1024)
var out := ""

func _initialize() -> void:
	_run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await process_frame

func grab(path: String, size: Vector2i = Vector2i.ZERO) -> void:
	var g := root.get_node("Game")
	(g.get("_tip") as CanvasItem).visible = false
	(g.get("_fps") as CanvasItem).visible = false
	for fx in root.find_children("SwapFX", "", true, false):
		var layer := fx.get("_overlay_layer") as CanvasLayer
		if layer != null:
			layer.visible = false
	await frames(3)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if size != Vector2i.ZERO:
		img.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	img.save_png(out + "/" + path)
	print("saved ", path, " ", img.get_size())

func hud(on: bool) -> void:
	var g := root.get_node("Game")
	for n in ["_fps", "_tip", "_note"]:
		(g.get(n) as CanvasItem).visible = false
	(g.get("_ammo") as CanvasItem).visible = on

func load_level(path: String) -> void:
	change_scene_to_file(path)
	for i in 60:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == path:
			break
	for e in get_nodes_in_group("enemy"):
		e.set("track_time", 999.0)
	await frames(25)

func dance_stage(title_size: int, title_pos: Vector2) -> Node:
	var scene: Node = (load("res://dance/dance.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	(scene.get_node("Floor") as Node3D).visible = false
	var world := scene.get_node("WorldEnvironment") as WorldEnvironment
	var env := world.environment.duplicate() as Environment
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.WHITE
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	world.environment = env
	if title_size > 0:
		var layer := CanvasLayer.new()
		scene.add_child(layer)
		var label := Label.new()
		label.text = "swapcity"
		label.add_theme_font_size_override("font_size", title_size)
		label.add_theme_color_override("font_color", Color(0.1, 0.1, 0.12))
		label.position = title_pos
		layer.add_child(label)
	return scene

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[1]
	hud(false)
	match args[0]:
		"cover":
			var s := dance_stage(150, Vector2(70, 40))
			var cam := s.get_node("Camera3D") as Camera3D
			cam.h_offset = -0.6
			cam.v_offset = 0.5
			await frames(60)
			await grab("cover.png", Vector2i(630, 500))
		"banner":
			var s := dance_stage(170, Vector2(90, 120))
			var cam := s.get_node("Camera3D") as Camera3D
			cam.fov = 34
			cam.h_offset = -1.05
			cam.v_offset = 0.1
			await frames(60)
			await grab("banner.png")
		"icon":
			var s := dance_stage(0, Vector2.ZERO)
			var cam := s.get_node("Camera3D") as Camera3D
			var blob := s.get_node("Player/Blob") as Node3D
			await frames(40)
			cam.fov = 36
			cam.look_at(blob.global_position + Vector3(0, -0.25, 0))
			await frames(5)
			await grab("icon.png", Vector2i(512, 512))
		"shots":
			var picks := [
				["res://levels/level_01_elevator.tscn", "screenshot_elevator.png", Vector3(5, 4.2, -12), 0],
				["res://levels/level_04_foundry.tscn", "screenshot_foundry.png", Vector3(-6, 9, 4), 0],
				["res://levels/level_05_subway.tscn", "screenshot_subway.png", Vector3(8, 6, 2), 0],
				["res://levels/level_06_bar.tscn", "screenshot_bar.png", Vector3(-2.5, 6.5, 9), 0],
				["res://levels/level_07_rooftops.tscn", "screenshot_rooftops.png", Vector3(10, 12, 8), 0],
			]
			var only: String = args[2] if args.size() > 2 else ""
			for pick in picks:
				if only != "" and not only.split(",").has(str(pick[1]).get_basename().get_slice("_", 1)):
					continue
				await load_level(pick[0])
				hud(true)
				var p := get_first_node_in_group("player") as Node3D
				var centre := Vector3.ZERO
				var enemies := get_nodes_in_group("enemy")
				for e in enemies:
					centre += (e as Node3D).global_position
				centre /= maxf(1.0, enemies.size())
				var cam := Camera3D.new()
				current_scene.add_child(cam)
				cam.global_position = p.global_position + pick[2]
				cam.look_at(p.global_position.lerp(centre, 0.55) + Vector3(0, 1.5, 0))
				cam.fov = 70
				cam.current = true
				await grab(pick[1])
			if only != "" and not only.split(",").has("swap"):
				quit()
				return
			# mid-swap, seen over the shoulder: trails crossing, ring where you stood
			await load_level("res://levels/level_02_office.tscn")
			hud(true)
			var p := get_first_node_in_group("player") as Node3D
			var target := get_nodes_in_group("enemy")[2] as Node3D
			var start := p.global_position
			var total := start.distance_to(target.global_position)
			var side := Camera3D.new()
			current_scene.add_child(side)
			side.global_position = start.lerp(target.global_position, 0.5) + Vector3(11, 9, 6)
			side.look_at(start.lerp(target.global_position, 0.5) + Vector3(0, 1.5, 0))
			side.fov = 65
			Engine.time_scale = 0.03
			p.call("_try_swap", target, Vector3.FORWARD)
			while p.global_position.distance_to(start) < total * 0.4:
				await process_frame
			await grab("screenshot_swap.png")
			Engine.time_scale = 1.0
	quit()
