extends WritingGame
## Read the words and draw a line from each one to its picture, or the other way around.
## The line follows her finger, and may go anywhere on the way: only where it starts and ends counts.
## With help the pictures show their first letter.

const Words := preload("res://games/words/words.gd")
const KITCHEN := "res://games/cooking/art/%s.svg"
## In addition to the words in the word game.
const MORE: Dictionary[String, String] = {
	"olja": KITCHEN % "oil",
	"skål": KITCHEN % "step_bowl",
	"kakor": KITCHEN % "dish_cookies",
	"penna": "res://core/icons/pencil.svg",
	"kavel": KITCHEN % "pin",
	"pensel": "res://core/icons/brush.svg",
	"gaffel": KITCHEN % "fork",
	"muffin": KITCHEN % "dish_muffins",
	"socker": KITCHEN % "sugar",
	"vatten": KITCHEN % "water",
	"blåbär": KITCHEN % "blueberry",
	"choklad": KITCHEN % "chocolate",
	"körsbär": KITCHEN % "cherry",
	"kastrull": KITCHEN % "step_stove",
	"regnbåge": "res://games/drawing/stamps/rainbow.svg",
	"purjolök": KITCHEN % "leek",
	"kockmössa": KITCHEN % "chef_hat",
	"jordgubbe": KITCHEN % "strawberry",
}
## How many pairs, the shortest and longest word, and an example for the tile.
const LEVELS: Dictionary[String, Array] = {
	"short": [4, 2, 4, "sol"],
	"middle": [5, 4, 6, "tomat"],
	"long": [6, 6, 9, "jordgubbe"],
}
const BOARDS := 3

var board: MatchBoard
var _done := 0
var _stars: Array[TextureRect] = []
var _used: Array[String] = []


func _ready() -> void:
	Sounds.music("reading")
	start_game("reading")


func items() -> Array[String]:
	var all: Array[String] = []
	all.assign(LEVELS.keys())
	return all


func columns() -> int:
	return 3


func tile_picture(level: String) -> Control:
	var word: String = LEVELS[level][3]
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 10)
	var picture := _picture(art_for(word))
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(picture)
	# The end page has smaller tiles.
	column.add_child(GameLabel.create(word, 72))
	return column


static func words() -> Array[String]:
	var all: Array[String] = []
	all.assign(Words.WORDS.keys() + MORE.keys())
	return all


static func art_for(word: String) -> String:
	return Words.WORDS.get(word, MORE.get(word, ""))


## The words for one board. The first time they all begin with different letters, later on she has to read further.
static func pick(level: String, not_these: Array[String] = []) -> Array[String]:
	var fits := words().filter(func(word: String) -> bool:
		return word.length() >= LEVELS[level][1] and word.length() <= LEVELS[level][2])
	fits.shuffle()
	# Those she hasn't seen come first.
	fits.sort_custom(func(a: String, b: String) -> bool: return a not in not_these and b in not_these)
	var picked: Array[String] = []
	while picked.size() < LEVELS[level][0]:
		var letters := picked.map(func(word: String) -> String: return word[0])
		var next := ""
		if level == "short":
			next = _first(fits, func(word: String) -> bool: return word[0] not in letters)
		elif level == "long" and picked.size() % 2 == 1:
			next = _first(fits, func(word: String) -> bool: return word[0] == letters[-1])
		if next == "":
			next = fits[0]
		picked.append(next)
		fits.erase(next)
	return picked


static func _first(from: Array, good: Callable) -> String:
	for word: String in from:
		if good.call(word):
			return word
	return ""


func make_play() -> Control:
	var page := Control.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board = MatchBoard.new()
	board.name = "Board"
	board.set_anchors_preset(Control.PRESET_FULL_RECT)
	board.solved.connect(_on_solved)
	page.add_child(board)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_preset(Control.PRESET_CENTER_TOP)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	for i in BOARDS:
		var star := _picture("res://games/drawing/stamps/star.svg")
		star.custom_minimum_size = Vector2(72, 72)
		_stars.append(star)
		row.add_child(star)
	page.add_child(row)
	return page


func begin() -> void:
	_done = 0
	_used.clear()
	_next_board()


func _next_board() -> void:
	for i in _stars.size():
		_stars[i].modulate = Color.WHITE if i < _done else Color(0.3, 0.28, 0.42, 0.28)
	var chosen := pick(item, _used)
	_used.append_array(chosen)
	var pictures: Dictionary[String, String] = {}
	for word in chosen:
		pictures[word] = art_for(word)
	var now := _round
	board.clear()
	# The board gets its size when the page has been laid out.
	await get_tree().process_frame
	while is_inside_tree() and now == _round and board.size.x < 100.0:
		await get_tree().process_frame
	if is_inside_tree() and now == _round:
		board.deal(pictures, guided)


func _on_solved() -> void:
	_done += 1
	_stars[_done - 1].modulate = Color.WHITE
	_stars[_done - 1].pivot_offset = _stars[_done - 1].size / 2.0
	var pop := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(_stars[_done - 1], "scale", Vector2.ONE * 1.6, 0.2)
	pop.tween_property(_stars[_done - 1], "scale", Vector2.ONE, 0.25)
	if _done == BOARDS:
		finish()
		return
	Sounds.play("done")
	# Time to look at what she did.
	if await pause(1.6):
		_next_board()
