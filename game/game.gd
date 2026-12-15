extends Node

## Autoload "Game": level order, unlock progress, the in-level HUD and level transitions.
## Keys in a level: Esc pause menu, R restart, Tab back to the menu.

const MENU := "res://menu/menu.tscn"
const LEVELS: Array[String] = [
	"res://levels/level_01_elevator.tscn",
	"res://levels/level_02_office.tscn",
	"res://levels/level_03_warehouse.tscn",
	"res://levels/level_04_foundry.tscn",
	"res://levels/level_05_subway.tscn",
	"res://levels/level_06_bar.tscn",
	"res://levels/level_07_rooftops.tscn",
]
const NAMES: Array[String] = ["Elevator", "Office", "Warehouse", "Foundry", "Subway", "Bar", "Rooftops"]
const SAVE_PATH := "user://progress.cfg"
const CLEAR_PAUSE := 1.6
const AmmoBar := preload("res://game/ammo_bar.gd")

## True from the moment the last enemy dies until the next scene loads.
var level_clear := false
## How many levels are open, counting from the first. Always at least 1.
var unlocked := 1
## Set when the player finishes the last level, so the menu can say so.
var finished_all := false

var _scene: Node = null
var _scene_path := ""
var _seq := 0
var _enemies_at_start := 0
var _hud: CanvasLayer
var _fps: Label
var _note: Label
var _big: Label
var _ammo: Control
var _big_tween: Tween
var _tip: Label
var _tip_tween: Tween
# Hints only show up when they're needed: after dying, or when stuck.
var _last_path := ""
var _deaths := 0
var _died := false
var _level_time := 0.0
var _nudged := false
## Set when leaving a level through "levels", so the menu opens on the level list.
var open_levels := false
var _pause: CanvasLayer
var _sounds := {}
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_progress()
	_build_hud()
	_load_sounds()

func _process(delta: float) -> void:
	_fps.text = "%d FPS" % Engine.get_frames_per_second()
	var scene := get_tree().current_scene
	if scene != _scene:
		_scene = scene
		if scene != null:
			_setup(scene)
	if _scene == null or _enemies_at_start == 0:
		return
	var left := alive_enemies()
	_update_ammo(left)
	_level_time += delta
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.get("_dying") == true and not level_clear:
		_died = true
	# First level only: if they haven't fired after a while, tell them how.
	if not _nudged and level_index() == 0 and _level_time > 8.0 and player != null \
			and player.get("shots_left") == player.get("shots_total"):
		_nudged = true
		_say("click on someone to swap places", 6.0)
	if not level_clear and left == 0:
		_clear()

## Plays one of the sounds in res://audio. With a position, it gets quieter with distance
## from the camera so far-off enemy shots don't drown out your own.
func sfx(sound: String, at: Variant = null, volume_db: float = 0.0) -> void:
	var stream: AudioStream = _sounds.get(sound)
	if stream == null or _voices.is_empty():
		return
	# Everything sits well under the music/system level; individual calls adjust from here.
	var db := volume_db - 8.0
	var cam := get_viewport().get_camera_3d()
	if at is Vector3 and cam != null:
		db -= clampf(cam.global_position.distance_to(at) * 0.35, 0.0, 20.0)
	var voice := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	voice.stream = stream
	voice.volume_db = db
	voice.pitch_scale = randf_range(0.97, 1.03)
	voice.play()

func _load_sounds() -> void:
	for sound in ["shoot", "empty", "swap", "enemy_shot", "pop", "death", "boom", "boing", "clear", "tick", "click"]:
		var stream := load("res://audio/%s.wav" % sound) as AudioStream
		if stream != null:
			_sounds[sound] = stream
	for i in 10:
		var voice := AudioStreamPlayer.new()
		voice.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(voice)
		_voices.append(voice)

func alive_enemies() -> int:
	var count := 0
	for node in get_tree().get_nodes_in_group("enemy"):
		if node.get("_dead") != true:
			count += 1
	return count

func level_index() -> int:
	return LEVELS.find(_scene_path)

func is_unlocked(index: int) -> bool:
	return index >= 0 and index < unlocked

func play(index: int) -> void:
	if not is_unlocked(index):
		return
	_reset_time()
	get_tree().change_scene_to_file(LEVELS[index])

func to_menu(show_levels: bool = false) -> void:
	open_levels = show_levels
	_reset_time()
	get_tree().change_scene_to_file(MENU)

func restart() -> void:
	_reset_time()
	get_tree().reload_current_scene()

func reset_progress() -> void:
	unlocked = 1
	finished_all = false
	_save_progress()

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or level_index() < 0:
		return
	if key.physical_keycode == KEY_ESCAPE:
		if _pause.visible:
			resume()
		elif not get_tree().paused and not level_clear:
			_open_pause()
		get_viewport().set_input_as_handled()
		return
	if _pause.visible:
		return
	match key.physical_keycode:
		KEY_R:
			restart()
		KEY_TAB:
			to_menu()

func resume() -> void:
	_pause.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _open_pause() -> void:
	_pause.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _reset_time() -> void:
	if _pause != null:
		_pause.visible = false
	_seq += 1
	level_clear = false
	Engine.time_scale = 1.0
	get_tree().paused = false

func _setup(scene: Node) -> void:
	_seq += 1
	level_clear = false
	Engine.time_scale = 1.0
	_scene_path = scene.scene_file_path
	_enemies_at_start = alive_enemies()
	var in_level := _enemies_at_start > 0
	_ammo.visible = in_level
	_fps.visible = in_level
	_note.visible = in_level
	_big.visible = in_level
	_note.modulate.a = 0.0
	(_ammo as Object).call("reset")
	_tip.visible = in_level
	_tip.modulate.a = 0.0
	if _scene_path != _last_path:
		_deaths = 0
	elif _died:
		_deaths += 1
	_died = false
	_last_path = _scene_path
	_level_time = 0.0
	_nudged = false
	if in_level and _deaths > 0:
		_say(_death_hint(scene), 6.0)

func _death_hint(scene: Node) -> String:
	var tip: Variant = scene.get("hint")
	if _deaths % 2 == 0 and tip is String and tip != "":
		return tip
	return "let their own bullet hit them"

func _say(text: String, seconds: float) -> void:
	_tip.text = text
	_tip.modulate.a = 1.0
	if _tip_tween != null:
		_tip_tween.kill()
	_tip_tween = create_tween()
	_tip_tween.tween_interval(seconds)
	_tip_tween.tween_property(_tip, "modulate:a", 0.0, 0.6)

func _clear() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.get("_dying") == true:
		return
	level_clear = true
	var id := _seq
	var index := level_index()
	if index >= 0 and index + 1 < LEVELS.size():
		unlocked = maxi(unlocked, index + 2)
	elif index == LEVELS.size() - 1:
		finished_all = true
	_save_progress()
	_punch("clear", CLEAR_PAUSE - 0.2, 40)
	sfx("clear")
	_after(CLEAR_PAUSE, func() -> void:
		if id != _seq:
			return
		if index >= 0 and index + 1 < LEVELS.size():
			play(index + 1)
		else:
			to_menu())

func _after(seconds: float, callback: Callable) -> void:
	get_tree().create_timer(seconds, true, false, true).timeout.connect(callback)

func _punch(text: String, hold: float, font_size: int) -> void:
	_big.text = text
	_big.label_settings.font_size = font_size
	_big.modulate.a = 1.0
	_big.pivot_offset = _big.size * 0.5
	_big.scale = Vector2.ONE * 1.25
	if _big_tween != null:
		_big_tween.kill()
	_big_tween = create_tween().set_ignore_time_scale(true)
	_big_tween.tween_property(_big, "scale", Vector2.ONE, 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_big_tween.tween_interval(maxf(hold - 0.3, 0.0))
	_big_tween.tween_property(_big, "modulate:a", 0.0, 0.18)

func _update_ammo(enemies_left: int) -> void:
	var player := get_tree().get_first_node_in_group("player")
	var total: Variant = player.get("shots_total") if player != null else -1
	var left: Variant = player.get("shots_left") if player != null else -1
	if not (total is int) or total < 0:
		_ammo.visible = false
		return
	_ammo.visible = true
	(_ammo as Object).call("show_count", total, left)
	var stuck: bool = left == 0 and enemies_left > 0 and not level_clear and player.get("_shot_flying") != true
	_note.modulate.a = move_toward(_note.modulate.a, 1.0 if stuck else 0.0, 0.05)

func _load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		unlocked = clampi(int(cfg.get_value("progress", "unlocked", 1)), 1, LEVELS.size())
		finished_all = bool(cfg.get_value("progress", "finished_all", false))

func _save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "unlocked", unlocked)
	cfg.set_value("progress", "finished_all", finished_all)
	cfg.save(SAVE_PATH)

func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 10
	add_child(_hud)
	_fps = _label(13, HORIZONTAL_ALIGNMENT_LEFT)
	_fps.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 8)
	_fps.modulate.a = 0.7
	_ammo = AmmoBar.new()
	_hud.add_child(_ammo)
	_ammo.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE, 26)
	_note = _label(18, HORIZONTAL_ALIGNMENT_CENTER)
	_note.text = "out of shots, press r to try again"
	_note.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 92)
	_note.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_note.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_tip = _label(20, HORIZONTAL_ALIGNMENT_CENTER)
	_tip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 92)
	_tip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_big = _label(56, HORIZONTAL_ALIGNMENT_CENTER)
	_big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_big.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_big.label_settings.font_color = Color(1, 1, 1, 1)
	_big.label_settings.outline_size = 10
	_big.label_settings.outline_color = Color(0.1, 0.1, 0.12, 0.85)
	_big.modulate.a = 0.0
	for node: CanvasItem in [_ammo, _note, _big, _tip]:
		node.visible = false
	_build_pause()

func _build_pause() -> void:
	_pause = CanvasLayer.new()
	_pause.layer = 20
	_pause.visible = false
	add_child(_pause)
	var wash := ColorRect.new()
	wash.color = Color(1, 1, 1, 0.82)
	wash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.add_child(wash)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.offset_left = 72
	box.offset_top = -130
	box.offset_bottom = 130
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	_pause.add_child(box)
	box.add_child(_pause_button("resume", resume))
	box.add_child(_pause_button("restart", restart))
	box.add_child(_pause_button("levels", to_menu.bind(true)))
	box.add_child(_pause_button("main menu", to_menu.bind(false)))

func _pause_button(label: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 30)
	var ink := Color(0.1, 0.1, 0.12, 1.0)
	for state in ["font_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, ink)
	button.add_theme_color_override("font_hover_color", Color(0.25, 0.65, 1.0, 1.0))
	button.pressed.connect(func() -> void:
		sfx("click")
		action.call())
	button.mouse_entered.connect(func() -> void: sfx("tick"))
	return button

func _label(font_size: int, align: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = align
	var settings := LabelSettings.new()
	settings.font_size = font_size
	settings.font_color = Color(0.08, 0.08, 0.1, 1)
	settings.outline_size = 6
	settings.outline_color = Color(1, 1, 1, 0.9)
	label.label_settings = settings
	_hud.add_child(label)
	return label
