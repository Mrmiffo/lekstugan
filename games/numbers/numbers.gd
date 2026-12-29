extends WritingGame
## Write a digit, three times on the same line. Beside it there are as many things as it says.

const TIMES := 3
const GAP := 28.0

var _model: HandLetters
var _things: ThingRow
var _count := 0


func _ready() -> void:
	Sounds.music("numbers")
	start_game("numbers")


func items() -> Array[String]:
	var all: Array[String] = []
	all.assign(LetterShapes.DIGITS.split(""))
	return all


func columns() -> int:
	return 5


func tile_picture(digit: String) -> Control:
	var view := HandLetters.create(digit, COLORS[items().find(digit) % COLORS.size()].darkened(0.12))
	view.tight = true
	var space := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		space.add_theme_constant_override("margin_" + side, 18)
	space.add_child(view)
	return space


func make_play() -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 30)
	var side := VBoxContainer.new()
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.custom_minimum_size.x = 420
	side.add_theme_constant_override("separation", 24)
	row.add_child(side)
	# Below the home button.
	var space := Control.new()
	space.custom_minimum_size.y = HEADER
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(space)
	var card := make_card(Vector2(420, 400))
	side.add_child(card)
	_model = HandLetters.create("")
	_model.tight = true
	_fill(card, _model, 50)
	card = make_card(Vector2(420, 400))
	side.add_child(card)
	_things = ThingRow.new()
	_fill(card, _things, 24)

	pad = WritingPad.new()
	pad.name = "Pad"
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.letter_done.connect(_on_digit_done)
	row.add_child(pad)
	return row


func begin() -> void:
	# The paper gets its size when the page is shown.
	var now := _round
	await get_tree().process_frame
	if now != _round:
		return
	pad.ink_color = color()
	_model.letters = item
	_things.count = int(item)
	_count = 0
	_write()


func _write() -> void:
	var wide := LetterShapes.width(item)
	var left := (pad.paper_width() - TIMES * wide - (TIMES - 1) * GAP) / 2.0 + _count * (wide + GAP)
	pad.write(DigitReader.ways(item), left, guided)


func _on_digit_done(_digit: String) -> void:
	_count += 1
	if _count == TIMES:
		finish()
		return
	Sounds.play("done")
	_write()


## This many strawberries.
class ThingRow:
	extends Control

	var count := 0:
		set(value):
			count = value
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var across := 1 if count == 1 else (2 if count <= 4 else 3)
		var down := ceili(count / float(across))
		var cell := minf(size.x / maxi(across, 2), size.y / maxi(down, 2))
		for i in count:
			var line := i / across
			var on_line := mini(across, count - line * across)
			var at := size / 2.0 + Vector2(i % across - (on_line - 1) / 2.0, line - (down - 1) / 2.0) * cell
			draw_texture_rect(CookArt.texture("strawberry"), Rect2(at - Vector2.ONE * cell * 0.46, Vector2.ONE * cell * 0.92), false)
