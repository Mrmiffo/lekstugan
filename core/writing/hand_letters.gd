class_name HandLetters
extends Control
## Letters and digits in the handwritten shape, as large as fits. For tiles, models and the boxes of a word.

const INK := IconButton.INK
const GAP := 16.0
const HEIGHT := LetterShapes.BOTTOM - LetterShapes.ABOVE

var letters := "":
	set(value):
		letters = value
		queue_redraw()
var color := INK:
	set(value):
		color = value
		queue_redraw()
## How thick the lines are, when a capital letter is 100 high.
var thickness := 11.0
## Digits and signs don't need any space above or below, so they can be larger.
var tight := false:
	set(value):
		tight = value
		queue_redraw()
## Her own strokes are shown instead of the letters.
var ink: Array[PackedVector2Array] = []:
	set(value):
		ink = value
		queue_redraw()


static func create(new_letters: String, new_color := INK) -> HandLetters:
	var view := HandLetters.new()
	view.letters = new_letters
	view.color = new_color
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return view


## A sum or number, just as large as asked for: a digit gets this high.
static func create_digits(new_letters: String, high: float, new_color := INK) -> HandLetters:
	var view := create(new_letters, new_color)
	view.tight = true
	view.custom_minimum_size = Vector2(wide(new_letters) + view.thickness, 100.0 + view.thickness) * high / 100.0
	return view


## How wide the letters are together, in LetterShapes' units.
static func wide(text: String) -> float:
	var x := -GAP
	for letter in text:
		x += LetterShapes.width(letter) + GAP
	return x


func _draw() -> void:
	var lines: Array[PackedVector2Array] = []
	if ink.is_empty():
		var x := 0.0
		for letter in letters:
			for part in LetterShapes.parts(letter):
				lines.append(Transform2D(0.0, Vector2(x, 0)) * part.points)
			x += LetterShapes.width(letter) + GAP
	else:
		lines = ink
	if lines.is_empty():
		return
	var left := INF
	var right := -INF
	for line in lines:
		for point in line:
			left = minf(left, point.x)
			right = maxf(right, point.x)
	var height := LetterShapes.LINE if tight else HEIGHT
	var by := minf(size.y / (height + thickness), size.x / (right - left + thickness))
	# On the line where the letter stands, also when it's narrower than the space for it.
	var top := (size.y - height * by) / 2.0 - (0.0 if tight else LetterShapes.ABOVE * by)
	var place := Transform2D(0.0, Vector2.ONE * by, 0.0, Vector2(size.x / 2.0 - (left + right) / 2.0 * by, top))
	for line in lines:
		var points := place * line
		var width := thickness * by
		if points.size() > 1:
			draw_polyline(points, color, width, true)
		else:
			width *= 1.5
		for end in [points[0], points[-1]]:
			draw_circle(end, width / 2.0, color, true, -1.0, true)
