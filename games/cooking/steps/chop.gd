extends CookStep
## Tap or swipe the vegetable to cut it into pieces. Options: items (from the pantry).

const CUTS := 5
const BOARD := Rect2(360, 290, 1200, 640)
const MIDDLE := Vector2(960, 610)

var _left: Array = []
var _art: Texture2D
var _size := Vector2.ZERO
## Where it's cut, 0..1 along the vegetable.
var _cuts: Array[float] = []
var _apart := 0.0:
	set(value):
		_apart = value
		queue_redraw()
var _slide := 0.0:
	set(value):
		_slide = value
		queue_redraw()
var _knife: Sprite2D
var _ready_to_cut := false


func start() -> void:
	_left = options["items"].duplicate()
	_knife = add_picture("knife", Vector2(1690, 640), 480)
	_next()


func table_top() -> float:
	return FROM_ABOVE


func press(at: Vector2) -> void:
	if not _ready_to_cut or not BOARD.grow(40).has_point(at):
		return
	var where := clampf((at.x - MIDDLE.x) / _size.x + 0.5, 0.0, 1.0)
	where = _useful_cut(where)
	_cuts.append(where)
	Sounds.play("chop")
	_cuts.sort()
	var x := MIDDLE.x + (where - 0.5) * _size.x
	_knife.rotation = 0.0
	_knife.position = Vector2(x, MIDDLE.y - 60)
	var chop := create_tween()
	chop.tween_property(_knife, "position:y", MIDDLE.y + 60, 0.08)
	chop.tween_property(_knife, "position", Vector2(x + 40, MIDDLE.y + 150), 0.15)
	splash(Vector2(x, MIDDLE.y), Color("fff3c4"), 5, 240)
	var spread := create_tween()
	_apart = maxf(_apart - 0.3, 0.0)
	spread.tween_property(self, "_apart", 1.0, 0.15)
	if _cuts.size() == CUTS:
		_ready_to_cut = false
		var done := create_tween()
		done.tween_property(self, "_apart", 2.6, 0.35).set_delay(0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		done.parallel().tween_property(_knife, "position", Vector2(1690, 640), 0.4).set_delay(0.25)
		done.tween_interval(0.5)
		done.tween_property(self, "_slide", 1.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		done.tween_callback(finish if _left.is_empty() else _next)


func hint() -> PackedVector2Array:
	if not _ready_to_cut:
		return []
	var x := MIDDLE.x + (_useful_cut(0.18) - 0.5) * _size.x
	return [Vector2(x, MIDDLE.y - 150), Vector2(x, MIDDLE.y + 150)]


func _next() -> void:
	var thing: Dictionary = CookRecipes.PANTRY[_left.pop_front()]
	_art = CookArt.texture(thing["art"])
	var height := 330.0 if _art.get_width() > _art.get_height() * 1.3 else 480.0
	_size = _art.get_size() * height / _art.get_height()
	_cuts.clear()
	_apart = 0.0
	_slide = -1.0
	say(thing["word"], Vector2(960, 225))
	var tween := create_tween()
	tween.tween_property(self, "_slide", 0.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: _ready_to_cut = true)


## A cut right beside an old one makes no piece: use the middle of the largest piece instead.
func _useful_cut(where: float) -> float:
	var edges: Array[float] = [0.0]
	edges.append_array(_cuts)
	edges.append(1.0)
	var best := 0
	var too_close := false
	for i in edges.size():
		too_close = too_close or absf(edges[i] - where) < 0.09
		if i > 0 and (best == 0 or edges[i] - edges[i - 1] > edges[best] - edges[best - 1]):
			best = i
	return (edges[best] + edges[best - 1]) / 2.0 if too_close else where


func _draw() -> void:
	CookArt.box(self, Rect2(BOARD.position + Vector2(0, 16), BOARD.size), Color(0, 0, 0, 0.15), 60)
	CookArt.box(self, Rect2(BOARD.position, BOARD.size + Vector2(0, 26)), Color("d69a55"), 70, 8)
	CookArt.box(self, BOARD, Color("f8d29a"), 70, 8)
	for i in 4:
		var y := BOARD.position.y + 110 + i * 140
		draw_line(Vector2(BOARD.position.x + 60, y), Vector2(BOARD.end.x - 60, y + 14), Color("edbd7b"), 8.0, true)
	if _art == null:
		return
	var edges: Array[float] = [0.0]
	edges.append_array(_cuts)
	edges.append(1.0)
	var pixels := _art.get_size()
	var middle := MIDDLE + Vector2(_slide * 1700.0, 0)
	for i in edges.size() - 1:
		var from := edges[i]
		var width := edges[i + 1] - from
		var center := (from + width / 2.0 - 0.5) * _size.x + (i - _cuts.size() / 2.0) * 20.0 * _apart
		var tumble := maxf(_apart - 1.0, 0.0)
		draw_set_transform(middle + Vector2(center, (18.0 if i % 2 else -18.0) * tumble), (0.12 if i % 2 else -0.1) * tumble)
		draw_texture_rect_region(_art, Rect2(-width * _size.x / 2.0, -_size.y / 2.0, width * _size.x, _size.y),
				Rect2(from * pixels.x, 0, width * pixels.x, pixels.y))
	draw_set_transform(Vector2.ZERO)
