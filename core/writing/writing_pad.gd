class_name WritingPad
extends Control
## Paper with lines to write a letter or digit on, with a finger.
##   write(["a"], 30, true)          she's shown how, one stroke at a time, but can also write it her own way
##   write(["a", "A"], 30, false)    she writes it herself, any of these will do
##   ask("7", 30)                    she answers with a digit, which can be a wrong one
## In the second way she only gets help, for one stroke, when it has gone wrong a few times.
## In the third she gets none: that's up to the game.

signal mistake(count: int)
signal letter_done(letter: String)
## She answered with another digit than the right one.
signal wrong_digit(digit: String)

const Kind := LetterShapes.Kind

const PAPER := Color("fffdf8")
const BAND := Color("e3f3fd")
const LINE_COLOR := Color("8fb8de")
const ROAD := Color("ece6f8")
const ROAD_NOW := Color("fff1b8")
const ROAD_EDGE := Color("cfc3e8")
const ROAD_NOW_EDGE := Color("f0b429")
const START := Color("41b883")

## Free space above and below the letters.
const MARGIN := 9.0
const ROAD_WIDTH := 19.0
const INK_WIDTH := 10.0
## How far from the line her finger may be when she follows it, and how far ahead it may skip.
const REACH := 18.0
const AHEAD := 12
const HINT_AFTER := 1.6
const CARRY_FOR := 1.0
## When she has begun a letter and doesn't know how to go on.
const STUCK_AFTER := 10.0
## When she has stopped in the middle of a line, and doesn't go on.
const GIVE_UP_AFTER := 2.0
## How long to wait for more, when it's finished but can have another stroke, like the bar on a 7.
const SETTLE := 0.8
## The same when it's a finished I, but could also be an i that hasn't got its dot yet.
const SETTLE_MARK := 1.2
## The same when she has written another digit, but may be halfway through the right one.
const SETTLE_WRONG := 1.6

## How many mistakes there are to each time she gets help.
var help_after := 3
var ink_color := Color("ff5d8f")
## Counts the letters, to know which lines belong together.
var _count := 0
## Set between letters, so that nothing is written.
var busy := false
## Set by the game while it's getting the next letter ready: what she writes meanwhile belongs to that one.
var early := false
## Strokes that belong to the next letter, and when the last one was made.
var _carry: Array[PackedVector2Array] = []
var _carry_time := 0.0
var mistakes := 0

## The letters, or ways to write it, that are right.
var _ways: Array[String] = []
var _tries: Array[LetterTry] = []
var _reader: DigitReader
## Counts down to when it's taken as finished. Below zero when nothing is.
var _settle := -1.0
var _guided := false
var _helping := false
## How far along the current part she has come.
var _progress := 0
var _left := 0.0

var _finger := -1
var _last := Vector2.ZERO
var _idle := 0.0
var _time := 0.0
## The marker jumps when she starts in the wrong place.
var _jump := 0.0

var _roads: Node2D
var _ink: Node2D
var _guide: Node2D
var _hand: Sprite2D
## What she's writing right now.
var _line: Line2D
var _drawn := PackedVector2Array()
var _strokes: Array[PackedVector2Array] = []
## How it was when she put her finger down, and how much she has followed of the guide since then.
var _before: Array[LetterTry] = []
var _followed: Array[PackedVector2Array] = []
var _progress_before := 0
## Some of this letter is written beside the guide.
var _own_way := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roads = Node2D.new()
	add_child(_roads)
	_ink = Node2D.new()
	add_child(_ink)
	_guide = Node2D.new()
	_guide.draw.connect(_draw_guide)
	add_child(_guide)
	_hand = Sprite2D.new()
	_hand.texture = CookArt.texture("hand")
	# The tip of the finger is at the position.
	_hand.offset = Vector2(50, 160)
	_hand.scale = Vector2.ONE * 0.62
	_hand.z_index = 50
	_hand.hide()
	add_child(_hand)


func _ready() -> void:
	resized.connect(_on_resized)


## Pixels for each unit of LetterShapes.
func unit() -> float:
	return size.y / (LetterShapes.BOTTOM - LetterShapes.ABOVE + 2.0 * MARGIN)


## How wide the paper is, in the letters' units.
func paper_width() -> float:
	return size.x / unit()


func to_paper(at: Vector2) -> Vector2:
	return at * unit() + Vector2(0, (MARGIN - LetterShapes.ABOVE) * unit())


func from_paper(at: Vector2) -> Vector2:
	return at / unit() - Vector2(0, MARGIN - LetterShapes.ABOVE)


## A clean paper.
func clear() -> void:
	_tries.clear()
	_reader = null
	_settle = -1.0
	_strokes.clear()
	_helping = false
	_drop_line()
	for node in [_roads, _ink]:
		for child in node.get_children():
			node.remove_child(child)
			child.queue_free()
	_guide.queue_redraw()


## Starts a letter with its left edge here. What's on the paper stays.
func write(letters: Array[String], left: float, guided: bool) -> void:
	_reader = null
	_left = left
	_ways = letters
	_tries = _fresh()
	_begin(guided)


func _fresh() -> Array[LetterTry]:
	var tries: Array[LetterTry] = []
	for letter in _ways:
		tries.append(LetterTry.new(letter, Vector2(_left, 0)))
	return tries


## Lets her answer with a digit, on her own. The left edge is where it would be if she's neat.
func ask(digit: String, left: float) -> void:
	_tries.clear()
	_reader = DigitReader.new(digit, Vector2(left, 0))
	_left = left
	_begin(false)


func _begin(guided: bool) -> void:
	_guided = guided
	_helping = false
	_strokes.clear()
	_drop_line()
	var held := _drawn if _finger != -1 and early else PackedVector2Array()
	early = false
	mistakes = 0
	_own_way = false
	_count += 1
	busy = false
	_settle = -1.0
	_idle = 0.0
	_progress = 0
	LetterTry.paper = Rect2(from_paper(Vector2.ZERO), size / unit())
	_show_roads()
	# She was quicker than the game.
	var strokes_before := _carry.duplicate() if _time - _carry_time < CARRY_FOR else []
	_carry.clear()
	for stroke: PackedVector2Array in strokes_before:
		_start_line(stroke)
		_release()
	if not held.is_empty() and not busy:
		_start_line(held)


## Shows how the next stroke is made.
func help() -> void:
	if _guided or _helping or _tries.is_empty() or busy:
		return
	# If she's writing the other of the two letters, help with that one.
	_tries = [_tries[0]]
	_helping = true
	_progress = 0
	_idle = HINT_AFTER - 0.4
	_drop_line()
	_show_roads()


## How long since she last touched the paper.
func idle() -> float:
	return _idle


func is_helping() -> bool:
	return _guided or _helping


## The strokes she has written, for showing them somewhere else.
func strokes() -> Array[PackedVector2Array]:
	return _strokes.duplicate()


## The part to follow right now, where it is on the paper. Empty when she writes on her own.
func path() -> PackedVector2Array:
	if not is_helping() or _tries.is_empty() or _tries[0].is_done():
		return PackedVector2Array()
	return _tries[0].place(_tries[0].left[0].points)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var touch := event as InputEventScreenTouch
	var drag := event as InputEventScreenDrag
	if touch and touch.pressed:
		if _finger == -1 and (not busy or early) and get_global_rect().has_point(touch.position):
			_finger = touch.index
			_press(from_paper(touch.position - global_position))
	elif touch and touch.index == _finger:
		_finger = -1
		_release()
	elif drag and drag.index == _finger:
		_move(from_paper(drag.position - global_position))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and _finger != -1:
		_finger = -1
		_drop_line()


func _press(at: Vector2) -> void:
	_idle = 0.0
	_last = at
	if _tries.is_empty() and _reader == null and not early:
		return
	_start_line(PackedVector2Array([at]))
	if not busy and not path().is_empty():
		_follow(at)


func _start_line(points: PackedVector2Array) -> void:
	_drawn = points
	_before.clear()
	_followed.clear()
	_progress_before = _progress
	_line = _new_line(_drawn, ink_color, INK_WIDTH)
	_line.width = INK_WIDTH * unit()
	_ink.add_child(_line)
	if not _tries.is_empty():
		for attempt in _tries:
			_before.append(attempt.copy())


func _move(at: Vector2) -> void:
	_idle = 0.0
	if _line:
		if _drawn[-1].distance_to(at) > 1.2:
			_drawn.append(at)
			_line.add_point(to_paper(at))
			Sounds.hold("scribble", 0.5)
	if not busy and not path().is_empty():
		# In small steps, or a quick finger would jump past the bends.
		var steps := ceili(_last.distance_to(at) / 5.0)
		var from := _last
		for i in steps:
			_follow(from.lerp(at, (i + 1.0) / steps))
	_last = at


func _release() -> void:
	_idle = 0.0
	if _line and busy and early:
		_keep_for_next()
	if _line and not busy:
		if _reader:
			_read()
		else:
			_judge()


## This one belongs to the next letter.
func _keep_for_next() -> void:
	_carry.append(_drawn)
	_carry_time = _time
	_line = null


func _process(delta: float) -> void:
	_time += delta
	_jump = move_toward(_jump, 0.0, delta * 2.0)
	if _finger == -1 and not busy:
		_idle += delta
		if _settle >= 0.0:
			_settle -= delta
			if _settle < 0.0:
				_finish()
		elif _idle > GIVE_UP_AFTER and _stopped_short():
			_start_over()
	var line := path() if not busy else PackedVector2Array()
	_hand.visible = _finger == -1 and not line.is_empty() and _idle > HINT_AFTER
	if line.is_empty():
		if _idle > STUCK_AFTER and not busy:
			if _reader and _reader.begun:
				_start_over()
			elif not _tries.is_empty() and _tries[0].begun:
				help()
		return
	_guide.queue_redraw()
	if not _hand.visible:
		return
	var seconds := clampf((line.size() - _progress) * 0.022, 0.8, 2.6)
	var time := fposmod(_idle - HINT_AFTER, seconds + 0.7) / seconds
	if line.size() == 1:
		_hand.position = to_paper(line[0]) + Vector2(40, 50) * absf(sin(time * PI))
		_hand.modulate.a = 1.0
	else:
		var at := lerpf(_progress, line.size() - 1, clampf(time, 0.0, 1.0))
		_hand.position = to_paper(line[int(at)].lerp(line[mini(int(at) + 1, line.size() - 1)], fposmod(at, 1.0)))
		_hand.modulate.a = clampf(minf(time * 6.0, (1.0 + 0.6 / seconds - time) * 6.0), 0.0, 1.0)


# --- Following the letter ---

func _follow(at: Vector2) -> void:
	var line := path()
	if line.is_empty() or busy:
		return
	# A line begins where it begins, also when the last one ended close to the middle of it.
	if _progress == 0 and line[0].distance_to(at) > REACH:
		return
	var nearest := -1
	var distance := REACH
	for i in range(_progress, mini(_progress + AHEAD, line.size())):
		if line[i].distance_to(at) < distance:
			distance = line[i].distance_to(at)
			nearest = i
	if nearest == -1:
		return
	_progress = maxi(_progress, nearest)
	if _progress >= line.size() - 3:
		_finish_part(line)


func _finish_part(line: PackedVector2Array) -> void:
	_followed.append(line)
	_tries = [_tries[0]]
	_tries[0].take_first()
	_progress = 0
	_progress_before = 0
	_idle = 0.5
	if _tries[0].is_done():
		# There's nothing more to follow, so this doesn't have to wait for her to let go.
		_keep_followed()
	else:
		_show_roads()


## What she did along the guide counts. Her own line stays, unless it went off somewhere on the way.
func _keep_followed() -> void:
	var line := path()
	var along := _is_along(_drawn)
	var half := _progress > _progress_before and not line.is_empty()
	if half:
		_followed.append(line.slice(0, _progress + 1))
		_tries = [_tries[0]]
		_tries[0].take_half(_followed[-1])
	if along:
		_strokes.append(_drawn)
		_line = null
	else:
		_drop_line()
		for piece in _followed:
			_ink.add_child(_new_line(piece, ink_color, INK_WIDTH))
			_strokes.append(piece)
	if half:
		return
	_helping = false
	_after_stroke()


# --- Freehand ---

func _judge() -> void:
	var stroke := _drawn
	var box := LetterTry._bounds(stroke)
	var large := maxf(box.size.x, box.size.y)
	var has_followed := not _followed.is_empty() or _progress > _progress_before
	# She may write it her own way, also when there's a guide.
	var fits := _that_fit(_before, stroke)
	if has_followed and _is_along(stroke):
		# But if she followed it, that says best where she is. The guide must not move then,
		# unless it was only put there after what she wrote her own way before.
		var followed_left := _tries[0].still_missing() - _progress
		var better := not fits.is_empty() and _own_way and fits[0].still_missing() < followed_left - 5
		if not better and (fits.is_empty() or not fits[0].is_done()):
			_keep_followed()
			return
	if fits.is_empty() and _settle >= 0.0 and large >= 8.0:
		# This one was finished already, so she's on to the next.
		_ink.remove_child(_line)
		_line.queue_free()
		_keep_for_next()
		_finish()
		return
	if fits.is_empty() and large > 30.0:
		# Or she began again from the start, on top of it.
		fits = _that_fit(_fresh(), stroke).filter(func(attempt: LetterTry) -> bool: return attempt.is_done())
		if not fits.is_empty():
			_strokes.clear()
			_fade_letter()
	if not fits.is_empty():
		_tries = fits
		_own_way = true
		_strokes.append(stroke)
		if large < LetterTry.DOT:
			_line.width *= 1.5
		_line = null
		_progress = 0
		_helping = false
		_after_stroke()
	elif has_followed:
		_keep_followed()
	elif large < 8.0:
		# Just a touch.
		_drop_line()
	elif is_helping():
		# Here's where it starts.
		_jump = 1.0
		Sounds.play("undo")
		_fade(_line)
		_line = null
	elif not _before.is_empty() and _before[0].stopped_short():
		# Neither of them can be read.
		_start_over()
	else:
		_reject()


## Whether she followed the guide all the way, and didn't just happen to pass it.
func _is_along(stroke: PackedVector2Array) -> bool:
	var road := PackedVector2Array()
	for piece in _followed:
		road.append_array(piece)
	if _progress > _progress_before:
		road.append_array(path().slice(_progress_before, _progress + 1))
	var share := LetterShapes.length_of(stroke) / maxf(LetterShapes.length_of(road), 1.0)
	if share < 0.6 or share > 1.6:
		return false
	return Array(stroke).all(func(at: Vector2) -> bool:
		return Array(road).any(func(on_road: Vector2) -> bool: return at.distance_squared_to(on_road) < REACH * REACH))


## Those that this stroke belongs to, with the stroke added. The best one comes first.
func _that_fit(tries: Array[LetterTry], stroke: PackedVector2Array) -> Array[LetterTry]:
	var fits: Array[LetterTry] = []
	var ranks: Dictionary[LetterTry, float] = {}
	for attempt in tries:
		var result := attempt.judge(stroke)
		if result["cost"] <= 1.0:
			attempt.take(result)
			fits.append(attempt)
			# The way she's shown, unless another is clearly what she means.
			ranks[attempt] = result["cost"] + (0.0 if attempt == tries[0] else 0.25) - (1.0 if attempt.is_done() else 0.0)
	fits.sort_custom(func(a: LetterTry, b: LetterTry) -> bool: return ranks[a] < ranks[b])
	return fits


func _read() -> void:
	var box := LetterTry._bounds(_drawn)
	match _reader.add(_drawn):
		DigitReader.Read.NOTHING:
			if maxf(box.size.x, box.size.y) < 8.0:
				_drop_line()
			elif _settle >= 0.0:
				_ink.remove_child(_line)
				_line.queue_free()
				_keep_for_next()
				_finish()
			else:
				_start_over()
			return
		DigitReader.Read.DIGIT:
			_settle = 0.0
			if _reader.may_go_on():
				_settle = SETTLE if _reader.digit() == _reader.wanted else SETTLE_WRONG
		DigitReader.Read.MORE:
			_settle = -1.0
	_strokes.append(_drawn)
	_line = null
	if _settle == 0.0:
		_finish()


func _stopped_short() -> bool:
	if _reader:
		return _reader.stopped_short()
	# When she follows the guide it shows what's left, and she can take her time.
	return not _tries.is_empty() and (_own_way or not is_helping()) and _tries[0].stopped_short()


func _fade_letter() -> void:
	for child: Line2D in _ink.get_children():
		if child != _line and child.get_meta("letter", 0) == _count:
			_fade(child)


## Something that can't be read, or was left half done: all of it goes away, and she can write it again.
func _start_over() -> void:
	_fade_letter()
	if _reader:
		_reader = DigitReader.new(_reader.wanted, Vector2(_left, 0))
	else:
		_tries = _fresh()
		_own_way = false
		_progress = 0
		_show_roads()
	_strokes.clear()
	_settle = -1.0
	_idle = 0.0
	_reject()


func _reject() -> void:
	mistakes += 1
	Sounds.play("undo")
	if _line:
		_fade(_line)
		_line = null
	mistake.emit(mistakes)
	if _reader == null and mistakes % help_after == 0:
		# An A that only needs its bar stays, and she's shown the bar. Otherwise it's from the beginning,
		# in the middle of the paper: what's there already may be what went wrong.
		if _tries.is_empty() or not _tries[0].is_mostly_done():
			_fade_letter()
			_strokes.clear()
			_tries = _fresh()
			_own_way = false
		help()


func _fade(wrong: Line2D) -> void:
	wrong.set_meta("letter", -1)
	wrong.default_color = Color("b9b3c9")
	var away := wrong.create_tween()
	for x in [14.0, -14.0, 9.0, 0.0]:
		away.tween_property(wrong, "position:x", x, 0.06)
	away.tween_property(wrong, "modulate:a", 0.0, 0.35)
	away.tween_callback(wrong.queue_free)


func _after_stroke() -> void:
	_settle = -1.0
	var finished := _finished()
	if finished:
		if _tries.any(func(attempt: LetterTry) -> bool: return attempt.misses_mark()):
			_settle = SETTLE_MARK
		elif finished.may_go_on() or _tries.any(func(attempt: LetterTry) -> bool:
				return not attempt.is_done() and attempt.letter[0] == finished.letter[0]):
			_settle = SETTLE
		else:
			_finish()
			return
	_show_roads()


func _finished() -> LetterTry:
	for attempt in _tries:
		if attempt.is_done():
			return attempt
	return null


func _finish() -> void:
	var letter := _reader.digit() if _reader else _finished().letter[0]
	var right := _reader == null or letter == _reader.wanted
	busy = true
	_finger = -1
	_settle = -1.0
	_tries.clear()
	_reader = null
	_show_roads()
	if right:
		Sounds.play("right")
		letter_done.emit(letter)
	else:
		_carry.clear()
		Sounds.play("undo")
		wrong_digit.emit(letter)


# --- What it looks like ---

func _on_resized() -> void:
	queue_redraw()
	_show_roads()


func _on_paper(line: PackedVector2Array) -> PackedVector2Array:
	return Transform2D(0.0, Vector2.ONE * unit(), 0.0, to_paper(Vector2.ZERO)) * line


func _new_line(points: PackedVector2Array, color: Color, width: float) -> Line2D:
	var line := Line2D.new()
	line.points = _on_paper(points)
	if points.size() == 1:
		# A dot: a line that's hardly there still gets its round ends.
		line.add_point(line.points[0] + Vector2(0.5, 0))
		width *= 1.5 if width < ROAD_WIDTH else 1.0
	line.width = width * unit()
	line.default_color = color
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.antialiased = true
	line.set_meta("letter", _count)
	return line


func _drop_line() -> void:
	if _line:
		_ink.remove_child(_line)
		_line.queue_free()
	_line = null


## The letter as a road to follow. The stroke to make now is yellow.
func _show_roads() -> void:
	for child in _roads.get_children():
		_roads.remove_child(child)
		child.queue_free()
	_guide.queue_redraw()
	if _tries.is_empty() or not is_helping() or _tries[0].is_done():
		return
	var letter := _tries[0]
	var now := letter.left[0].stroke
	var parts: Array[LetterShapes.Part] = []
	if _guided:
		parts = LetterShapes.parts(letter.letter)
	else:
		parts.append(letter.left[0])
	# The yellow ones on top, and the edges below everything.
	for pass_now in [false, true]:
		for edge in [true, false]:
			for part in parts:
				if (part.stroke == now) == pass_now:
					var color := (ROAD_NOW_EDGE if edge else ROAD_NOW) if pass_now else (ROAD_EDGE if edge else ROAD)
					_roads.add_child(_new_line(letter.place(part.points), color, ROAD_WIDTH + (2.4 if edge else 0.0)))


func _draw() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = PAPER
	box.set_corner_radius_all(40)
	box.border_color = Color("d9cdb6")
	box.set_border_width_all(5)
	box.border_width_bottom = 14
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	var side := 40.0
	var top := to_paper(Vector2(0, LetterShapes.TOP)).y
	var middle := to_paper(Vector2(0, LetterShapes.MIDDLE)).y
	var line := to_paper(Vector2(0, LetterShapes.LINE)).y
	draw_rect(Rect2(side, middle, size.x - 2.0 * side, line - middle), BAND)
	draw_line(Vector2(side, top), Vector2(size.x - side, top), Color(LINE_COLOR, 0.45), 4.0)
	draw_line(Vector2(side, line), Vector2(size.x - side, line), LINE_COLOR, 8.0)


func _draw_guide() -> void:
	var line := path()
	if line.is_empty() or busy:
		return
	var by := unit()
	# Arrows show which way it goes.
	var i := _progress + 11
	while i < line.size() - 2:
		var at := to_paper(line[i])
		var way := (line[i + 1] - line[i - 2]).normalized() * 4.2 * by
		_guide.draw_polyline([at - way.rotated(0.75), at, at - way.rotated(-0.75)], ROAD_NOW_EDGE.darkened(0.12), 1.7 * by, true)
		i += 9
	# Here she starts.
	var start := to_paper(line[_progress])
	var grow := 1.0 + 0.08 * sin(_time * 5.0) + 0.5 * _jump * absf(sin(_jump * 9.0))
	if _finger != -1:
		return
	_guide.draw_circle(start, 7.6 * by * grow, Color.WHITE, true, -1.0, true)
	_guide.draw_circle(start, 6.6 * by * grow, START, true, -1.0, true)
	CookArt.text(_guide, str(_tries[0].left[0].stroke + 1), start, int(9.5 * by), Color.WHITE)
