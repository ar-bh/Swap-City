extends Control

## Shots left, drawn as a row of rounds at the bottom of the screen. A round pops
## when it's spent, and the empty casings pulse red once you're out.

const ROUND := Vector2(12.0, 30.0)
const GAP := 7.0
const MARGIN := 26.0
const LOADED := Color(0.25, 0.65, 1.0, 1.0)
const TIP := Color(0.78, 0.92, 1.0, 1.0)
const RIM := Color(0.1, 0.32, 0.6, 1.0)
const SPENT := Color(1.0, 1.0, 1.0, 0.45)
const EMPTY := Color(1.0, 0.25, 0.2, 0.9)

var _total := 0
var _left := 0
var _pop: Array[float] = []
var _out_time := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func reset() -> void:
	_total = 0
	_left = 0
	_pop.clear()
	_out_time = 0.0
	queue_redraw()

func show_count(total: int, left: int) -> void:
	if total != _total:
		_total = total
		_left = left
		_pop.resize(total)
		_pop.fill(0.0)
		var width := total * ROUND.x + maxi(total - 1, 0) * GAP + 16.0
		var height := ROUND.y + 16.0
		anchor_left = 0.5
		anchor_right = 0.5
		anchor_top = 1.0
		anchor_bottom = 1.0
		offset_left = -width * 0.5
		offset_right = width * 0.5
		offset_top = -height - MARGIN
		offset_bottom = -MARGIN
	if left < _left:
		for i in range(left, _left):
			_pop[i] = 1.0
	_left = left
	queue_redraw()

func _process(delta: float) -> void:
	var moving := false
	for i in _pop.size():
		if _pop[i] > 0.0:
			_pop[i] = maxf(0.0, _pop[i] - delta * 3.0)
			moving = true
	if _total > 0 and _left == 0:
		_out_time += delta
		moving = true
	else:
		_out_time = 0.0
	if moving:
		queue_redraw()

func _draw() -> void:
	if _total <= 0:
		return
	# A soft dark backing so the rounds read on the white walls and dark floors alike.
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.05, 0.05, 0.07, 0.35)
	back.set_corner_radius_all(10)
	draw_style_box(back, Rect2(Vector2.ZERO, size))
	for i in _total:
		var slot := Rect2(Vector2(8.0 + i * (ROUND.x + GAP), 8.0), ROUND)
		if i < _left:
			_draw_loaded(slot)
		else:
			var outline := SPENT
			if _left == 0:
				outline = SPENT.lerp(EMPTY, 0.5 + 0.5 * sin(_out_time * 6.0))
			var ring := _shape(slot.grow(-1.0))
			ring.append(ring[0])
			draw_polyline(ring, outline, 2.0, true)
			var pop := _pop[i]
			if pop > 0.0:
				var grow := slot.size * (0.6 * (1.0 - pop))
				var burst := Rect2(slot.position - grow * 0.5 - Vector2(0.0, 14.0 * (1.0 - pop)), slot.size + grow)
				draw_colored_polygon(_shape(burst), Color(LOADED, pop))

func _draw_loaded(r: Rect2) -> void:
	draw_colored_polygon(_shape(r), LOADED)
	var tip := Rect2(r.position, Vector2(r.size.x, r.size.y * 0.4))
	draw_colored_polygon(_shape(tip, true), TIP)
	draw_rect(Rect2(r.position.x, r.end.y - 4.0, r.size.x, 4.0), RIM)

## Outline of a round: straight casing with a rounded nose. With `nose_only` the shape
## is just the rounded part, used to tint the tip.
func _shape(r: Rect2, nose_only: bool = false) -> PackedVector2Array:
	var points := PackedVector2Array()
	var half := r.size.x * 0.5
	var shoulder := r.position.y + (r.size.y if nose_only else r.size.y * 0.4)
	var nose := r.size.y * 0.4 if not nose_only else r.size.y
	if not nose_only:
		points.append(Vector2(r.position.x, r.end.y))
		points.append(Vector2(r.end.x, r.end.y))
	else:
		points.append(Vector2(r.position.x, shoulder))
		points.append(Vector2(r.end.x, shoulder))
	for s in 9:
		var a := PI * float(s) / 8.0
		points.append(Vector2(r.position.x + half + cos(a) * half, shoulder - sin(a) * nose))
	return points
