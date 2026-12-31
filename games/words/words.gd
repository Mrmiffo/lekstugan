extends WritingGame
## Look at the picture and write the word, one letter at a time.
## With help the letters are shown. On her own she has to know them; if one goes wrong it's shown
## in its box, and after three times she sees how to write it.
## The words are in core/words.gd.

const BOX := Vector2(168, 210)
const BOX_GAP := 14
## What all boxes may take up together, also beside a camera notch.
const BOXES_WIDE := 1560.0
const PICTURE_WIDE := 480.0
const WORD_SIZE := 88
const SHOWN := Color("c9c1dd")

var _picture_view: TextureRect
var _word: Label
var _boxes: HBoxContainer
var _index := 0


func _ready() -> void:
	Sounds.music("words")
	start_game("words")


func items() -> Array[String]:
	return Words.list()


func columns() -> int:
	return 7


func per_page() -> int:
	return 28


func tile_picture(word: String) -> Control:
	return _picture(Words.picture(word))


func make_play() -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 30)
	var side := VBoxContainer.new()
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.custom_minimum_size.x = PICTURE_WIDE
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(side)
	var card := make_card(Vector2(PICTURE_WIDE, PICTURE_WIDE), 48)
	_picture_view = _picture(Words.picture("sol"))
	_fill(card, _picture_view, 50)
	side.add_child(card)
	_word = GameLabel.create("", WORD_SIZE)
	# Always there, so that the picture doesn't jump when the word appears.
	_word.custom_minimum_size.y = 120
	side.add_child(_word)

	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 20)
	row.add_child(column)
	_boxes = HBoxContainer.new()
	_boxes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boxes.alignment = BoxContainer.ALIGNMENT_CENTER
	_boxes.custom_minimum_size.y = BOX.y
	_boxes.add_theme_constant_override("separation", BOX_GAP)
	column.add_child(_boxes)
	pad = WritingPad.new()
	pad.name = "Pad"
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.letter_done.connect(_on_letter_done)
	pad.mistake.connect(func(_count: int) -> void: _show_letter())
	column.add_child(pad)
	return row


func begin() -> void:
	_picture_view.texture = load(Words.picture(item))
	_word.text = ""
	for child in _boxes.get_children():
		_boxes.remove_child(child)
		child.queue_free()
	# Long words have narrower boxes.
	var wide := minf(BOX.x, (BOXES_WIDE - BOX_GAP * (item.length() - 1)) / item.length())
	for i in item.length():
		var box := Panel.new()
		box.custom_minimum_size = Vector2(wide, BOX.y)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var view := HandLetters.create(_letter(i) if guided else "", SHOWN)
		_fill(box, view, 16)
		_boxes.add_child(box)
	_index = 0
	pad.ink_color = color()
	# The paper gets its size when the page is shown.
	var now := _round
	await get_tree().process_frame
	if now == _round:
		_write()


## The letters are capitals if the grown-ups have chosen that, otherwise small.
func _letter(i: int) -> String:
	return item[i].to_upper() if Settings.capitals else item[i]


func _view(i: int) -> HandLetters:
	return _boxes.get_child(i).get_child(0) as HandLetters


func _write() -> void:
	for i in _boxes.get_child_count():
		mark_box(_boxes.get_child(i), i == _index)
	if _index == item.length():
		return
	var letters: Array[String] = [_letter(_index)]
	if not guided:
		# On her own the right letter is right, whether she writes the capital or the small one.
		letters.append(item[_index] if Settings.capitals else item[_index].to_upper())
	pad.clear()
	pad.write(letters, (pad.paper_width() - LetterShapes.width(letters[0])) / 2.0, guided)


## Shows which letter it is, in its box.
func _show_letter() -> void:
	_view(_index).letters = _letter(_index)


func _on_letter_done(_written: String) -> void:
	put_in_box(_view(_index))
	if _index < item.length() - 1:
		pad.early = true
		if await pause(0.6):
			_index += 1
			_write()
		return
	_index += 1
	_write()
	_show_word()
	finish()


## The whole word, under the picture and never wider than it.
func _show_word() -> void:
	_word.text = item.capitalize()
	_word.add_theme_font_size_override("font_size", WORD_SIZE)
	var wide := _word.get_combined_minimum_size().x
	if wide > PICTURE_WIDE:
		_word.add_theme_font_size_override("font_size", floori(WORD_SIZE * PICTURE_WIDE / wide))
