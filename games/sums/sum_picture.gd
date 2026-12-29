class_name SumPicture
extends Control
## The sum as things to count. What's added is there in its own colour, what's taken away
## is crossed out, and what's missing in the sum is only a shadow.
## Large numbers are sticks of ten and single cubes. Times and divided are plates with fruit.

const FRUIT: Array[String] = ["strawberry", "blueberry", "cherry"]
const CUBES: Array[Color] = [Color("ff8fab"), Color("7cc6f5"), Color("ffd45e")]
const CROSS := Color("e5484d")
const PLATE := Color("e3f3fd")

enum Kind { FRUIT, STICK, CUBE, PLATE }


class Thing:
	var kind := Kind.FRUIT
	var place := Rect2()
	var look := 0
	## Which number in the sum it belongs to, and which one takes it away.
	var from := 0
	var taken := -1
	var shadow := false
	var worth := 1
	## What has been counted so far, written on it.
	var label := 0


var things: Array[Thing] = []
## The ones that make up the answer.
var targets: Array[Thing] = []
var _sum: Sum
var _counting: Tween
var _newest: Thing
var _grow := 0.0:
	set(value):
		_grow = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_place)


func show_sum(sum: Sum) -> void:
	_sum = sum
	stop()
	things.clear()
	targets.clear()
	if sum.signs[0] in ["·", "/"]:
		_add_plates()
	else:
		_add_numbers()
	_place()


func is_counting() -> bool:
	return _counting != null and _counting.is_running()


func stop() -> void:
	if _counting:
		_counting.kill()
	_newest = null
	for thing in things:
		thing.label = 0
	queue_redraw()


## Counts what makes up the answer, one at a time.
func count() -> void:
	stop()
	if targets.is_empty():
		return
	var step := clampf(5.0 / targets.size(), 0.28, 0.6)
	_counting = create_tween()
	_counting.tween_interval(0.3)
	var total := 0
	for i in targets.size():
		total += targets[i].worth
		_counting.tween_callback(_label.bind(targets[i], total, 0.9 + 0.5 * i / targets.size()))
		_counting.tween_property(self, "_grow", 0.0, step).from(1.0)


func _label(thing: Thing, number: int, pitch: float) -> void:
	thing.label = number
	_newest = thing
	Sounds.play("pop", pitch)


func _is_large() -> bool:
	return maxi(_sum.numbers[0], _sum.result) > 20


func _add_numbers() -> void:
	var sticks: Array[Thing] = []
	var ones: Array[Thing] = []
	for i in _sum.numbers.size():
		var number := _sum.numbers[i]
		var tens := number / 10 if _is_large() else 0
		var rest := number - tens * 10
		if i > 0 and _sum.signs[i - 1] == "-":
			_take(sticks, tens, i)
			_take(ones, rest, i)
			continue
		# Break a stick of ten if there aren't enough single ones to take away.
		if _is_large() and _sum.signs[0] == "-" and rest < _sum.numbers[1] % 10:
			tens -= 1
			rest += 10
		for k in tens:
			sticks.append(_new(Kind.STICK, i, 10))
		for k in rest:
			ones.append(_new(Kind.CUBE if _is_large() else Kind.FRUIT, i, 1))
	things.append_array(sticks)
	things.append_array(ones)
	for thing in things:
		if _sum.gap == _sum.numbers.size():
			if thing.taken == -1:
				targets.append(thing)
		elif thing.from == _sum.gap or thing.taken == _sum.gap:
			targets.append(thing)


func _new(kind: Kind, from: int, worth: int) -> Thing:
	var thing := Thing.new()
	thing.kind = kind
	thing.from = from
	thing.look = from
	thing.worth = worth
	thing.shadow = _sum.gap == from
	return thing


## The last ones that are still there.
func _take(from: Array[Thing], count_of: int, by: int) -> void:
	for i in range(from.size() - 1, -1, -1):
		if count_of > 0 and from[i].taken == -1:
			from[i].taken = by
			count_of -= 1


## 3 · 4 is three plates with four on each. So is 12 / 3.
func _add_plates() -> void:
	var times := _sum.signs[0] == "·"
	var plates := _sum.numbers[0] if times else _sum.numbers[1]
	var each := _sum.numbers[1] if times else _sum.result
	var plates_missing := _sum.gap == (0 if times else 1)
	var each_missing := _sum.gap == (1 if times else 2)
	for i in plates:
		var plate := _new(Kind.PLATE, i, 1)
		plate.shadow = false
		things.append(plate)
		if plates_missing:
			targets.append(plate)
		for k in each:
			var thing := _new(Kind.FRUIT, i, 1)
			thing.look = 0
			thing.shadow = false
			things.append(thing)
			if not plates_missing and (i == 0 or not each_missing):
				targets.append(thing)


func _place() -> void:
	if _sum == null or size.x < 1.0:
		return
	if things.any(func(thing: Thing) -> bool: return thing.kind == Kind.PLATE):
		_place_plates()
	elif _is_large():
		_place_sticks()
	else:
		_place_fruit()
	queue_redraw()


## Two rows of five, or of ten: easier to see how many there are.
func _place_fruit() -> void:
	var across := 5 if things.size() <= 10 else 10
	var cell := minf(size.x / (across + 0.3), size.y / 2.0)
	var down := ceili(things.size() / float(across))
	var left := (size.x - cell * (across + (0.3 if across == 10 else 0.0))) / 2.0
	for i in things.size():
		var x := i % across
		var at := Vector2(left + (x + (0.3 if x >= 5 else 0.0)) * cell, (size.y - down * cell) / 2.0 + i / across * cell)
		things[i].place = Rect2(at, Vector2.ONE * cell).grow(-cell * 0.05)


func _place_sticks() -> void:
	var sticks := things.filter(func(thing: Thing) -> bool: return thing.kind == Kind.STICK)
	var ones := things.filter(func(thing: Thing) -> bool: return thing.kind == Kind.CUBE)
	var columns := ceili(ones.size() / 5.0)
	# In cubes: a stick is ten high, and there's some air between.
	var wide := sticks.size() * 1.7 + (0.8 if sticks and ones else 0.0) + columns * 2.0
	var cube := minf(size.y / 10.2, size.x / wide)
	var at := Vector2((size.x - wide * cube) / 2.0, (size.y - 10.0 * cube) / 2.0)
	for stick: Thing in sticks:
		stick.place = Rect2(at + Vector2(0.15 * cube, 0), Vector2(1.4, 10.0) * cube)
		at.x += 1.7 * cube
	if sticks:
		at.x += 0.8 * cube
	for i in ones.size():
		# From below, like things piled up.
		var spot := Vector2(i / 5, 4 - i % 5) * 2.0 * cube
		(ones[i] as Thing).place = Rect2(at + spot + Vector2.ONE * 0.2 * cube, Vector2.ONE * 1.6 * cube)


func _place_plates() -> void:
	var plates := things.filter(func(thing: Thing) -> bool: return thing.kind == Kind.PLATE)
	var each := things.size() / plates.size() - 1
	var cell := minf(size.y / (maxf(each, 3) + 0.4), size.x / (plates.size() * 1.5))
	cell = minf(cell, 150.0)
	var step := minf(size.x / plates.size(), cell * 1.9)
	for i in plates.size():
		var middle := size.x / 2.0 + (i - (plates.size() - 1) / 2.0) * step
		var plate: Thing = plates[i]
		var high := (each + 0.3) * cell
		plate.place = Rect2(middle - cell * 0.66, (size.y - high) / 2.0, cell * 1.32, high)
		var first := things.find(plate) + 1
		for k in each:
			var at := Vector2(middle - cell / 2.0, plate.place.position.y + (k + 0.15) * cell)
			things[first + k].place = Rect2(at, Vector2.ONE * cell).grow(-cell * 0.05)


func _draw() -> void:
	for thing in things:
		_draw_thing(thing)
	for thing in things:
		if thing.label:
			var high := clampf(minf(thing.place.size.x, thing.place.size.y) * 0.42, 30.0, 60.0)
			if thing == _newest:
				high *= 1.15 + 0.5 * _grow
			_draw_label(thing.place.get_center(), str(thing.label), high)


func _draw_thing(thing: Thing) -> void:
	var place := thing.place
	if thing == _newest:
		place = place.grow(place.size.x * 0.1 * _grow)
	var faint := 0.45 if thing.taken != -1 else 1.0
	match thing.kind:
		Kind.PLATE:
			_draw_box(place, PLATE, Color("8fb8de"), place.size.x * 0.3, 6)
		Kind.FRUIT:
			var tint := Color(0.25, 0.22, 0.4, 0.28) if thing.shadow else Color(1, 1, 1, faint)
			draw_texture_rect(CookArt.texture(FRUIT[thing.look]), place, false, tint)
		_:
			var fill := Color("ebe6f5") if thing.shadow else Color(CUBES[thing.look], faint)
			var edge := Color(IconButton.INK, 0.35 if thing.shadow else faint)
			_draw_box(place, fill, edge, 9.0, 4)
			if thing.kind == Kind.STICK:
				for i in range(1, 10):
					var y := place.position.y + place.size.y * i / 10.0
					draw_line(Vector2(place.position.x + 4, y), Vector2(place.end.x - 4, y), Color(edge, edge.a * 0.6), 3.0)
	if thing.taken != -1:
		var cross := Rect2(place.get_center() - Vector2.ONE * place.size.x * 0.4, Vector2.ONE * place.size.x * 0.8)
		var width := maxf(6.0, place.size.x * 0.07)
		draw_line(cross.position, cross.end, CROSS, width, true)
		draw_line(Vector2(cross.end.x, cross.position.y), Vector2(cross.position.x, cross.end.y), CROSS, width, true)


func _draw_box(place: Rect2, fill: Color, edge: Color, radius: float, width: int) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(width)
	box.set_corner_radius_all(int(radius))
	draw_style_box(box, place)


## What has been counted, in the handwritten shape, so that she sees how to write it.
func _draw_label(at: Vector2, text: String, high: float) -> void:
	var by := high / 100.0
	var wide := HandLetters.wide(text) * by
	var pill := Rect2(at - Vector2(wide, high) / 2.0, Vector2(wide, high)).grow(high * 0.32)
	_draw_box(pill, Color.WHITE, IconButton.INK, pill.size.y / 2.0, 4)
	var x := at.x - wide / 2.0
	for digit in text:
		for part in LetterShapes.parts(digit):
			draw_polyline(Transform2D(0.0, Vector2.ONE * by, 0.0, Vector2(x, at.y - high / 2.0)) * part.points, IconButton.INK, 13.0 * by, true)
		x += (LetterShapes.width(digit) + HandLetters.GAP) * by
