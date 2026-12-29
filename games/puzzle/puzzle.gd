extends Control
## Puzzles: our own pictures, the ones she has coloured, and her drawings. New pieces are cut every time.
## An unfinished puzzle is saved when she leaves it, and goes on where she was.

## Columns and rows. More than this gets too small for a finger.
const LEVELS: Array[Vector2i] = [Vector2i(4, 3), Vector2i(6, 4), Vector2i(8, 5)]
const SOURCES: Array[Array] = [
	["art", "res://games/drawing/stamps/star.svg", ""],
	["stencil", "res://menu/coloring.svg", "res://games/coloring/coloring.tscn"],
	["drawing", "res://menu/brush.svg", "res://games/drawing/drawing.tscn"],
]
const TILE := Color("fffdf8")
const CHOSEN := Color("c7e9a9")
const TILE_COLUMNS := 4
const HEADER := 150.0

var board: PuzzleBoard
var picture := ""
var level := Vector2i(4, 3)

var _source := "art"
var _safe: SafeArea
var _page: Control
var _is_choosing := false
var _grid_box: ScrollContainer
var _source_buttons: Dictionary[String, IconButton] = {}
var _level_buttons: Dictionary[Vector2i, IconButton] = {}
var _look: Control
## Counts up with every page, so that nothing that was waiting still happens.
var _round := 0


func _ready() -> void:
	Sounds.music("puzzle")
	_safe = SafeArea.new()
	add_child(_safe)
	_source = PuzzleStore.chosen("source", "art")
	var count: int = PuzzleStore.chosen("pieces", 12)
	for choice in LEVELS:
		if choice.x * choice.y == count:
			level = choice
	_show_picker()


func go_back() -> void:
	if _look:
		_hide_look()
	elif _is_choosing:
		Nav.home()
	else:
		_keep()
		_show_picker()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST]:
		_keep()


func pieces() -> int:
	return level.x * level.y


func _keep() -> void:
	if board and board.has_begun():
		PuzzleStore.keep(picture, pieces(), board.to_save())


func _new_page(page: Control) -> void:
	_round += 1
	if _page:
		_safe.remove_child(_page)
		_page.queue_free()
	_hide_look()
	board = null
	_is_choosing = false
	_source_buttons.clear()
	_level_buttons.clear()
	_page = page
	_safe.add_child(page)


# --- Choosing ---

func _show_picker() -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 20)
	_new_page(column)
	_is_choosing = true
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	column.add_child(row)
	row.add_child(_button("Home", "res://core/icons/home.svg", Color("ffd6a5"), Vector2(HEADER, HEADER), go_back))
	row.add_child(_space())
	for source in SOURCES:
		var button := _button("Source_" + source[0], source[1], TILE, Vector2(220, HEADER), _pick_source.bind(source[0]))
		_source_buttons[source[0]] = button
		row.add_child(button)
	row.add_child(_space())
	for choice in LEVELS:
		var button := _button("Pieces_%d" % (choice.x * choice.y), "", TILE, Vector2(290, HEADER), _pick_level.bind(choice))
		var inside := HBoxContainer.new()
		inside.alignment = BoxContainer.ALIGNMENT_CENTER
		inside.mouse_filter = MOUSE_FILTER_IGNORE
		inside.add_theme_constant_override("separation", 14)
		var icon := WritingGame._picture("res://menu/puzzle.svg")
		icon.custom_minimum_size = Vector2(96, 96)
		inside.add_child(icon)
		inside.add_child(GameLabel.create(str(choice.x * choice.y), 76))
		button.add_child(inside)
		inside.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 10)
		inside.offset_bottom -= 8
		_level_buttons[choice] = button
		row.add_child(button)
	_grid_box = ScrollContainer.new()
	_grid_box.size_flags_vertical = SIZE_EXPAND_FILL
	_grid_box.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_grid_box)
	_show_choices()


func _pick_source(source: String) -> void:
	_source = source
	PuzzleStore.choose("source", source)
	_show_choices()


func _pick_level(choice: Vector2i) -> void:
	level = choice
	PuzzleStore.choose("pieces", pieces())
	_show_choices()


func _show_choices() -> void:
	for source in _source_buttons:
		_source_buttons[source].selected = source == _source
		_source_buttons[source].set_color(CHOSEN if source == _source else TILE)
	for choice in _level_buttons:
		_level_buttons[choice].selected = choice == level
		_level_buttons[choice].set_color(CHOSEN if choice == level else TILE)
	for child in _grid_box.get_children():
		_grid_box.remove_child(child)
		child.queue_free()
	var pictures := PuzzleStore.pictures(_source)
	if pictures.is_empty():
		_grid_box.add_child(_way_to_make_one())
		return
	var grid := GridContainer.new()
	grid.columns = TILE_COLUMNS
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.mouse_filter = MOUSE_FILTER_PASS
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 24)
	_grid_box.add_child(grid)
	for name_of in pictures:
		var small := PuzzleStore.load_small(name_of)
		if small:
			grid.add_child(_tile(name_of, small))


func _tile(name_of: String, small: Texture2D) -> Control:
	var tile := _button("Puzzle_" + name_of.validate_node_name(), "", TILE, Vector2(500, 372), start.bind(name_of))
	tile.icon = small
	tile.size_flags_horizontal = SIZE_EXPAND_FILL
	tile.mouse_filter = MOUSE_FILTER_PASS
	var badge := ""
	if not PuzzleStore.unfinished(name_of, pieces()).is_empty():
		badge = "res://menu/puzzle.svg"
	elif PuzzleStore.is_finished(name_of, pieces()):
		badge = "res://games/drawing/stamps/star.svg"
	if badge:
		var mark := WritingGame._picture(badge)
		mark.name = "Badge"
		tile.add_child(mark)
		mark.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
		mark.offset_left = -112
		mark.offset_top = 6
		mark.offset_right = -10
		mark.offset_bottom = 108
	return tile


## Nothing here yet: a button to the game where she makes them.
func _way_to_make_one() -> Control:
	var center := CenterContainer.new()
	center.size_flags_horizontal = SIZE_EXPAND_FILL
	center.size_flags_vertical = SIZE_EXPAND_FILL
	for source in SOURCES:
		if source[0] == _source:
			center.add_child(_button("MakeOne", source[1], Color("ffc8dd"), Vector2(480, 480), Nav.open.bind(source[2])))
	return center


# --- Playing ---

func start(new_picture: String) -> void:
	var full := PuzzleStore.load_picture(new_picture)
	if full == null:
		return
	picture = new_picture
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	_new_page(row)
	var bar := VBoxContainer.new()
	bar.add_theme_constant_override("separation", 24)
	row.add_child(bar)
	bar.add_child(_button("Back", "res://core/icons/gallery.svg", Color("ffe5b4"), Vector2(180, 180), go_back))
	# Like the lid of the box. A tap shows it large.
	var lid := _button("Lid", "", TILE, Vector2(180, 150), _show_look.bind(full))
	lid.icon = PuzzleStore.load_small(new_picture)
	bar.add_child(lid)
	var new_board := PuzzleBoard.new()
	new_board.name = "Board"
	new_board.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(new_board)
	board = new_board
	new_board.solved.connect(_on_solved)
	# The board gets its size when the page has been laid out, which can take a few frames.
	while is_inside_tree() and board == new_board and new_board.size.x < 100.0:
		await get_tree().process_frame
	if board == new_board:
		new_board.start(full, level.x, level.y, PuzzleStore.unfinished(picture, pieces()))


func _show_look(full: Texture2D) -> void:
	if _look:
		return
	var cover := Button.new()
	cover.name = "Look"
	cover.flat = true
	cover.focus_mode = FOCUS_NONE
	cover.set_anchors_preset(PRESET_FULL_RECT)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var dark := StyleBoxFlat.new()
		dark.bg_color = Color(0.2, 0.16, 0.3, 0.6)
		cover.add_theme_stylebox_override(state, dark)
	cover.flat = false
	var large := TextureRect.new()
	large.texture = full
	large.mouse_filter = MOUSE_FILTER_IGNORE
	large.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	large.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cover.add_child(large)
	large.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 60)
	cover.pressed.connect(_hide_look)
	add_child(cover)
	_look = cover


func _hide_look() -> void:
	if _look:
		_look.queue_free()
		_look = null


func _on_solved() -> void:
	PuzzleStore.finish(picture, pieces())
	Sounds.play("fanfare")
	Party.burst(self, board.get_global_rect().get_center())
	var now := _round
	# Time to look at it.
	await get_tree().create_timer(2.6).timeout
	if is_inside_tree() and now == _round:
		_show_end()


func _show_end() -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 120)
	var page := MarginContainer.new()
	page.add_child(row)
	_new_page(page)
	var home := _button("Home", "res://core/icons/home.svg", Color("ffd6a5"), Vector2(HEADER, HEADER), go_back)
	home.size_flags_horizontal = SIZE_SHRINK_BEGIN
	home.size_flags_vertical = SIZE_SHRINK_BEGIN
	page.add_child(home)
	for choice in [["Again", "Igen!", Color("ffc8dd"), start.bind(picture)], ["More", "Fler", Color("c7e9a9"), _show_picker]]:
		var card := VBoxContainer.new()
		card.alignment = BoxContainer.ALIGNMENT_CENTER
		var button := _button(choice[0], "", choice[2], Vector2(560, 440), choice[3])
		button.icon = PuzzleStore.load_small(picture) if choice[0] == "Again" else load("res://core/icons/gallery.svg")
		card.add_child(button)
		card.add_child(GameLabel.create(choice[1], 72))
		row.add_child(card)


func _button(node_name: String, art: String, color: Color, min_size: Vector2, action: Callable) -> IconButton:
	var button := IconButton.create(art, color, min_size)
	button.name = node_name
	button.pressed.connect(action)
	return button


func _space() -> Control:
	var space := Control.new()
	space.mouse_filter = MOUSE_FILTER_IGNORE
	space.size_flags_horizontal = SIZE_EXPAND_FILL
	return space
