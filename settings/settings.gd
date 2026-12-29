extends Control
## For grown-ups. A sum that a small child can't do opens the settings, every time.

const KEYS: Array[String] = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "erase", "0", "ok"]
const KEY_SIZE := Vector2(190, 190)
const CARD_SIZE := Vector2(620, 340)

var _answer := 0
var _typed := ""
var _question := ""
var _sum: Label
var _gate: Control
var _choices: Dictionary[bool, IconButton] = {}


func _ready() -> void:
	var safe := SafeArea.new()
	add_child(safe)
	_gate = _make_gate()
	safe.add_child(_gate)
	var home := IconButton.create("res://core/icons/home.svg", Color("ffd6a5"), Vector2(150, 150))
	home.name = "Home"
	home.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	home.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	home.pressed.connect(Nav.home)
	safe.add_child(home)
	_ask()


## A new sum. The answer always has two digits, so it can't be found by trying a few keys.
static func make_sum() -> Dictionary:
	if randi() % 2:
		var a := randi_range(3, 9)
		var b := randi_range(4, 9)
		return {"question": "%d × %d" % [a, b], "answer": a * b}
	var answer := randi_range(11, 15)
	var by := randi_range(3, 9)
	return {"question": "%d / %d" % [answer * by, by], "answer": answer}


func _ask() -> void:
	var before := _question
	while _question == before:
		var sum := make_sum()
		_question = sum["question"]
		_answer = sum["answer"]
	_typed = ""
	_show_sum()


func _show_sum() -> void:
	_sum.text = "%s = %s" % [_question, _typed if _typed else "?"]


func _on_key(key: String) -> void:
	match key:
		"erase":
			_typed = _typed.left(-1)
		"ok":
			if _typed == "":
				return
			if _typed == str(_answer):
				_open()
			else:
				Sounds.play("undo")
				_ask()
			return
		_:
			if _typed.length() < 3:
				_typed += key
	_show_sum()


func _open() -> void:
	Sounds.play("right")
	var safe := _gate.get_parent()
	_gate.queue_free()
	var page := _make_settings()
	safe.add_child(page)
	# The home button stays on top.
	safe.move_child(page, 0)


func _make_gate() -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 140)
	var left := VBoxContainer.new()
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 40)
	left.custom_minimum_size.x = 860
	row.add_child(left)
	left.add_child(_text("För vuxna", 110))
	left.add_child(_text("Räkna ut talet för att komma vidare", 48))
	_sum = _text("", 150)
	left.add_child(_sum)

	var keys := GridContainer.new()
	keys.columns = 3
	keys.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	keys.add_theme_constant_override("h_separation", 24)
	keys.add_theme_constant_override("v_separation", 24)
	row.add_child(keys)
	for key in KEYS:
		var art: String = {"erase": "res://core/icons/undo.svg", "ok": "res://core/icons/check.svg"}.get(key, "")
		var color: Color = {"erase": Color("e6dcf5"), "ok": Color("5cc796")}.get(key, Color("fffdf8"))
		var button := IconButton.create(art, color, KEY_SIZE)
		button.name = "Key_" + key
		if art == "":
			_write(button, key, 96)
		if key == "ok":
			button.sound = ""
		button.pressed.connect(_on_key.bind(key))
		keys.add_child(button)
	return row


func _make_settings() -> Control:
	var column := VBoxContainer.new()
	column.name = "SettingsPage"
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 40)
	column.add_child(_text("Inställningar", 110))
	column.add_child(_text("Hur ska orden skrivas i spelen?", 60))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 100)
	column.add_child(row)
	# The buttons show what it looks like.
	for choice in [["Jordgubbe", "Små och stora", false], ["JORDGUBBE", "Bara stora", true]]:
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 12)
		var button := IconButton.create("", Color("fffdf8"), CARD_SIZE)
		button.name = "Capitals" if choice[2] else "Mixed"
		_write(button, choice[0], 90)
		button.pressed.connect(_choose.bind(choice[2]))
		_choices[choice[2]] = button
		card.add_child(button)
		card.add_child(_text(choice[1], 54))
		row.add_child(card)
	_show_choice()
	return column


func _choose(capitals: bool) -> void:
	Settings.capitals = capitals
	_show_choice()


func _show_choice() -> void:
	for capitals in _choices:
		_choices[capitals].selected = capitals == Settings.capitals
		_choices[capitals].set_color(Color("c7e9a9") if capitals == Settings.capitals else Color("fffdf8"))


## Text for grown-ups: always written the usual way.
func _text(words: String, font_size: int) -> Label:
	var label := GameLabel.create(words, font_size)
	label.uppercase = false
	return label


func _write(button: Button, words: String, font_size: int) -> void:
	button.text = words
	button.add_theme_font_size_override("font_size", font_size)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, IconButton.INK)
