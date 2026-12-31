class_name MatchBoard
extends Control
## Words to the left and pictures to the right, a little here and there. She draws lines between them.

signal solved

const PICTURE := Vector2(250, 250)
const WORD_HEIGHT := 150.0
const WORD_SIZE := 84
## Beside the word, on both sides together.
const WORD_SPACE := 70.0
## How far a card may be from the middle of its column.
const ASIDE := 22.0
const LINE := 24.0
## A finger may miss a card by this much.
const NEAR := 28.0
## Where the middle of each column is, as a part of the width. Words first, then pictures.
const COLUMNS: Array[float] = [0.17, 0.395, 0.655, 0.89]
## After this many mistakes with a word, its picture shows the first letter also without help.
const HINT_AFTER := 3
const PAPER := Color("fffdf8")
const COLORS: Array[Color] = [
	Color("ff5d8f"), Color("ff8a1f"), Color("2fae6b"), Color("2b9fe6"), Color("8a63e8"), Color("96603f"),
]

var cards: Array[Card] = []
var _lines: Control
var _fingers: Dictionary[int, Card] = {}
var _drawn: Dictionary[int, Line2D] = {}
var _wrong: Dictionary[String, int] = {}


class Card:
	extends Panel
	var word: String
	var is_picture := false
	var color: Color
	## The finished line, when it has one.
	var line: Line2D
	var letter: Label

	func mark(edge: Color, width: int) -> void:
		var box := StyleBoxFlat.new()
		box.bg_color = PAPER
		box.set_corner_radius_all(40)
		box.set_border_width_all(width)
		box.border_color = edge
		add_theme_stylebox_override("panel", box)

	func middle() -> Vector2:
		return position + size / 2.0

	func bounce(to: float) -> void:
		pivot_offset = size / 2.0
		var pop := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		pop.tween_property(self, "scale", Vector2.ONE * to, 0.12)
		pop.tween_property(self, "scale", Vector2.ONE, 0.2)

	func shake() -> void:
		pivot_offset = size / 2.0
		var turn := create_tween()
		for angle: float in [0.05, -0.05, 0.03, 0.0]:
			turn.tween_property(self, "rotation", angle, 0.07)


func _ready() -> void:
	_lines = Control.new()
	_lines.set_anchors_preset(PRESET_FULL_RECT)
	_lines.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_lines)


func clear() -> void:
	_fingers.clear()
	_drawn.clear()
	_wrong.clear()
	cards.clear()
	for child in get_children():
		if child != _lines:
			remove_child(child)
			child.queue_free()
	for line in _lines.get_children():
		_lines.remove_child(line)
		line.queue_free()


func deal(pictures: Dictionary[String, String], with_help: bool) -> void:
	clear()
	var words := pictures.keys()
	# Every pair has its own colour.
	var colors: Dictionary[String, Color] = {}
	for word: String in words:
		colors[word] = COLORS[colors.size() % COLORS.size()]
	var count := words.size()
	for side in 2:
		words.shuffle()
		var first := ceili(count / 2.0)
		for i in count:
			var column := side * 2 + (0 if i < first else 1)
			var rows := first if i < first else count - first
			var row := i if i < first else i - first
			var card := _make_card(words[i], pictures[words[i]] if side else "", with_help)
			var between := (size.y - 30.0) / rows
			# The columns are shifted, so that there are ways through.
			var spare := maxf((between - card.size.y) / 2.0 - 8.0, 0.0)
			var at := Vector2(size.x * COLUMNS[column], 30.0 + between * (row + 0.5))
			at += Vector2(randf_range(-ASIDE, ASIDE), randf_range(-1, 1) * minf(spare, 46.0))
			card.position = (at - card.size / 2.0).clamp(Vector2.ZERO, size - card.size)
			# The home button is in the first corner.
			if card.position.x < 170.0 and card.position.y < 170.0:
				card.position.y = 170.0
			card.color = colors[card.word]
			cards.append(card)


func _make_card(word: String, art: String, with_help: bool) -> Card:
	var card := Card.new()
	card.word = word
	card.is_picture = art != ""
	card.name = ("Picture_" if card.is_picture else "Word_") + word
	card.mouse_filter = MOUSE_FILTER_IGNORE
	card.mark(Color("cfc3e8"), 5)
	add_child(card)
	if card.is_picture:
		card.size = PICTURE
		var picture := WritingGame._picture(art)
		card.add_child(picture)
		picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 32)
		if with_help:
			# Room for the letter.
			picture.offset_left = 58
			picture.offset_top = 46
			picture.offset_right = -16
			picture.offset_bottom = -20
		card.letter = GameLabel.create(word[0], 76)
		card.letter.position = Vector2(20, 2)
		card.letter.visible = with_help
		card.add_child(card.letter)
	else:
		var label := GameLabel.create(word, WORD_SIZE)
		card.add_child(label)
		# Long words are a bit smaller, so that two of them fit beside each other.
		var room := size.x * (COLUMNS[1] - COLUMNS[0]) - ASIDE * 2.0 - 10.0 - WORD_SPACE
		var wide := label.get_combined_minimum_size().x
		if wide > room:
			label.add_theme_font_size_override("font_size", floori(WORD_SIZE * room / wide))
			wide = room
		card.size = Vector2(maxf(wide + WORD_SPACE, 260.0), WORD_HEIGHT)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	return card


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_press(event.index, event.position)
		else:
			_release(event.index, event.position)
		accept_event()
	elif event is InputEventScreenDrag:
		_move(event.index, event.position)
		accept_event()


func card_at(at: Vector2) -> Card:
	var best: Card = null
	var nearest := NEAR
	for card in cards:
		var inside := Rect2(card.position, card.size)
		var away := at.distance_to(at.clamp(inside.position, inside.end))
		if away < nearest:
			nearest = away
			best = card
	return best


func _press(finger: int, at: Vector2) -> void:
	var card := card_at(at)
	if card == null or card.line or _fingers.values().has(card):
		return
	Sounds.play("pop")
	card.bounce(1.08)
	card.mark(card.color, 11)
	var line := Line2D.new()
	line.width = LINE
	line.default_color = card.color
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.antialiased = true
	line.points = [card.middle(), at]
	_lines.add_child(line)
	_fingers[finger] = card
	_drawn[finger] = line


func _move(finger: int, at: Vector2) -> void:
	if not _fingers.has(finger):
		return
	var line := _drawn[finger]
	# The last point follows the finger, and stays behind when it has moved on a bit.
	var last := line.get_point_count() - 1
	line.set_point_position(last, at)
	if at.distance_to(line.get_point_position(last - 1)) > 10.0:
		Sounds.hold("scribble", 0.4)
		line.add_point(at)


func _release(finger: int, at: Vector2) -> void:
	if not _fingers.has(finger):
		return
	var from := _fingers[finger]
	var line := _drawn[finger]
	_fingers.erase(finger)
	_drawn.erase(finger)
	var to := card_at(at)
	# Ending at nothing, at another word or back where it started isn't a mistake.
	var is_answer := to != null and to.is_picture != from.is_picture and to.line == null and not _fingers.values().has(to)
	if is_answer and to.word == from.word:
		_connect(from, to, line)
		return
	from.mark(Color("cfc3e8"), 5)
	if is_answer:
		Sounds.play("undo")
		to.shake()
		_wrong[from.word] = _wrong.get(from.word, 0) + 1
		if _wrong[from.word] >= HINT_AFTER:
			for card in cards:
				if card.word == from.word and card.is_picture:
					card.letter.show()
	var fade := line.create_tween()
	fade.tween_property(line, "modulate:a", 0.0, 0.35)
	fade.tween_callback(line.queue_free)


func _connect(from: Card, to: Card, line: Line2D) -> void:
	line.set_point_position(line.get_point_count() - 1, to.middle())
	for card: Card in [from, to]:
		card.line = line
		card.mark(from.color, 11)
		card.bounce(1.15)
	var pairs := cards.filter(func(card: Card) -> bool: return card.line != null).size() / 2
	Sounds.play("right", 1.0 + 0.06 * (pairs - 1))
	if pairs * 2 == cards.size():
		solved.emit()
