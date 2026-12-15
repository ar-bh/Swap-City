extends Node

## Autoload "Game": level order, unlock progress, the in-level HUD and level transitions.
## Keys in a level: R restart, Tab back to the menu.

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

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_progress()
	_build_hud()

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

func to_menu() -> void:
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
	match key.physical_keycode:
		KEY_R:
			restart()
		KEY_TAB:
			to_menu()

func _reset_time() -> void:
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
