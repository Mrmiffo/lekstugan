extends WritingGame
## Five questions in a row, answered by writing digits. The missing number has a box for each digit.
## With help there's a picture to count from. On her own it comes when she has answered wrong.
## More wrong answers count the picture for her, and in the end she sees how to write the right digit.

const WIDE := 1010.0
## Free space on both sides of the sum on its card.
const EDGE := 36.0
const SHOWN := Color("c9c1dd")
## With help, the picture is counted for her if she hasn't written anything for this long.
const COUNT_AFTER := 14.0
## Wrong answers, or digits that can't be read, before she's shown the right one.
const SHOW_AFTER := 3
const EXAMPLES: Dictionary[String, Array] = {
	"small": ["0–10", "2+3", "5-1"],
	"teens": ["10–20", "12+4", "17-5"],
	"tens": ["20–100", "30+25", "64-20"],
	"three": ["Tre tal", "2+3+1", "8-2-4"],
	"times": ["Gånger", "2·3", "6/2"],
}

var picture: SumPicture
var _random := RandomNumberGenerator.new()
var _sums: Array[Sum] = []
var _at := 0
var _digit := 0
var _wrong := 0
var _unread := 0
## The picture has been counted, so it doesn't happen again by itself.
var _counted := false

var _stars: Array[TextureRect] = []
var _line: HBoxContainer
var _boxes: Array[Panel] = []
var _picture_card: Panel
var _digits: Panel


func _ready() -> void:
	Sounds.music("sums")
	DigitReader.get_ready()
	start_game("sums")


func items() -> Array[String]:
	return Sum.LEVELS


func columns() -> int:
	return 5


func tile_picture(level: String) -> Control:
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 34)
	column.add_child(GameLabel.create(EXAMPLES[level][0], 72))
	var tint := COLORS[items().find(level) % COLORS.size()].darkened(0.12)
	for i in [1, 2]:
		var view := HandLetters.create(EXAMPLES[level][i], tint)
		view.tight = true
		view.custom_minimum_size.y = 104
		column.add_child(view)
	return column


func make_play() -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 30)
	var side := VBoxContainer.new()
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.custom_minimum_size.x = WIDE
	side.add_theme_constant_override("separation", 22)
	row.add_child(side)

	# Beside the home button: one star for each question.
	var stars := HBoxContainer.new()
	stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stars.custom_minimum_size.y = HEADER
	stars.alignment = BoxContainer.ALIGNMENT_CENTER
	stars.add_theme_constant_override("separation", 20)
	side.add_child(stars)
	for i in Sum.ROUND:
		var star := _picture("res://games/drawing/stamps/star.svg")
		star.custom_minimum_size = Vector2(92, 92)
		stars.add_child(star)
		_stars.append(star)

	_line = HBoxContainer.new()
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line.alignment = BoxContainer.ALIGNMENT_CENTER
	_line.add_theme_constant_override("separation", 26)
	var line_card := make_card(Vector2(WIDE, 270))
	line_card.name = "Line"
	# In the middle when there's no picture.
	line_card.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	side.add_child(line_card)
	_fill(line_card, _line, 10)
	_line.offset_bottom += 8

	_picture_card = make_card(Vector2(WIDE, 440))
	side.add_child(_picture_card)
	picture = SumPicture.new()
	picture.name = "Picture"
	_fill(_picture_card, picture, 26)

	# How all the digits look, for when she knows the answer but not how to write it.
	_digits = make_card(Vector2(WIDE, 104), 30)
	side.add_child(_digits)
	var all := HBoxContainer.new()
	all.alignment = BoxContainer.ALIGNMENT_CENTER
	all.add_theme_constant_override("separation", 48)
	for digit in LetterShapes.DIGITS:
		var view := HandLetters.create_digits(digit, 56, SHOWN.darkened(0.3))
		view.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		all.add_child(view)
	_fill(_digits, all, 8)

	pad = WritingPad.new()
	pad.name = "Pad"
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.letter_done.connect(_on_right)
	pad.wrong_digit.connect(_on_wrong)
	pad.mistake.connect(_on_unread)
	row.add_child(pad)
	return row


func begin() -> void:
	_sums = Sum.make_round(item, not guided, _random)
	_at = 0
	for star in _stars:
		star.self_modulate = Color(0.45, 0.42, 0.6, 0.3)
	pad.ink_color = color()
	_ask()


func _process(_delta: float) -> void:
	if _play.visible and guided and not _counted and not pad.busy and pad.idle() > COUNT_AFTER:
		_counted = true
		picture.count()


func sum() -> Sum:
	return _sums[_at]


## The digits to write, from left to right.
func answer() -> String:
	return str(sum().answer())


func _ask() -> void:
	_digit = 0
	_wrong = 0
	_unread = 0
	_counted = false
	_show_line()
	picture.show_sum(sum())
	_picture_card.visible = guided
	_digits.visible = guided
	pad.clear()
	pad.busy = true
	# The paper gets its size when the page is shown.
	var now := _round
	await get_tree().process_frame
	if now == _round:
		_write_digit()


func _show_line() -> void:
	for child in _line.get_children():
		_line.remove_child(child)
		child.queue_free()
	_boxes.clear()
	# As large as fits.
	var units := 0.0
	var gaps := -26.0
	for token in sum().tokens():
		units += 0.95 * answer().length() if token == "_" else (HandLetters.wide(token) + 11.0) / 100.0
		gaps += 26.0 + (12.0 * (answer().length() - 1) if token == "_" else 0.0)
	var high := minf(185.0, (WIDE - 2.0 * EDGE - gaps) / units)
	for token in sum().tokens():
		if token != "_":
			var view := HandLetters.create_digits(token, high)
			view.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_line.add_child(view)
			continue
		var together := HBoxContainer.new()
		together.mouse_filter = Control.MOUSE_FILTER_IGNORE
		together.add_theme_constant_override("separation", 12)
		_line.add_child(together)
		for i in answer().length():
			var box := Panel.new()
			box.custom_minimum_size = Vector2(0.95, 1.3) * high
			box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var view := HandLetters.create("")
			view.tight = true
			_fill(box, view, 18)
			# There's no thick lower edge here.
			view.offset_bottom += 8
			together.add_child(box)
			_boxes.append(box)


func _view() -> HandLetters:
	return _boxes[_digit].get_child(0) as HandLetters


func _write_digit() -> void:
	for i in _boxes.size():
		mark_box(_boxes[i], i == _digit)
	var digit := answer()[_digit]
	var view := _view()
	view.ink = []
	view.letters = ""
	pad.clear()
	var left := (pad.paper_width() - LetterShapes.width(digit)) / 2.0
	if maxi(_wrong, _unread) < SHOW_AFTER:
		pad.ask(digit, left)
		return
	view.color = SHOWN
	view.letters = digit
	pad.write(DigitReader.ways(digit), left, true)


func _on_right(_written: String) -> void:
	put_in_box(_view())
	_digit += 1
	# The next digit is a new chance.
	_wrong = mini(_wrong, SHOW_AFTER - 1)
	_unread = 0
	if _digit < _boxes.size():
		pad.early = true
		if await pause(0.45):
			_write_digit()
		return
	for box in _boxes:
		mark_box(box, false)
	picture.stop()
	_counted = true
	var star := _stars[_at]
	star.self_modulate = Color.WHITE
	star.pivot_offset = star.size / 2.0
	star.scale = Vector2.ONE * 0.4
	star.create_tween().tween_property(star, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _at == _sums.size() - 1:
		finish()
		return
	Sounds.play("done")
	if await pause(1.3):
		_at += 1
		_ask()


## She sees what she wrote in the box, and that it doesn't stay there.
func _on_wrong(_written: String) -> void:
	_wrong += 1
	var view := _view()
	put_in_box(view)
	view.color = Color("b9b3c9")
	var box := _boxes[_digit]
	box.pivot_offset = box.size / 2.0
	var shake := box.create_tween()
	shake.tween_interval(0.35)
	for angle in [0.12, -0.12, 0.08, 0.0]:
		shake.tween_property(box, "rotation", angle, 0.07)
	_picture_card.show()
	if await pause(1.0):
		_write_digit()
		if _wrong + int(guided) >= 2:
			_counted = true
			picture.count()


func _on_unread(_count: int) -> void:
	_unread += 1
	_digits.show()
	if _unread == SHOW_AFTER:
		_write_digit()
