class_name PaintCanvas
extends Control
## The paper. Paints into an off-screen viewport that keeps its content, so only
## new strokes are drawn each frame however full the picture gets.

signal changed

enum Tool { BRUSH, GLITTER, NEON, ERASER, STAMP }

const PAGE_SIZE := Vector2i(1440, 1000)
const PAPER := Color.WHITE
const MAX_UNDO := 15
## How far the neon light reaches, compared to the brush width.
const GLOW := 1.25

var tool := Tool.BRUSH
var color := Color.BLACK
var brush_width := 32.0
var stamp: Texture2D
var stamp_size := 220.0

## The finished picture. Updated after every stroke, so it can always be saved,
## also while Android is pausing the app.
var image: Image

var _undo: Array[Image] = []
var _strokes := {}  # touch index -> Stroke
var _pending: Array[Callable] = []
var _viewport: SubViewport
var _pen: Node2D
var _glow := _make_glow()
var _shown: ImageTexture  # must stay alive until the frame has been drawn


class Stroke:
	var last: Vector2
	var mid: Vector2
	## Points still waiting for their sparkles or white neon core. These go on a bit
	## behind the finger, or the next piece of the line would paint over them.
	var trail: Array[Vector2] = []
	var finished: Vector2
	var glow_gap := 0.0
	var is_tap := true

	func _init(at: Vector2) -> void:
		last = at
		mid = at
		finished = at


func _ready() -> void:
	_viewport = SubViewport.new()
	_viewport.size = PAGE_SIZE
	_viewport.disable_3d = true
	# Not CLEAR_MODE_NEVER: in Godot 4.7.2 a viewport that starts out with it stays black.
	_viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_pen = Node2D.new()
	_pen.draw.connect(_draw_pending)
	_viewport.add_child(_pen)
	new_page()


func new_page() -> void:
	load_page(null)


## Shows a saved picture, or an empty page when given null.
func load_page(picture: Image) -> void:
	_strokes.clear()
	_undo.clear()
	if picture == null:
		image = Image.create(PAGE_SIZE.x, PAGE_SIZE.y, false, Image.FORMAT_RGBA8)
		image.fill(PAPER)
	else:
		image = picture
	_show_image()
	changed.emit()


func can_undo() -> bool:
	return not _undo.is_empty()


func undo() -> void:
	if _undo.is_empty() or not _strokes.is_empty():
		return
	image = _undo.pop_back()
	_show_image()
	changed.emit()


func _draw() -> void:
	var page := _page_rect()
	draw_rect(page.grow(6), Color("d9cbb8"))
	draw_texture_rect(_viewport.get_texture(), page, false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	# Mouse input also arrives as touch (project setting), so only touch is handled.
	if event is InputEventScreenTouch:
		if event.pressed:
			_begin(event.index, _to_page(event.position))
		else:
			_end(event.index)
		accept_event()
	elif event is InputEventScreenDrag:
		_move(event.index, _to_page(event.position))
		accept_event()


func _begin(index: int, at: Vector2) -> void:
	if not Rect2(Vector2.ZERO, PAGE_SIZE).has_point(at):
		return
	var stroke := Stroke.new(at)
	_strokes[index] = stroke
	if tool == Tool.STAMP:
		if stamp:
			var rect := Rect2(at - Vector2.ONE * stamp_size / 2.0, Vector2.ONE * stamp_size)
			_paint(_pen.draw_texture_rect.bind(stamp, rect, false))
			Sounds.play("stamp")
	else:
		if tool == Tool.GLITTER:
			Sounds.play("sparkle")
		_start_line(stroke)


func _move(index: int, at: Vector2) -> void:
	if tool == Tool.STAMP or not _strokes.has(index):
		return
	var stroke: Stroke = _strokes[index]
	var last := stroke.last
	if at.distance_to(last) < 3.0:
		return
	Sounds.hold("scribble", 0.3 + at.distance_to(last) / 60.0)
	# Curve through the midpoints: quick scribbles come out round, not angular.
	var from := stroke.mid
	var to := (last + at) / 2.0
	var steps := clampi(int((from.distance_to(last) + last.distance_to(to)) / 8.0), 1, 40)
	var previous := from
	for i in range(1, steps + 1):
		var t := float(i) / steps
		var point := from.lerp(last, t).lerp(last.lerp(to, t), t)
		_continue_line(stroke, previous, point)
		previous = point
	stroke.last = at
	stroke.mid = to
	stroke.is_tap = false


func _end(index: int) -> void:
	if not _strokes.has(index):
		return
	var stroke: Stroke = _strokes[index]
	_strokes.erase(index)
	if tool != Tool.STAMP:
		_continue_line(stroke, stroke.mid, stroke.last)
		if stroke.is_tap:
			_fill_tap(stroke.last)
		_finish_trail(stroke, 0.0)
	if _strokes.is_empty():
		_capture()


func _capture() -> void:
	var page := image
	await RenderingServer.frame_post_draw
	# Skip if another stroke has started, or the page was swapped, while waiting.
	if not _strokes.is_empty() or image != page:
		return
	_undo.append(image)
	if _undo.size() > MAX_UNDO:
		_undo.pop_front()
	image = _viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	changed.emit()


func _start_line(stroke: Stroke) -> void:
	if tool == Tool.NEON:
		_glow_dab(stroke.last)
	else:
		_dot(stroke.last, brush_width, _ink())
	stroke.trail.append(stroke.last)


## A single tap makes a full glittery or glowing dot.
func _fill_tap(at: Vector2) -> void:
	if tool == Tool.NEON:
		for i in 5:
			_glow_dab(at)
	elif tool == Tool.GLITTER:
		_sprinkle(at, brush_width * 0.8)


func _continue_line(stroke: Stroke, from: Vector2, to: Vector2) -> void:
	if tool == Tool.NEON:
		# Evenly spaced soft dabs, so the glow doesn't depend on drawing speed.
		var spacing := maxf(brush_width * 0.16, 2.0)
		var length := from.distance_to(to)
		while stroke.glow_gap <= length:
			_glow_dab(from.move_toward(to, stroke.glow_gap))
			stroke.glow_gap += spacing
		stroke.glow_gap -= length
	else:
		_line(from, to, brush_width, _ink())
	if tool in [Tool.GLITTER, Tool.NEON]:
		stroke.trail.append(to)
		_finish_trail(stroke, brush_width * (2.0 if tool == Tool.GLITTER else GLOW))


## Adds sparkles or the neon core to points at least `distance` behind the finger.
func _finish_trail(stroke: Stroke, distance: float) -> void:
	while not stroke.trail.is_empty():
		var at := stroke.trail[0]
		if distance > 0.0 and at.distance_to(stroke.trail[-1]) < distance:
			return
		stroke.trail.pop_front()
		if tool == Tool.GLITTER:
			_sprinkle(at, maxf(at.distance_to(stroke.finished), 1.0 if distance > 0.0 else 2.0))
		elif tool == Tool.NEON:
			_line(stroke.finished, at, maxf(brush_width * 0.3, 4.0), _neon_color().lerp(Color.WHITE, 0.88))
		stroke.finished = at


func _sprinkle(at: Vector2, length: float) -> void:
	var amount := length * brush_width / 110.0
	var count := int(amount) + int(randf() < fmod(amount, 1.0))
	var tints: Array[Color] = [
		Color.WHITE, Color.WHITE, Color("fff3a8"), color.lightened(0.55), color.lightened(0.3), color.darkened(0.25),
	]
	for i in count:
		var spot := at + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * brush_width * 0.46
		if randf() < minf(3.5 / brush_width, 0.12):  # Few stars, also in thick lines.
			_paint(_draw_sparkle.bind(spot, randf_range(0.14, 0.26) * brush_width + 3.0))
		else:
			var size_px := randf_range(1.2, 2.2) + brush_width * 0.02
			_paint(_pen.draw_circle.bind(spot, size_px, tints.pick_random(), true, -1.0, true))


## A four-pointed star.
func _draw_sparkle(at: Vector2, reach: float) -> void:
	var points := PackedVector2Array()
	for i in 8:
		points.append(at + Vector2.from_angle(i * PI / 4.0) * (reach if i % 2 == 0 else reach * 0.24))
	_pen.draw_colored_polygon(points, Color.WHITE)


func _glow_dab(at: Vector2) -> void:
	var reach := brush_width * GLOW
	_paint(_pen.draw_texture_rect.bind(_glow, Rect2(at - Vector2.ONE * reach, Vector2.ONE * reach * 2.0),
			false, Color(_neon_color(), 0.34)))


func _neon_color() -> Color:
	if color.s < 0.15:
		return color
	return Color.from_hsv(color.h, minf(color.s * 1.4, 1.0), maxf(color.v, 0.95))


static func _make_glow() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	gradient.colors = PackedColorArray([
		Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


func _dot(at: Vector2, width: float, ink: Color) -> void:
	_paint(_pen.draw_circle.bind(at, width / 2.0, ink, true, -1.0, true))


func _line(from: Vector2, to: Vector2, width: float, ink: Color) -> void:
	if from.distance_squared_to(to) > 0.01:
		_paint(_pen.draw_line.bind(from, to, ink, width, true))
	_dot(to, width, ink)


func _ink() -> Color:
	return PAPER if tool == Tool.ERASER else color


func _show_image() -> void:
	_pending.clear()
	_shown = ImageTexture.create_from_image(image)
	_paint(_pen.draw_texture_rect.bind(_shown, Rect2(Vector2.ZERO, PAGE_SIZE), false))


func _paint(command: Callable) -> void:
	_pending.append(command)
	_pen.queue_redraw()
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _draw_pending() -> void:
	for command in _pending:
		command.call()
	_pending.clear()


func _page_rect() -> Rect2:
	var page := Vector2(PAGE_SIZE)
	var fit := minf(size.x / page.x, size.y / page.y)
	return Rect2((size - page * fit) / 2.0, page * fit)


func _to_page(at: Vector2) -> Vector2:
	var page := _page_rect()
	return (at - page.position) * Vector2(PAGE_SIZE) / page.size
