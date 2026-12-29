extends WritingGame
## Write a letter, first the capital and then the small one, on the same line.

const GAP := 46.0

var _model: HandLetters
var _small := false
var _left := 0.0


func _ready() -> void:
	Sounds.music("letters")
	start_game("letters")


func items() -> Array[String]:
	var all: Array[String] = []
	all.assign(LetterShapes.ALPHABET.split(""))
	return all


func columns() -> int:
	return 10


func tile_picture(letter: String) -> Control:
	return HandLetters.create(letter + letter.to_lower(), COLORS[items().find(letter) % COLORS.size()].darkened(0.12))


func make_play() -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 30)
	var side := VBoxContainer.new()
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.custom_minimum_size.x = 330
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(side)
	# This is the letter to write.
	var card := make_card(Vector2(330, 400), 36)
	_model = HandLetters.create("")
	_fill(card, _model, 30)
	side.add_child(card)

	pad = WritingPad.new()
	pad.name = "Pad"
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.letter_done.connect(_on_letter_done)
	row.add_child(pad)
	return row


func begin() -> void:
	# The paper gets its size when the page is shown.
	var now := _round
	await get_tree().process_frame
	if now != _round:
		return
	pad.ink_color = color()
	var small := item.to_lower()
	var both := LetterShapes.width(item) + GAP + LetterShapes.width(small)
	_left = (pad.paper_width() - both) / 2.0
	_small = false
	_write(item, _left)


func _write(letter: String, left: float) -> void:
	_model.letters = letter
	var letters: Array[String] = [letter]
	pad.write(letters, left, guided)


func _on_letter_done(_letter: String) -> void:
	if _small:
		finish()
		return
	_small = true
	Sounds.play("done")
	_write(item.to_lower(), _left + LetterShapes.width(item) + GAP)
