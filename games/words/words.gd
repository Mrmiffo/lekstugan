extends WritingGame
## Look at the picture and write the word, one letter at a time.
## With help the letters are shown. On her own she has to know them; if one goes wrong it's shown
## in its box, and after three times she sees how to write it.

const KITCHEN := "res://games/cooking/art/%s.svg"
const STAMP := "res://games/drawing/stamps/%s.svg"
const MEADOW := "res://core/meadow/%s.svg"
## From short to long. To add a word: a line here, with any picture in the game.
const WORDS: Dictionary[String, String] = {
	"sol": STAMP % "sun",
	"bil": STAMP % "car",
	"hus": STAMP % "house",
	"ost": KITCHEN % "cheese",
	"lök": KITCHEN % "onion",
	"ägg": KITCHEN % "egg",
	"ugn": KITCHEN % "step_oven",
	"katt": STAMP % "cat",
	"hund": STAMP % "dog",
	"fisk": STAMP % "fish",
	"hand": KITCHEN % "hand",
	"sked": KITCHEN % "spoon",
	"kniv": KITCHEN % "knife",
	"visp": KITCHEN % "whisk",
	"ljus": KITCHEN % "candle",
	"moln": MEADOW % "cloud",
	"smör": KITCHEN % "butter",
	"mjöl": KITCHEN % "flour",
	"tomat": KITCHEN % "tomato",
	"morot": KITCHEN % "carrot",
	"pizza": KITCHEN % "dish_pizza",
	"pasta": KITCHEN % "dish_pasta",
	"soppa": KITCHEN % "dish_soup",
	"tårta": KITCHEN % "dish_cake",
	"svamp": KITCHEN % "mushroom",
	"krona": STAMP % "crown",
	"mjölk": KITCHEN % "milk",
	"blomma": STAMP % "flower",
	"hjärta": STAMP % "heart",
	"fjäril": STAMP % "butterfly",
	"potatis": KITCHEN % "potato",
	"stjärna": STAMP % "star",
}
const BOX := Vector2(168, 210)
const SHOWN := Color("c9c1dd")

var _picture_view: TextureRect
var _word: Label
var _boxes: HBoxContainer
var _index := 0


func _ready() -> void:
	Sounds.music("words")
	start_game("words")


func items() -> Array[String]:
	var all: Array[String] = []
	all.assign(WORDS.keys())
	return all


func tile_picture(word: String) -> Control:
	return _picture(WORDS[word])


func make_play() -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 30)
	var side := VBoxContainer.new()
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.custom_minimum_size.x = 480
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(side)
	var card := make_card(Vector2(480, 480), 48)
	_picture_view = _picture(WORDS["sol"])
	_fill(card, _picture_view, 50)
	side.add_child(card)
	_word = GameLabel.create("", 88)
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
	_boxes.add_theme_constant_override("separation", 14)
	column.add_child(_boxes)
	pad = WritingPad.new()
	pad.name = "Pad"
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.letter_done.connect(_on_letter_done)
	pad.mistake.connect(func(_count: int) -> void: _show_letter())
	column.add_child(pad)
	return row


func begin() -> void:
	_picture_view.texture = load(WORDS[item])
	_word.text = ""
	for child in _boxes.get_children():
		_boxes.remove_child(child)
		child.queue_free()
	for i in item.length():
		var box := Panel.new()
		box.custom_minimum_size = BOX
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
	_word.text = item.capitalize()
	finish()
