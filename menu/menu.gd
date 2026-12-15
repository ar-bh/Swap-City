extends Node3D

## Main menu: the dancing blob on white, and a short list of buttons.

const INK := Color(0.1, 0.1, 0.12, 1.0)
const FADED := Color(0.1, 0.1, 0.12, 0.3)
const BLUE := Color(0.25, 0.65, 1.0, 1.0)

var _game: Node
var _main: VBoxContainer
var _levels: VBoxContainer

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_game = get_node_or_null("/root/Game")
	_whiteout()
	var layer := CanvasLayer.new()
	add_child(layer)
	var title := Label.new()
	title.text = "swapcity"
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", INK)
	title.position = Vector2(76, 0)
	title.anchor_top = 0.5
	title.anchor_bottom = 0.5
	title.offset_top = -250
	layer.add_child(title)
	_main = _column(layer)
	_main.add_child(_button("play", _play))
	_main.add_child(_button("levels", _show_levels.bind(true)))
	# A browser tab can't be quit from inside the game.
	if not OS.has_feature("web"):
		_main.add_child(_button("quit", func() -> void: get_tree().quit()))
	_levels = _column(layer)
	_levels.visible = false
	var names: Array = _game.get("NAMES") if _game != null else []
	for i in names.size():
		var open: bool = _game.call("is_unlocked", i)
		var item := _button("%d  %s" % [i + 1, str(names[i]).to_lower()], _start.bind(i))
		item.disabled = not open
		_levels.add_child(item)
	_levels.add_child(_button("back", _show_levels.bind(false)))
	if _game != null and _game.get("open_levels") == true:
		_game.set("open_levels", false)
		_show_levels(true)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _levels.visible:
		_show_levels(false)

## The dance scene has its own floor and grey sky; the menu wants plain white.
func _whiteout() -> void:
	var dance := get_node_or_null("Dance")
	if dance == null:
		return
	var floor := dance.get_node_or_null("Floor") as Node3D
	if floor != null:
		floor.visible = false
	var world := dance.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world != null and world.environment != null:
		var env := world.environment.duplicate() as Environment
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color.WHITE
		env.fog_enabled = false
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		world.environment = env

func _play() -> void:
	var furthest := int(_game.get("unlocked")) - 1 if _game != null else 0
	_start(furthest)

func _start(index: int) -> void:
	if _game != null:
		_game.call("play", index)

func _show_levels(on: bool) -> void:
	_levels.visible = on
	_main.visible = not on

func _column(layer: CanvasLayer) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.offset_left = 72
	box.offset_top = -150
	box.offset_bottom = 150
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	layer.add_child(box)
	return box

func _button(label: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 30)
	for state in ["font_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, INK)
	button.add_theme_color_override("font_hover_color", BLUE)
	button.add_theme_color_override("font_hover_pressed_color", BLUE)
	button.add_theme_color_override("font_disabled_color", FADED)
	button.pressed.connect(func() -> void:
		_sfx("click")
		action.call())
	button.mouse_entered.connect(func() -> void:
		if not button.disabled:
			_sfx("tick"))
	return button

func _sfx(sound: String) -> void:
	if _game != null:
		_game.call("sfx", sound)
